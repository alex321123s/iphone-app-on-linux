import XCTest
import Foundation
@testable import ETCCore

private let base = "https://server.example.ts.net:8449"

private let sampleJSON = """
{"version":1,"updated":"2026-11-30","tiles":[
 {"id":"social","title":"Social","subtitle":"Posts","icon":"bubble.left.fill","color":"#E4572E",
  "url":"\(base)/posts/tile/","badge_url":"\(base)/posts/api/badge"},
 {"id":"evil","title":"Evil","icon":"x","color":"#000000","url":"https://evil.ts.net/"},
 {"id":"plain","title":"Plain","icon":"x","color":"#000000","url":"http://eatthechain.de/"},
 {"id":"eatthechain","title":"Eat the Chain","icon":"fork.knife","color":"#2BA84A","url":"https://eatthechain.de/","extra":"ignored"}
]}
"""

final class FakeFetcher: TilesFetching, @unchecked Sendable {
    var result: Result<Data, Error>
    var calls = 0
    init(_ r: Result<Data, Error>) { result = r }
    func fetch(_ url: URL) async throws -> Data { calls += 1; return try result.get() }
}

final class ETCCoreTests: XCTestCase {
    var cacheURL: URL!

    override func setUp() {
        cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("etc-test-\(UUID().uuidString).json")
    }
    override func tearDown() { try? FileManager.default.removeItem(at: cacheURL) }

    func testDecodeTilesJson() throws {
        let file = try TilesFile.decode(Data(sampleJSON.utf8))
        XCTAssertEqual(file.version, 1)
        XCTAssertEqual(file.tiles.count, 4)
        let s = file.tiles[0]
        XCTAssertEqual(s.id, "social")
        XCTAssertEqual(s.subtitle, "Posts")
        XCTAssertEqual(s.badgeURL?.absoluteString, "\(base)/posts/api/badge")
        XCTAssertNil(file.tiles[3].subtitle)
    }

    func testHostAllowlist() {
        XCTAssertTrue(HostPolicy.allows(URL(string: "\(base)/posts/tile/")!))
        XCTAssertTrue(HostPolicy.allows(URL(string: "https://eatthechain.de/x")!))
        XCTAssertTrue(HostPolicy.allows(URL(string: "https://WWW.EatTheChain.de/")!))
        XCTAssertFalse(HostPolicy.allows(URL(string: "https://evil.ts.net/")!))
        XCTAssertFalse(HostPolicy.allows(URL(string: "https://server.example.ts.net.evil.com/")!))
        XCTAssertFalse(HostPolicy.allows(URL(string: "http://eatthechain.de/")!))
        XCTAssertTrue(HostPolicy.isInPage(URL(string: "about:blank")!))
        XCTAssertFalse(HostPolicy.isInPage(URL(string: "https://evil.ts.net/")!))
    }

    func testStoreFiltersForeignHosts() async throws {
        let store = TilesStore(sourceURL: TilesStore.defaultSource,
                               fetcher: FakeFetcher(.success(Data(sampleJSON.utf8))), cacheURL: cacheURL)
        let r = await store.load()
        XCTAssertEqual(r.source, .live)
        XCTAssertEqual(r.tiles.map(\.id), ["social", "eatthechain"])
    }

    func testUnreachableUsesCache() async throws {
        let ok = TilesStore(sourceURL: TilesStore.defaultSource,
                            fetcher: FakeFetcher(.success(Data(sampleJSON.utf8))), cacheURL: cacheURL)
        _ = await ok.load()
        let down = TilesStore(sourceURL: TilesStore.defaultSource,
                              fetcher: FakeFetcher(.failure(URLError(.cannotFindHost))), cacheURL: cacheURL)
        let r = await down.load()
        XCTAssertEqual(r.source, .cached)
        XCTAssertEqual(r.tiles.map(\.id), ["social", "eatthechain"])
        let state = HomeState(r)
        XCTAssertEqual(state.banner, .unreachable)
        XCTAssertEqual(HomeState.unreachableTitle, "Server nicht erreichbar – Tailscale an?")
    }

