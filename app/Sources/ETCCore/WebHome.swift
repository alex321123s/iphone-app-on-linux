import Foundation

/// The app's start screen is the server's Glut web home (look changes need no reinstall).
/// This decides, for every navigation inside that home web view, what the native shell does.
public enum WebHome {
    /// `?app=1` tells the page it runs inside the app (it can hide web-only bits).
    public static let url = URL(string: "\(AppConfig.serverBase)/etc-app/?app=1")!

    public enum Route: Equatable, Sendable {
        /// Load inside the home web view (the home page itself, reloads, about:blank, data:, blob:).
        case stay
        /// Open as a full-screen native tile (Glut header; external sites get a Glut frame).
        case tile(Tile)
        /// Leave the app (mailto:, tel:, other sites, plain http).
        case outside
        /// etc://tile/<id>[/<path>]
        case deepLink(tileId: String, path: String?)
    }

    /// True for the home page itself: same host + /etc-app/ or /etc-app/index.html (any query, any fragment).
    public static func isHome(_ u: URL) -> Bool {
        guard HostPolicy.allows(u), u.host?.lowercased() == url.host, u.port == url.port else { return false }
        let p = u.path.isEmpty ? "/" : u.path
        return p == "/etc-app" || p == "/etc-app/" || p == "/etc-app/index.html"
    }

    /// The tile whose url is the longest prefix of `u` (scheme+host+port equal, path starts with the tile path).
    public static func match(_ u: URL, in tiles: [Tile]) -> Tile? {
        tiles
            .filter { sameOrigin($0.url, u) && pathPrefix($0.url.path, of: u.path) }
            .max { $0.url.path.count < $1.url.path.count }
    }

    public static func route(_ u: URL, tiles: [Tile], mainFrame: Bool = true) -> Route {
        if let link = DeepLink.parse(u) { return .deepLink(tileId: link.tileId, path: link.path) }
        if HostPolicy.isInPage(u) || isHome(u) { return .stay }
        // Sub-frames (embeds) and fetches never become tiles.
        if !mainFrame { return HostPolicy.allows(u) ? .stay : .outside }
        guard HostPolicy.allows(u) else { return .outside }
        if let t = match(u, in: tiles) { return .tile(t) }
        // An allowed page that is not (yet) in the tile list: open it framed, titled by its host.
        let title = HostPolicy.isTailnet(u) ? "ETC" : (u.host ?? "Seite")
        return .tile(Tile(id: "link", title: title, subtitle: u.host, icon: "globe", color: "#FF7A3D", url: u))
    }

    static func sameOrigin(_ a: URL, _ b: URL) -> Bool {
        a.scheme?.lowercased() == b.scheme?.lowercased() && a.host?.lowercased() == b.host?.lowercased()
            && (a.port ?? 443) == (b.port ?? 443)
    }

    static func pathPrefix(_ tilePath: String, of path: String) -> Bool {
        let t = tilePath.isEmpty ? "/" : tilePath
        let p = path.isEmpty ? "/" : path
        if t == "/" { return true }
        let tt = t.hasSuffix("/") ? String(t.dropLast()) : t
        return p == tt || p.hasPrefix(tt + "/")
    }
}

/// How a tile is framed in the app: own server pages fill the screen; outside sites
/// (eatthechain.de) sit in a Glut glass frame so the public site keeps its own look.
public enum TileFrame: Equatable, Sendable {
    case fullBleed, framed
    public static func of(_ t: Tile) -> TileFrame { HostPolicy.isTailnet(t.url) ? .fullBleed : .framed }
}

/// The Glut palette (same values as /etc-app/theme/glut.css; a server test keeps them in sync).
public enum Glut {
    public static let bg = "#0B0D1C"
    public static let ink = "#F6F1EC"
    public static let orange = "#FF7A3D"
    public static let ember = "#F04E13"
    public static let rose = "#B8336A"
    public static let teal = "#0F6E7A"
    public static let peach = "#FFB08A"
    public static let ok = "#5BE3A0"
    public static let red = "#FF3B30"
    public static let redSoft = "#FF8A80"
}
