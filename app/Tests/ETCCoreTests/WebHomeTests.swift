import XCTest
import Foundation
@testable import ETCCore

private let base = "https://server.example.ts.net:8449"
private func u(_ s: String) -> URL { URL(string: s)! }

final class WebHomeTests: XCTestCase {
    let tiles = TilesStore.builtIn + [
        Tile(id: "eatthechain", title: "Eat the Chain", icon: "fork.knife", url: u("https://eatthechain.de/")),
        Tile(id: "bewerbungen", title: "Bewerbungen", icon: "envelope", url: u("\(base)/bewerbungen-review/")),
    ]

    func testHomeStaysInHomeView() {
        XCTAssertEqual(WebHome.route(WebHome.url, tiles: tiles), .stay)
        XCTAssertEqual(WebHome.route(u("\(base)/etc-app/"), tiles: tiles), .stay)
        XCTAssertEqual(WebHome.route(u("\(base)/etc-app/index.html#x"), tiles: tiles), .stay)
        XCTAssertEqual(WebHome.route(u("about:blank"), tiles: tiles), .stay)
    }

    func testTileLinksOpenNativeTiles() {
        guard case .tile(let s) = WebHome.route(u("\(base)/posts/tile/"), tiles: tiles) else { return XCTFail() }
        XCTAssertEqual(s.id, "social")
        guard case .tile(let f) = WebHome.route(u("\(base)/etc-app/followups/"), tiles: tiles) else { return XCTFail() }
        XCTAssertEqual(f.id, "followups")
        guard case .tile(let b) = WebHome.route(u("\(base)/bewerbungen-review/?tab=offen"), tiles: tiles) else { return XCTFail() }
        XCTAssertEqual(b.id, "bewerbungen")
        guard case .tile(let e) = WebHome.route(u("https://eatthechain.de/"), tiles: tiles) else { return XCTFail() }
        XCTAssertEqual(e.id, "eatthechain")
    }

    func testSubPathMatchesLongestTile() {
        guard case .tile(let s) = WebHome.route(u("\(base)/posts/tile/folder/etc"), tiles: tiles) else { return XCTFail() }
        XCTAssertEqual(s.id, "social")
        // "/posts/tilex" is not under "/posts/tile/"
        guard case .tile(let other) = WebHome.route(u("\(base)/posts/tilex"), tiles: tiles) else { return XCTFail() }
        XCTAssertEqual(other.id, "link")
    }

    func testOutsideAndPlainHttpLeave() {
        XCTAssertEqual(WebHome.route(u("https://example.com/"), tiles: tiles), .outside)
        XCTAssertEqual(WebHome.route(u("http://eatthechain.de/"), tiles: tiles), .outside)
        XCTAssertEqual(WebHome.route(u("mailto:a@b.de"), tiles: tiles), .outside)
        XCTAssertEqual(WebHome.route(u("https://server.example.ts.net:9999/x"), tiles: tiles).isTileOrOutside, true)
    }

    func testSubFramesNeverBecomeTiles() {
        XCTAssertEqual(WebHome.route(u("\(base)/posts/tile/"), tiles: tiles, mainFrame: false), .stay)
        XCTAssertEqual(WebHome.route(u("https://evil.example/"), tiles: tiles, mainFrame: false), .outside)
    }

    func testDeepLinkFromPage() {
        XCTAssertEqual(WebHome.route(u("etc://tile/social/folder/etc"), tiles: tiles),
                       .deepLink(tileId: "social", path: "folder/etc"))
    }

    func testUnknownTailnetPageOpensFramelessAsETC() {
        guard case .tile(let t) = WebHome.route(u("\(base)/new-thing/"), tiles: tiles) else { return XCTFail() }
        XCTAssertEqual(t.title, "ETC")
        XCTAssertEqual(TileFrame.of(t), .fullBleed)
    }

    func testEatTheChainIsFramed() {
        XCTAssertEqual(TileFrame.of(Tile(id: "etc", title: "Eat the Chain", icon: "fork.knife", url: u("https://eatthechain.de/"))), .framed)
        XCTAssertEqual(TileFrame.of(TilesStore.builtIn[0]), .fullBleed)
    }

    func testGlutPaletteParses() {
        for hex in [Glut.bg, Glut.ink, Glut.orange, Glut.ember, Glut.rose, Glut.teal, Glut.peach, Glut.ok, Glut.red, Glut.redSoft] {
            XCTAssertNotNil(HexColor.rgb(hex), hex)
        }
    }
}

private extension WebHome.Route {
    var isTileOrOutside: Bool { if case .stay = self { return false }; return true }
}