    func testUnreachableWithoutCacheUsesBuiltIn() async {
        let down = TilesStore(sourceURL: TilesStore.defaultSource,
                              fetcher: FakeFetcher(.failure(URLError(.timedOut))), cacheURL: cacheURL)
        let r = await down.load()
        XCTAssertEqual(r.source, .builtIn)
        XCTAssertEqual(r.tiles.map(\.id), ["social", "followups"])
        XCTAssertEqual(HomeState(r).banner, .unreachable)
    }

    func testBrokenJsonFallsBackAndKeepsCache() async {
        let ok = TilesStore(sourceURL: TilesStore.defaultSource,
                            fetcher: FakeFetcher(.success(Data(sampleJSON.utf8))), cacheURL: cacheURL)
        _ = await ok.load()
        let broken = TilesStore(sourceURL: TilesStore.defaultSource,
                                fetcher: FakeFetcher(.success(Data("<html>".utf8))), cacheURL: cacheURL)
        let r = await broken.load()
        XCTAssertEqual(r.source, .cached)
        XCTAssertEqual(r.tiles.count, 2)
    }

    func testLiveHasNoBanner() async {
        let ok = TilesStore(sourceURL: TilesStore.defaultSource,
                            fetcher: FakeFetcher(.success(Data(sampleJSON.utf8))), cacheURL: cacheURL)
        let r = await ok.load()
        XCTAssertNil(HomeState(r).banner)
    }

    func testBuiltInTilesAreAllowed() {
        XCTAssertFalse(TilesStore.builtIn.isEmpty)
        for t in TilesStore.builtIn { XCTAssertTrue(HostPolicy.allows(t.url), t.id) }
        XCTAssertTrue(HostPolicy.allows(TilesStore.defaultSource))
    }

    func testDeepLinkParses() {
        XCTAssertEqual(DeepLink.parse(URL(string: "etc://tile/social/x")!)?.tileId, "social")
        XCTAssertEqual(DeepLink.parse(URL(string: "etc://tile/social/x")!)?.path, "x")
        XCTAssertEqual(DeepLink.parse(URL(string: "etc://tile/followups")!)?.tileId, "followups")
        XCTAssertNil(DeepLink.parse(URL(string: "etc://tile/followups")!)?.path)
        XCTAssertNil(DeepLink.parse(URL(string: "https://tile/social")!))
        XCTAssertNil(DeepLink.parse(URL(string: "etc://other/social")!))
        XCTAssertNil(DeepLink.parse(URL(string: "etc://tile/")!))
    }

    func testErrorTextTailnet() {
        let tail = URL(string: "\(base)/posts/tile/")!
        let pub = URL(string: "https://eatthechain.de/")!
        XCTAssertEqual(LoadErrorText.title(code: URLError.cannotFindHost.rawValue, url: tail),
                       "Server nicht erreichbar – Tailscale an?")
        XCTAssertEqual(LoadErrorText.title(code: URLError.timedOut.rawValue, url: tail),
                       "Server nicht erreichbar – Tailscale an?")
        XCTAssertEqual(LoadErrorText.title(code: URLError.notConnectedToInternet.rawValue, url: pub),
                       "Kein Internet")
        XCTAssertEqual(LoadErrorText.title(code: URLError.cannotFindHost.rawValue, url: pub),
                       "Seite lädt nicht")
        XCTAssertNil(LoadErrorText.title(code: URLError.cancelled.rawValue, url: tail))
    }

    func testBadgeDecode() throws {
        let b = try Badge.decode(Data(#"{"total":3,"urgent":1}"#.utf8))
        XCTAssertEqual(b, Badge(total: 3, urgent: 1))
        XCTAssertEqual(b.label, "3")
        XCTAssertNil(Badge(total: 0, urgent: 0).label)
        XCTAssertEqual(Badge(total: 120, urgent: 0).label, "99+")
    }

    func testColorHex() {
        XCTAssertEqual(HexColor.rgb("#E4572E")?.r, 0xE4)
        XCTAssertEqual(HexColor.rgb("2BA84A")?.b, 0x4A)
        XCTAssertNil(HexColor.rgb("#zzz"))
    }
}
