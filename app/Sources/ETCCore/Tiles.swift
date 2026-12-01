import Foundation

/// One tile on the ETC home screen; comes from the server's tiles.json.
public struct Tile: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String?
    /// SF Symbol name.
    public let icon: String
    /// "#RRGGBB"
    public let color: String?
    public let url: URL
    public let badgeURL: URL?

    enum CodingKeys: String, CodingKey {
        case id, title, subtitle, icon, color, url
        case badgeURL = "badge_url"
    }

    public init(id: String, title: String, subtitle: String? = nil, icon: String, color: String? = nil,
                url: URL, badgeURL: URL? = nil) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.icon = icon
        self.color = color; self.url = url; self.badgeURL = badgeURL
    }
}

public struct TilesFile: Codable, Equatable, Sendable {
    public let version: Int
    public let tiles: [Tile]

    public static func decode(_ data: Data) throws -> TilesFile {
        try JSONDecoder().decode(TilesFile.self, from: data)
    }
}

/// Only these hosts load inside the app; everything else opens in Safari.
/// tiles.json can't widen this list (the app filters tiles by it).
public enum HostPolicy {
    public static let tailnetHost = AppConfig.serverHost
    public static let hosts: Set<String> = AppConfig.publicHosts.union([tailnetHost])

    public static func allows(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return false }
        return hosts.contains(host)
    }

    /// Frames/blank pages that never leave the app (about:blank, about:srcdoc, data:, blob:).
    public static func isInPage(_ url: URL) -> Bool {
        ["about", "data", "blob"].contains(url.scheme?.lowercased() ?? "")
    }

    public static func isTailnet(_ url: URL) -> Bool { url.host?.lowercased() == tailnetHost }
}

/// Badge from a tile's badge_url: {"total": n, "urgent": m}
public struct Badge: Codable, Equatable, Sendable {
    public let total: Int
    public let urgent: Int
    public init(total: Int, urgent: Int) { self.total = total; self.urgent = urgent }
    public static func decode(_ data: Data) throws -> Badge { try JSONDecoder().decode(Badge.self, from: data) }
    public var label: String? { total <= 0 ? nil : (total > 99 ? "99+" : String(total)) }
}

public enum HexColor {
    public static func rgb(_ hex: String) -> (r: Int, g: Int, b: Int)? {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, let v = Int(s, radix: 16) else { return nil }
        return ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF)
    }
}
