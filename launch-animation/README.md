# Launch animation preview

The app's launch animation lives in `app/Sources/Hello/LaunchTimeline.swift` (geometry and timing, Foundation only)
and `LaunchAnimationView.swift` (SwiftUI Canvas). To review it without a phone, `tool/` (a Swift CLI that links the
same `LaunchTimeline.swift`) writes SVG frames with the same numbers, and `render.sh` turns them into PNGs with
headless Chrome. `contact-sheet.png` and `preview-30fps.mp4` are the result. This is not a phone render.

    cd tool && swift build -c release && .build/release/frames ../svg 0.1 0.3 0.5 0.7 0.9 1.2 1.6 && ../render.sh
