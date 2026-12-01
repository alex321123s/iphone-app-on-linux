import SwiftUI
import WebKit
import ETCCore

/// The start screen: the server's Glut web home (/etc-app/?app=1) in a web view.
/// Taps on tiles there open native full-screen tiles; if the server can't be reached the
/// native Glut fallback home (HomeView) shows instead.
@MainActor
final class WebHomeModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    enum Phase: Equatable { case loading, ready, failed }
    @Published var phase: Phase = .loading
    let webView: WKWebView
    var tiles: () -> [Tile] = { TilesStore.builtIn }
    var open: (OpenTile) -> Void = { _ in }
    var deepLink: (URL) -> Void = { _ in }

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.applicationNameForUserAgent = "ETCApp/1.1"
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false                       // the native glow shows until the page paints its own
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never   // the page pads for the notch itself
        let refresh = UIRefreshControl()
        refresh.tintColor = .white
        refresh.addTarget(self, action: #selector(pulled(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        load()
    }

    func load() {
        webView.load(URLRequest(url: WebHome.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8))
    }

    /// Back in the foreground: let the page refresh its badges without a white flash.
    func refreshQuietly() {
        guard phase == .ready else { return load() }
        webView.evaluateJavaScript("window.etcRefresh ? (window.etcRefresh(), 1) : 0") { [weak self] result, _ in
            if (result as? Int) != 1 { self?.webView.reload() }
        }
    }

    @objc private func pulled(_ sender: UIRefreshControl) {
        load()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { sender.endRefreshing() }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        switch WebHome.route(url, tiles: tiles(), mainFrame: action.targetFrame?.isMainFrame ?? true) {
        case .stay:
            decisionHandler(.allow)
        case .tile(let t):
            decisionHandler(.cancel)
            open(OpenTile(tile: t, url: url))
        case .deepLink:
            decisionHandler(.cancel)
            deepLink(url)
        case .outside:
            decisionHandler(.cancel)
            if action.targetFrame?.isMainFrame ?? true { UIApplication.shared.open(url) }
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url {
            if case .tile(let t) = WebHome.route(url, tiles: tiles()) { open(OpenTile(tile: t, url: url)) }
            else if !HostPolicy.allows(url) { UIApplication.shared.open(url) }
        }
        return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        withAnimation(.easeOut(duration: 0.35)) { phase = .ready }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    private func failed(_ error: Error) {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        withAnimation(.easeOut(duration: 0.25)) { phase = .failed }
    }
}

struct WebHomeView: View {
    @ObservedObject var model: WebHomeModel
    var body: some View {
        WebViewHost(webView: model.webView)
            .ignoresSafeArea()
            .opacity(model.phase == .ready ? 1 : 0)
    }
}
