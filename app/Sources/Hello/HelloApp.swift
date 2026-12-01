import SwiftUI

@main
struct HelloApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
        }
    }
}

/// Glut glow, the home (server web home or native fallback) and the opening animation on top
/// until it ends (or is tapped away). When the animation fades, the glow blooms in behind it.
struct RootView: View {
    @State private var showIntro = true
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            G.bg.ignoresSafeArea()
            GlutBackground()
                .opacity(glow ? 1 : 0)
                .scaleEffect(glow || reduceMotion ? 1 : 1.12)
            HomeView()
                .opacity(showIntro ? 0 : 1)
            if showIntro {
                LaunchAnimationView {
                    withAnimation(.easeOut(duration: 0.25)) { showIntro = false }
                    withAnimation(.easeOut(duration: reduceMotion ? 0.2 : 0.7)) { glow = true }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
    }
}
