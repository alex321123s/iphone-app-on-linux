import SwiftUI
import ETCCore

enum ETCStyle {
    static let ground = G.bg
    static func color(_ hex: String?) -> Color { G.c(hex ?? Glut.orange) }
}

@MainActor
final class HomeModel: ObservableObject {
    @Published var state = HomeState()
    @Published var badges: [String: Badge] = [:]
    @Published var loading = false
    private let store = TilesStore()

    func refresh() async {
        loading = true
        let result = await store.load()
        state = HomeState(result)
        loading = false
        if result.source == .live { await refreshBadges() }
    }

    func refreshBadges() async {
        for tile in state.tiles {
            guard let url = tile.badgeURL,
                  let data = try? await URLSessionFetcher().fetch(url),
                  let badge = try? Badge.decode(data) else { continue }
            badges[tile.id] = badge
        }
    }
}

struct OpenTile: Identifiable {
    let tile: Tile
    let url: URL
    var id: String { tile.id + "|" + url.absoluteString }
}

/// Home: the server's Glut web home when it loads; otherwise the native Glut fallback
/// (offline banner + last known tiles). Tiles always open as native full-screen TileScreens.
struct HomeView: View {
    @StateObject private var model = HomeModel()
    @StateObject private var web = WebHomeModel()
    @State private var open: OpenTile?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            if web.phase == .failed {
                NativeHome(model: model, retry: retry, open: { open = $0 })
                    .transition(.opacity)
            }
            WebHomeView(model: web)
                .allowsHitTesting(web.phase == .ready)
        }
        .task {
            web.tiles = { model.state.tiles }
            web.open = { open = $0 }
            web.deepLink = { handle($0) }
            await model.refresh()
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .active {
                web.refreshQuietly()
                Task { await model.refresh() }
            }
        }
        .onOpenURL { handle($0) }
        .fullScreenCover(item: $open, onDismiss: {
            web.refreshQuietly()
            Task { await model.refreshBadges() }
        }) { item in
            TileScreen(tile: item.tile, startURL: item.url)
        }
    }

    private func retry() {
        web.load()
        Task { await model.refresh() }
    }

    private func handle(_ url: URL) {
        guard let link = DeepLink.parse(url),
              let tile = model.state.tiles.first(where: { $0.id == link.tileId }) else { return }
        var target = tile.url
        if let path = link.path { target = tile.url.appendingPathComponent(path) }
        open = OpenTile(tile: tile, url: HostPolicy.allows(target) ? target : tile.url)
    }
}

/// Native Glut home, shown only when the web home can't load (Tailscale off, server down).
struct NativeHome: View {
    @ObservedObject var model: HomeModel
    let retry: () -> Void
    let open: (OpenTile) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("ETC")
                    .font(.system(size: 20, weight: .heavy))
                    .tracking(1.6)
                    .foregroundStyle(G.ink)
                    .padding(.horizontal, 4)
                    .padding(.top, 8)
                    .accessibilityAddTraits(.isHeader)

                HStack(spacing: 10) {
                    GlutDot(ok: false)
                    Text("Offline").font(.system(size: 14, weight: .semibold)).foregroundStyle(G.ink)
                    + Text(" · letzte bekannte Kacheln").font(.system(size: 14, weight: .semibold)).foregroundStyle(G.dim)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glass(radius: 26)

                UnreachableBanner(loading: model.loading, retry: retry)

                ForEach(model.state.tiles) { tile in
                    Button { open(OpenTile(tile: tile, url: tile.url)) } label: {
                        TileCard(tile: tile, badge: model.badges[tile.id])
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .refreshable { retry() }
    }
}

struct TileCard: View {
    let tile: Tile
    let badge: Badge?

    var body: some View {
        HStack(spacing: 16) {
            GlutIcon(symbol: tile.icon, hex: tile.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(tile.title)
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(G.ink)
                if let sub = tile.subtitle {
                    Text(sub)
                        .font(.system(size: 15))
                        .foregroundStyle(G.dim)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            if let label = badge?.label {
                Text(label)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(G.red, in: Capsule())
                    .shadow(color: G.red.opacity(0.7), radius: 6, y: 4)
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(G.faint)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .background(alignment: .topTrailing) {           // soft colour bloom in the corner (.g-bloom)
            Circle().fill(RadialGradient(colors: [ETCStyle.color(tile.color).opacity(0.35), .clear],
                                         center: .center, startRadius: 0, endRadius: 75))
                .frame(width: 150, height: 150).offset(x: 40, y: -40)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glass(radius: 28)
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tile.title + (badge?.label.map { ", \($0) offen" } ?? ""))
    }
}

struct UnreachableBanner: View {
    let loading: Bool
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(HomeState.unreachableTitle, systemImage: "wifi.exclamationmark")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(G.ink)
            Text(HomeState.unreachableBody)
                .font(.system(size: 15))
                .foregroundStyle(G.dim)
            GlutGoButton(title: "Nochmal", loading: loading, action: retry)
                .padding(.top, 4)
        }
        .padding(16)
        .background(G.red.opacity(0.16), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(G.red.opacity(0.45), lineWidth: 1))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}
