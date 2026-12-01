import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol TilesFetching: Sendable {
    func fetch(_ url: URL) async throws -> Data
}

/// Real network fetch with a short timeout (Tailscale off = fail fast, not a spinner forever).
public struct URLSessionFetcher: TilesFetching {
    public init() {}
    public func fetch(_ url: URL) async throws -> Data {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

public enum TilesSource: Equatable, Sendable { case live, cached, builtIn }

public struct TilesResult: Equatable, Sendable {
    public let tiles: [Tile]
    public let source: TilesSource
}

/// Loads tiles.json from the server; falls back to the last good copy, then to the built-in list.
public final class TilesStore: Sendable {
    public static let defaultSource = URL(string: "\(AppConfig.serverBase)/etc-app/tiles.json")!

    /// Used only before the first successful load (fresh install with Tailscale off).
    public static let builtIn: [Tile] = [
        Tile(id: "social", title: "Social", subtitle: "Posts freigeben – was wartet auf dich",
             icon: "bubble.left.and.bubble.right.fill", color: "#E4572E",
             url: URL(string: "\(AppConfig.serverBase)/posts/tile/")!,
             badgeURL: URL(string: "\(AppConfig.serverBase)/posts/api/badge")!),
        Tile(id: "followups", title: "Follow-ups", subtitle: "Wem du antwortest, auf wen du wartest",
             icon: "arrowshape.turn.up.left.2.fill", color: "#3A86FF",
             url: URL(string: "\(AppConfig.serverBase)/etc-app/followups/")!),
    ]

    let sourceURL: URL
    let fetcher: TilesFetching
    let cacheURL: URL

    public init(sourceURL: URL = TilesStore.defaultSource, fetcher: TilesFetching = URLSessionFetcher(),
                cacheURL: URL = TilesStore.defaultCacheURL) {
        self.sourceURL = sourceURL; self.fetcher = fetcher; self.cacheURL = cacheURL
    }

    public static var defaultCacheURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return dir.appendingPathComponent("etc-tiles.json")
    }

    static func allowed(_ file: TilesFile) -> [Tile] {
        file.tiles.filter { HostPolicy.allows($0.url) && ($0.badgeURL.map(HostPolicy.allows) ?? true) }
    }

    public func load() async -> TilesResult {
        if let data = try? await fetcher.fetch(sourceURL), let file = try? TilesFile.decode(data) {
            let tiles = Self.allowed(file)
            if !tiles.isEmpty {
                try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(),
                                                         withIntermediateDirectories: true)
                try? data.write(to: cacheURL, options: .atomic)
                return TilesResult(tiles: tiles, source: .live)
            }
        }
        if let data = try? Data(contentsOf: cacheURL), let file = try? TilesFile.decode(data) {
            let tiles = Self.allowed(file)
            if !tiles.isEmpty { return TilesResult(tiles: tiles, source: .cached) }
        }
        return TilesResult(tiles: Self.builtIn, source: .builtIn)
    }
}
