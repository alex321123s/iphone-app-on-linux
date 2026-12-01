import Foundation

/// What the home screen shows, derived from a load result (pure, testable on Linux).
public struct HomeState: Equatable, Sendable {
    public enum Banner: Equatable, Sendable { case unreachable }

    public static let unreachableTitle = "Server nicht erreichbar – Tailscale an?"
    public static let unreachableBody = "Die Kacheln kommen vom eigenen Server. Tailscale einschalten, dann „Nochmal“."

    public let tiles: [Tile]
    public let banner: Banner?

    public init(tiles: [Tile] = TilesStore.builtIn, banner: Banner? = nil) {
        self.tiles = tiles; self.banner = banner
    }

    public init(_ r: TilesResult) {
        tiles = r.tiles
        banner = r.source == .live ? nil : .unreachable
    }
}

/// Error text for a tile page that failed to load (URLError codes as Int, so it works on Linux too).
public enum LoadErrorText {
    static let serverCodes: Set<Int> = [
        URLError.cannotFindHost.rawValue, URLError.cannotConnectToHost.rawValue, URLError.timedOut.rawValue,
        URLError.networkConnectionLost.rawValue, URLError.dnsLookupFailed.rawValue,
        URLError.secureConnectionFailed.rawValue, URLError.notConnectedToInternet.rawValue,
    ]

    /// nil = not an error worth showing (e.g. a cancelled navigation).
    public static func title(code: Int, url: URL?) -> String? {
        if code == URLError.cancelled.rawValue { return nil }
        if let url, HostPolicy.isTailnet(url), serverCodes.contains(code) { return HomeState.unreachableTitle }
        if code == URLError.notConnectedToInternet.rawValue { return "Kein Internet" }
        return "Seite lädt nicht"
    }
}

/// etc://tile/<id>[/<path>]
public enum DeepLink {
    public static let scheme = "etc"

    public static func parse(_ url: URL) -> (tileId: String, path: String?)? {
        guard url.scheme?.lowercased() == scheme, url.host == "tile" else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        guard let id = parts.first, !id.isEmpty else { return nil }
        let rest = parts.dropFirst().joined(separator: "/")
        return (id, rest.isEmpty ? nil : rest)
    }
}
