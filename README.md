# iPhone app built on Linux, without a Mac

A small SwiftUI iPhone app ("ETC", a tile launcher for pages on your own server) that is written, unit-tested,
built and installed **from Linux only**, with [xtool](https://github.com/xtool-org/xtool), Swift for Linux and a
free Apple ID. No Mac, no Xcode GUI. The interesting part is the pipeline, not the app: the app is a thin native
shell around web pages.

**Status (December 2026):** works for me on one iPhone. The app has been built with xtool 1.24.0 and Swift 6.4 on
Ubuntu and installed by USB cable; the release pipeline produces unsigned `.ipa` files and a SideStore/AltStore
source. It is a personal project published as an example, not a product: no App Store build, no support promise,
and the default server address is a placeholder you must change.

## What's in here

```
app/                 the SwiftUI app (xtool / SwiftPM package)
  Sources/ETCCore/   Foundation-only logic: tile list, host allow-list, routing, offline state. Runs and is tested on Linux.
  Sources/Hello/     SwiftUI + WebKit views (iOS only; built by xtool with the iOS SDK)
  Tests/ETCCoreTests 21 unit tests, including the URL allow-list against spoofed host names
release/             ios-release (test, build unsigned .ipa, bump version, publish source.json), source tools + tests
launch-animation/    a Swift CLI that renders the app's launch animation to SVG frames on Linux, for review without a phone
env.sh               PATH and temp-folder settings for Swift + xtool
```

## How the app works

- The start screen is a web page from your server (`AppConfig.serverBase` + `/etc-app/?app=1`), so the look changes
  without reinstalling. Tiles come from `tiles.json` on the server, with a cached copy and a built-in fallback.
- Only hosts on an allow-list (`HostPolicy`: your server plus the public hosts in `AppConfig.publicHosts`) load inside
  the app; everything else opens in Safari. `tiles.json` cannot widen that list.
- The app holds **no login and no token**. Protection comes from the server being private (in my case reachable only
  on a Tailscale tailnet). If your server is public, add your own authentication.
- UI text is German.

Set your server in [`app/Sources/ETCCore/AppConfig.swift`](app/Sources/ETCCore/AppConfig.swift) and your own bundle ID
in `app/xtool.yml` (`com.example.etc` is a placeholder) before building.

## Run the tests (any Linux box, no iOS SDK needed)

```sh
cd app && ETC_CORE_ONLY=1 swift test        # Swift 6 toolchain; SwiftUI/WebKit targets are left out on Linux
python3 release/test_release.py             # source.json generator and validator on a fake .ipa
```

The same runs in CI in the official `swift` Docker image (`.github/workflows/test.yml`).

## Build and install on an iPhone (Linux)

1. Install Swift (e.g. with swiftly) and xtool 1.24.0 into `~/.local/bin`; `. ./env.sh` in every new terminal.
   `env.sh` moves temp files off `/tmp`, because a small tmpfs `/tmp` breaks the Xcode.xip extraction.
2. Download `Xcode_<version>.xip` from Apple's developer site yourself (Apple ID login, free) and run
   `xtool sdk install path/to/Xcode.xip`. This builds the Darwin SDK locally; it is never part of this repository.
3. `xtool auth login` with an Apple ID (a separate, throwaway Apple ID is a good idea: a free account has one
   development certificate).
4. Plug in the iPhone by USB, unlock, tap Trust. `cd app && xtool dev` builds, signs and installs.
   First time: enable Developer Mode on the phone and trust the developer profile in Settings.

**Free Apple ID limits:** apps stop opening after 7 days (rerun `xtool dev` by cable to re-sign), at most 3 sideloaded
apps, 10 new App IDs per 7 days.

**Gotchas I hit:** `xtool devices` waits forever when no iPhone is connected; `xtool launch` doesn't work on iOS 17+
(tap the app instead); AppImages that can't FUSE-mount need to be unpacked; xtool only sees USB devices on Linux.

### Updates without a cable (SideStore, optional)

`release/ios-release "what changed"` runs the tests, builds an **unsigned** `.ipa` (`xtool dev build --ipa`, never
`xtool dev`), bumps the version, checks the `.ipa` really carries it and prepends it to an AltStore/SideStore
`source.json` in `$OUT`. Settings are environment variables documented at the top of the script (`OUT`, `BASE_URL`,
optional `BUILD_HOST` to build over ssh on another Linux machine that has the SDK). SideStore then re-signs on the phone.
Note: don't sign with the same Apple ID in xtool and SideStore, or one revokes the other's certificate.
In late 2026 SideStore's Apple sign-in was broken for me, so I am back on the cable way.

## How this was built

Built together with Claude (Anthropic's coding agent) on my own Linux server: I made the decisions, tested on the
phone and reviewed; most of the code and scripts were written by the agent. This repository starts with a fresh history.

## License

MIT for the code, see [LICENSE](LICENSE). **Not covered by MIT:** the Eat the Chain icon and logo: `app/Resources/AppIcon.png`,
`launch-animation/contact-sheet.png`, `launch-animation/preview-30fps.mp4` and the `LaunchLogo` artwork data in both
`LaunchTimeline.swift` files. Details in [NOTICE](NOTICE); use your own icon and logo for your app.
xtool, Swift and Apple's SDK are not included; each comes under its own licence and Apple's terms.

---

**Kurz auf Deutsch:** Eine kleine iPhone-App (SwiftUI), komplett unter Linux geschrieben, getestet, gebaut und aufs
iPhone gebracht, ohne Mac: mit xtool, Swift für Linux und einer kostenlosen Apple-ID. Spannend ist die Pipeline, nicht
die App (eine schlanke native Hülle um Webseiten des eigenen Servers). Status: läuft bei mir auf einem iPhone,
kein App-Store-Produkt. Code unter MIT, App-Icon/Logo ausgenommen.
