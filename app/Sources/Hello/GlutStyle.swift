import SwiftUI
import ETCCore

/// Native side of the Glut look (same palette as /etc-app/theme/glut.css):
/// dark blue-black ground, slow orange / rose / teal glow, frosted glass cards.
enum G {
    static func c(_ hex: String, _ alpha: Double = 1) -> Color {
        guard let v = HexColor.rgb(hex) else { return .gray }
        return Color(red: Double(v.r) / 255, green: Double(v.g) / 255, blue: Double(v.b) / 255).opacity(alpha)
    }
    /// hex mixed toward white (t > 0) or black (t < 0), like color-mix in glut.css (Color.mix needs iOS 18).
    static func shade(_ hex: String, _ t: Double) -> Color {
        guard let v = HexColor.rgb(hex) else { return .gray }
        let target = t > 0 ? 255.0 : 0.0, k = abs(t)
        func m(_ x: Int) -> Double { (Double(x) + (target - Double(x)) * k) / 255 }
        return Color(red: m(v.r), green: m(v.g), blue: m(v.b))
    }
    static let bg = c(Glut.bg)
    static let ink = c(Glut.ink)
    static let dim = c(Glut.ink, 0.64)
    static let faint = c(Glut.ink, 0.42)
    static let orange = c(Glut.orange)
    static let peach = c(Glut.peach)
    static let ok = c(Glut.ok)
    static let red = c(Glut.red)
    static let edge = Color.white.opacity(0.16)
    static let glass = Color.white.opacity(0.085)
}

/// The moving glow behind everything. Reduce Motion: the same glow, standing still.
struct GlutBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                G.bg
                RadialGradient(colors: [G.c(Glut.ember, 0.78), .clear], center: UnitPoint(x: 0.22, y: 0.18),
                               startRadius: 0, endRadius: max(w, h) * 0.55)
                    .offset(x: drift ? w * 0.06 : 0, y: drift ? h * 0.07 : 0)
                    .scaleEffect(drift ? 1.08 : 1)
                RadialGradient(colors: [G.c(Glut.rose, 0.62), .clear], center: UnitPoint(x: 0.82, y: 0.46),
                               startRadius: 0, endRadius: max(w, h) * 0.45)
                    .offset(x: drift ? -w * 0.05 : 0, y: drift ? h * 0.04 : 0)
                RadialGradient(colors: [G.c(Glut.teal, 0.7), .clear], center: UnitPoint(x: 0.25, y: 1.0),
                               startRadius: 0, endRadius: max(w, h) * 0.5)
                    .offset(x: drift ? w * 0.18 : 0, y: drift ? -h * 0.14 : 0)
                    .scaleEffect(drift ? 0.92 : 1)
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 18).repeatForever(autoreverses: true), value: drift)
        }
        .ignoresSafeArea()
        .onAppear { if !reduceMotion { drift = true } }
        .accessibilityHidden(true)
    }
}

/// Frosted glass panel, like .g-card / .g-glass.
struct GlassBackground<S: InsettableShape>: View {
    let shape: S
    var body: some View {
        shape.fill(.ultraThinMaterial)
            .overlay(shape.fill(G.glass))
            .overlay(shape.strokeBorder(G.edge, lineWidth: 1))
            .overlay(alignment: .top) {
                shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.22), .clear],
                                                  startPoint: .top, endPoint: .center), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.45), radius: 20, y: 14)
    }
}

extension View {
    func glass(radius: CGFloat = 28) -> some View {
        background(GlassBackground(shape: RoundedRectangle(cornerRadius: radius, style: .continuous)))
    }
}

/// Colourful squircle icon (.g-icon): light-to-dark gradient of the tile colour plus a soft glow.
struct GlutIcon: View {
    let symbol: String
    let hex: String?
    var size: CGFloat = 54

    var body: some View {
        let hx = (hex.flatMap(HexColor.rgb) != nil ? hex : nil) ?? Glut.orange
        let base = G.c(hx)
        Image(systemName: symbol)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .fill(LinearGradient(colors: [G.shade(hx, 0.28), base, G.shade(hx, -0.25)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: .center), lineWidth: 1))
                    .shadow(color: base.opacity(0.6), radius: 8, y: 6)
            )
    }
}

/// Primary Glut button (.g-btn.go): warm white with an orange glow.
struct GlutGoButton: View {
    let title: String
    var loading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if loading { ProgressView().tint(Color(red: 0.1, green: 0.07, blue: 0.06)) }
                Text(title).font(.system(size: 17, weight: .semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Color(red: 0.1, green: 0.07, blue: 0.06))
            .background(LinearGradient(colors: [.white, Color(red: 0.91, green: 0.89, blue: 0.87)], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: G.orange.opacity(0.6), radius: 10, y: 8)
        }
        .buttonStyle(PressStyle())
        .disabled(loading)
    }
}

/// Glowing status dot (.g-dot): green = server ok, soft red = offline.
struct GlutDot: View {
    let ok: Bool
    var body: some View {
        Circle().fill(ok ? G.ok : G.c(Glut.redSoft))
            .frame(width: 8, height: 8)
            .shadow(color: ok ? G.ok : .clear, radius: 4)
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}
