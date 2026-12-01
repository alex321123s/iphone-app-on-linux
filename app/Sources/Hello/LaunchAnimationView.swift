import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Opening animation: the man opens wide, bites through the chain (crunch), the bitten-off
/// piece drops away, then everything pushes in and fades into the app. ~1.9 s, tap to skip.
/// Reduce Motion: the still logo for a moment, then a plain fade.
struct LaunchAnimationView: View {
    var onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var finished = false

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let pose = reduceMotion ? LaunchPose.still : LaunchPose.at(timeline.date.timeIntervalSince(start))
            ZStack {
                LaunchColors.ground.ignoresSafeArea()
                LaunchLogoCanvas(pose: pose)
            }
            .opacity(pose.overlayOpacity)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Eat the Chain")
        .accessibilityHint("Tap to skip")
        .accessibilityAddTraits(.isButton)
        .task {
            if reduceMotion {
                try? await Task.sleep(for: .seconds(0.9))
            } else {
                try? await Task.sleep(for: .seconds(LaunchPose.crunchTime))
                if finished { return }
                #if canImport(UIKit)
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.8)
                #endif
                try? await Task.sleep(for: .seconds(LaunchPose.duration - LaunchPose.crunchTime))
            }
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}

enum LaunchColors {
    static func color(_ c: (r: Int, g: Int, b: Int)) -> Color {
        Color(red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255)
    }
    static let ground = color(LaunchLogo.ground)
    static let ink = color(LaunchLogo.ink)
    static let chain = color(LaunchLogo.chainColor)
}

/// Draws the split logo for one pose.
struct LaunchLogoCanvas: View {
    var pose: LaunchPose

    private static let head: Path = {
        var p = Path()
        for c in LaunchLogo.headCommands {
            switch c {
            case let .move(x, y): p.move(to: CGPoint(x: x, y: y))
            case let .line(x, y): p.addLine(to: CGPoint(x: x, y: y))
            case let .quad(cx, cy, x, y): p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
            case .close: p.closeSubpath()
            }
        }
        let e = LaunchLogo.eye
        p.addEllipse(in: CGRect(x: e.cx - e.r, y: e.cy - e.r, width: 2 * e.r, height: 2 * e.r))
        return p
    }()

    private static func polygon(_ pts: [(Double, Double)]) -> Path {
        var p = Path()
        p.addLines(pts.map { CGPoint(x: $0.0, y: $0.1) })
        p.closeSubpath()
        return p
    }
    private static let jaw = polygon(LaunchLogo.jawPolygon)
    private static let skullCut = polygon(LaunchLogo.skullCutPolygon)

    private static func link(_ l: (x: Double, y: Double, w: Double, h: Double, r: Double)) -> Path {
        Path(roundedRect: CGRect(x: l.x, y: l.y, width: l.w, height: l.h), cornerRadius: l.r, style: .circular)
    }
    private static let mouthLink = link(LaunchLogo.mouthLink)
    private static let outerLink = link(LaunchLogo.outerLink)
    private static let arc: Path = {
        let a = LaunchLogo.arc
        var p = Path()
        p.move(to: CGPoint(x: a.cx - a.r, y: a.cy))
        p.addArc(tangent1End: CGPoint(x: a.cx - a.r, y: a.cy + a.r), tangent2End: CGPoint(x: a.cx, y: a.cy + a.r), radius: a.r)
        return p
    }()

    var body: some View {
        Canvas { ctx, size in
            let vb = LaunchLogo.viewBox
            let fit = min(size.width * 0.7 / vb.w, size.height * 0.45 / vb.h)
            let s = fit * pose.logoScale
            ctx.opacity = pose.logoOpacity
            ctx.translateBy(x: size.width / 2 + pose.shakeX * s, y: size.height / 2)
            ctx.scaleBy(x: s, y: s)
            ctx.translateBy(x: -(vb.x + vb.w / 2), y: -(vb.y + vb.h / 2))
            Self.rotate(&ctx, pose.headAngle, around: LaunchLogo.neckPivot)
            ctx.translateBy(x: pose.headDX, y: 0)

            let stroke = StrokeStyle(lineWidth: LaunchLogo.chainStroke)
            let chain = GraphicsContext.Shading.color(LaunchColors.chain)
            let ink = GraphicsContext.Shading.color(LaunchColors.ink)
            let eo = FillStyle(eoFill: true)
            let bx = LaunchLogo.breakX

            // Chain (behind the head, as in the logo).
            if !pose.broken {
                ctx.stroke(Self.mouthLink, with: chain, style: stroke)
                ctx.stroke(Self.outerLink, with: chain, style: stroke)
                ctx.stroke(Self.arc, with: chain, style: stroke)
            } else {
                ctx.drawLayer { l in   // half link left in the teeth, briefly squeezed
                    l.clip(to: Path(CGRect(x: 0, y: 0, width: bx, height: 1000)))
                    let cy = LaunchLogo.mouthLink.y + LaunchLogo.mouthLink.h / 2
                    l.translateBy(x: 0, y: cy)
                    l.scaleBy(x: 1, y: pose.linkSquash)
                    l.translateBy(x: 0, y: -cy)
                    l.stroke(Self.mouthLink, with: chain, style: stroke)
                }
                if pose.pieceOpacity > 0 {
                    ctx.drawLayer { l in   // bitten-off piece falls away
                        l.opacity = pose.pieceOpacity
                        l.translateBy(x: pose.pieceDX, y: pose.pieceDY)
                        Self.rotate(&l, pose.pieceAngle, around: LaunchLogo.pieceCenter)
                        l.clip(to: Path(CGRect(x: bx, y: 0, width: 1000, height: 1000)))
                        l.stroke(Self.mouthLink, with: chain, style: stroke)
                        l.stroke(Self.outerLink, with: chain, style: stroke)
                        l.stroke(Self.arc, with: chain, style: stroke)
                    }
                }
            }

            // Head: skull stays, jaw swings around the hinge.
            ctx.drawLayer { l in
                l.clip(to: Self.skullCut, options: .inverse)
                l.fill(Self.head, with: ink, style: eo)
            }
            ctx.drawLayer { l in
                Self.rotate(&l, pose.jawAngle, around: LaunchLogo.hinge)
                l.clip(to: Self.jaw)
                l.fill(Self.head, with: ink, style: eo)
            }

            // Crumbs from the bite.
            if pose.crumbT >= 0 {
                let k = pose.crumbT * 0.5
                for c in LaunchPose.crumbs {
                    let x = c.x + c.vx * k, y = c.y + c.vy * k + 700 * k * k
                    var l = ctx
                    l.opacity = 1 - pose.crumbT
                    l.translateBy(x: x, y: y)
                    l.rotate(by: .degrees(k * 720))
                    l.fill(Path(CGRect(x: -c.size / 2, y: -c.size / 2, width: c.size, height: c.size)),
                           with: c.chain ? chain : ink)
                }
            }
        }
    }

    private static func rotate(_ ctx: inout GraphicsContext, _ degrees: Double, around p: (x: Double, y: Double)) {
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: .degrees(degrees))
        ctx.translateBy(x: -p.x, y: -p.y)
    }
}
