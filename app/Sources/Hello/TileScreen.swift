import SwiftUI
import WebKit
import ETCCore

/// A JavaScript alert/confirm from the page, shown as a SwiftUI alert.
struct JSDialog: Identifiable {
    let id = UUID()
    let message: String
    let isConfirm: Bool
    let done: (Bool) -> Void
}

@MainActor
final class TileWebModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    @Published var loading = true
    @Published var errorTitle: String?
    @Published var dialog: JSDialog?
    @Published var canGoBack = false
    let webView: WKWebView
    private var lastURL: URL

    init(url: URL) {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()          // localStorage survives app restarts (Follow-ups data)
        config.allowsInlineMediaPlayback = true
        webView = WKWebView(frame: .zero, configuration: config)
        lastURL = url
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0x0B / 255, green: 0x0D / 255, blue: 0x1C / 255, alpha: 1)   // Glut ground
        webView.scrollView.backgroundColor = webView.backgroundColor
        load(url)
    }

    func load(_ url: URL) {
        errorTitle = nil
        loading = true
        lastURL = url
        webView.load(URLRequest(url: url, timeoutInterval: 10))
    }

    func retry() { load(webView.url ?? lastURL) }

    // MARK: navigation
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        if HostPolicy.allows(url) || HostPolicy.isInPage(url) { return decisionHandler(.allow) }
        // Everything else (mailto:, tel:, other sites) leaves the app.
        if action.targetFrame?.isMainFrame ?? true { UIApplication.shared.open(url) }
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        errorTitle = nil
        canGoBack = webView.canGoBack
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    private func fail(_ error: Error) {
        loading = false
        let ns = error as NSError
        if let failing = ns.userInfo[NSURLErrorFailingURLErrorKey] as? URL { lastURL = failing }
        if ns.domain == NSURLErrorDomain {
            errorTitle = LoadErrorText.title(code: ns.code, url: lastURL)
        } else if ns.domain != "WebKitErrorDomain" || ns.code != 102 {   // 102 = frame load interrupted (downloads)
            errorTitle = "Seite lädt nicht"
        }
    }

    // MARK: UI (target=_blank, alert, confirm, mic/camera)
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url {
            if HostPolicy.allows(url) { webView.load(action.request) } else { UIApplication.shared.open(url) }
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor () -> Void) {
        dialog = JSDialog(message: message, isConfirm: false) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (Bool) -> Void) {
        dialog = JSDialog(message: message, isConfirm: true) { ok in completionHandler(ok) }
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
        decisionHandler(HostPolicy.hosts.contains(origin.host.lowercased()) && origin.protocol == "https" ? .prompt : .deny)
    }
}

struct WebViewHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// Full-screen tile in Glut: glass header (back to the home, tile icon + title, reload) over the glow.
/// Own server pages fill the screen; outside sites (eatthechain.de) sit in a rounded glass frame
/// so the public site keeps its own look inside the Glut app.
struct TileScreen: View {
    let tile: Tile
    @StateObject private var model: TileWebModel
    @Environment(\.dismiss) private var dismiss

    init(tile: Tile, startURL: URL) {
        self.tile = tile
        _model = StateObject(wrappedValue: TileWebModel(url: startURL))
    }

    private var framed: Bool { TileFrame.of(tile) == .framed }

    var body: some View {
        ZStack {
            GlutBackground()
            VStack(spacing: framed ? 10 : 0) {
                header
                    .padding(.horizontal, 10)
                    .padding(.bottom, framed ? 0 : 8)
                ZStack {
                    WebViewHost(webView: model.webView)
                        .opacity(model.errorTitle == nil ? 1 : 0)
                    if model.loading && model.errorTitle == nil {
                        ProgressView().controlSize(.large).tint(G.peach)
                    }
                    if let title = model.errorTitle {
                        TileError(title: title, isTailnet: HostPolicy.isTailnet(tile.url),
                                  retry: { model.retry() }, close: { dismiss() })
                    }
                }
                .modifier(FrameIfOutside(on: framed))
            }
        }
        .alert(model.dialog?.message ?? "", isPresented: Binding(
            get: { model.dialog != nil },
            set: { if !$0 { model.dialog = nil } })) {
            if let d = model.dialog {
                if d.isConfirm {
                    Button("Abbrechen", role: .cancel) { d.done(false); model.dialog = nil }
                    Button("OK") { d.done(true); model.dialog = nil }
                } else {
                    Button("OK") { d.done(true); model.dialog = nil }
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(G.ink)
                    .frame(width: 44, height: 44)
                    .glass(radius: 22)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Zurück zu den Kacheln")

            HStack(spacing: 10) {
                GlutIcon(symbol: tile.icon, hex: tile.color, size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text(tile.title).font(.system(size: 17, weight: .bold)).foregroundStyle(G.ink).lineLimit(1)
                    if framed, let host = tile.url.host {
                        Text(host).font(.system(size: 12, weight: .medium)).foregroundStyle(G.dim).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 7).padding(.trailing, 12)
            .frame(height: 44)
            .glass(radius: 22)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Button { model.retry() } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(G.ink)
                    .frame(width: 44, height: 44)
                    .glass(radius: 22)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Neu laden")
        }
        .padding(.top, 4)
    }
}

/// Outside sites: rounded glass frame with a little air around it; own pages: full bleed.
struct FrameIfOutside: ViewModifier {
    let on: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if on {
            content
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(G.edge, lineWidth: 1))
                .shadow(color: .black.opacity(0.5), radius: 24, y: 12)
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
        } else {
            content.ignoresSafeArea(edges: .bottom)
        }
    }
}

struct TileError: View {
    let title: String
    let isTailnet: Bool
    let retry: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 48, weight: .semibold)).foregroundStyle(G.peach)
                .shadow(color: G.orange.opacity(0.7), radius: 12)
            Text(title).font(.system(size: 22, weight: .bold)).foregroundStyle(G.ink).multilineTextAlignment(.center)
            if isTailnet {
                Text("Diese Kachel kommt vom eigenen Server. Tailscale-VPN einschalten (nicht LocalDevVPN), dann „Nochmal“.")
                    .font(.system(size: 16)).foregroundStyle(G.dim).multilineTextAlignment(.center)
            }
            GlutGoButton(title: "Nochmal", action: retry)
            Button(action: close) {
                Text("Zurück zu den Kacheln").font(.system(size: 17, weight: .semibold)).foregroundStyle(G.ink)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
        }
        .padding(24)
        .glass(radius: 28)
        .padding(20)
    }
}
