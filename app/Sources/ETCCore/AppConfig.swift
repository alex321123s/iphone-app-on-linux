import Foundation

/// The one place to point the app at your own server. The example values are placeholders:
/// set `serverHost` (and the port your server listens on) before building.
/// The server is expected to be private (e.g. a Tailscale tailnet host): the app carries no login or token.
public enum AppConfig {
    public static let serverHost = "server.example.ts.net"
    public static let serverPort = 8449
    public static var serverBase: String { "https://\(serverHost):\(serverPort)" }
    /// Public sites that may also open inside the app (shown in a glass frame).
    public static let publicHosts: Set<String> = ["eatthechain.de", "www.eatthechain.de"]
}
