import Foundation

/// Eat the Chain mark (from ~/sites/Eat/public/marke/marke-primary.svg), split for the launch animation.
/// Coordinates are the SVG's own (viewBox 125 68 723 624). Foundation-only so the same numbers
/// can be rendered to preview frames on Linux.
enum LaunchLogo {
    static let viewBox = (x: 125.0, y: 68.0, w: 723.0, h: 624.0)
    static let ink = (r: 0xE8, g: 0xE4, b: 0xE0)      // head
    static let chainColor = (r: 0xF0, g: 0x4E, b: 0x13) // chain
    static let ground = (r: 0x0A, g: 0x0A, b: 0x0A)     // icon background
    static let chainStroke = 27.0

    /// Head outline (M/L/Q/Z only). The eye is a separate hole: circle at (500,253) r 25.
    static let headD = "M 341 78 L 386 80 Q 421 81 453 94 L 453 94 Q 485 107 511 130 L 512 131 Q 536 154 551 185 L 561 207 Q 565 215 567 224 L 568 225 Q 570 233 574 239 L 574 239 Q 579 246 584 252 L 629 303 Q 631 306 633 309 L 633 309 Q 634 312 633 315 L 632 318 Q 630 323 626 327 L 625 328 Q 620 332 614 333 L 605 334 Q 598 335 592 340 L 589 342 Q 586 345 586 348 L 586 367 Q 585 372 582 376 L 580 378 Q 579 380 576 380 L 533 381 Q 527 381 523 386 L 519 391 Q 511 400 498 402 L 488 403 Q 484 403 483 406 L 482 409 Q 480 415 479 421 L 479 428 Q 478 436 472 442 L 471 443 Q 466 448 462 454 L 460 457 Q 459 460 460 463 L 466 473 Q 469 479 475 484 L 478 486 Q 481 488 481 492 L 482 500 Q 482 508 486 514 L 489 519 Q 490 521 492 522 L 492 522 Q 494 524 496 524 L 504 525 Q 513 525 520 532 L 522 535 Q 531 545 544 545 L 563 546 Q 564 546 565 547 L 565 549 Q 566 552 565 555 L 564 561 Q 562 567 560 572 L 560 572 Q 557 578 552 582 L 537 592 Q 528 600 516 602 L 516 602 Q 504 605 492 605 L 459 606 Q 451 606 444 610 L 444 610 Q 437 614 436 622 L 432 650 Q 431 660 423 668 L 423 668 Q 416 675 406 675 L 277 676 Q 229 676 229 628 L 228 603 Q 228 539 196 484 L 184 463 Q 164 429 151 392 L 151 392 Q 137 355 136 316 L 136 313 Q 136 270 150 229 L 151 227 Q 167 184 200 152 L 219 134 Q 239 114 265 102 L 268 100 Q 290 89 314 84 L 338 79 L 339 78 Z"
    static let eye = (cx: 500.0, cy: 253.0, r: 25.0)

    /// Region of the head that is the lower jaw (cut from a hinge under the ear to the mouth corner,
    /// down to the chin/neck joint). Rotating it clockwise around `hinge` opens the mouth; the
    /// back edge slides under the neck, so no gap shows there.
    static let jawPolygon: [(Double, Double)] = [(376, 466), (462, 451), (720, 451), (720, 660), (440, 614)]
    /// What the skull leaves out: slightly smaller than the jaw so the two overlap and no
    /// anti-aliasing hairline shows along the cut.
    static let skullCutPolygon: [(Double, Double)] = [(384, 472), (462, 457), (720, 457), (720, 660), (454, 612)]
    static let hinge = (x: 380.0, y: 470.0)
    /// Head tilts around the neck.
    static let neckPivot = (x: 320.0, y: 660.0)

    /// Chain: link in the mouth, link outside, and the overlap arc that interlocks them.
    static let mouthLink = (x: 522.0, y: 400.0, w: 178.0, h: 118.0, r: 54.0)
    static let outerLink = (x: 660.0, y: 400.0, w: 178.0, h: 118.0, r: 54.0)
    /// Overlap arc: from (660,464) to (714,518), centre (714,464), r 54 (quarter circle).
    static let arc = (cx: 714.0, cy: 464.0, r: 54.0)
    /// The bite breaks the chain here (just in front of the lips). x < breakX stays in the mouth.
    static let breakX = 598.0
    /// Centre the falling piece rotates around.
    static let pieceCenter = (x: 718.0, y: 459.0)

    /// Tokenised path commands (absolute M/L/Q/Z) for renderers.
    enum Cmd { case move(Double, Double), line(Double, Double), quad(Double, Double, Double, Double), close }
    static let headCommands: [Cmd] = {
        let tokens = headD.split(separator: " ").map(String.init)
        var out: [Cmd] = []
        var i = 0
        func n(_ k: Int) -> Double { Double(tokens[i + k]) ?? 0 }
        while i < tokens.count {
            switch tokens[i] {
            case "M": out.append(.move(n(1), n(2))); i += 3
            case "L": out.append(.line(n(1), n(2))); i += 3
            case "Q": out.append(.quad(n(1), n(2), n(3), n(4))); i += 5
            case "Z": out.append(.close); i += 1
            default: i += 1
            }
        }
        return out
    }()
}

/// Everything that moves, as a pure function of time. Units: seconds, degrees, logo pixels.
struct LaunchPose {
    var logoOpacity = 1.0
    var logoScale = 1.0
    var headAngle = 0.0      // around neckPivot, + = forward (clockwise)
    var headDX = 0.0
    var jawAngle = 0.0       // around hinge, + = open
    var shakeX = 0.0
    var linkSquash = 1.0     // vertical squeeze of the link in the mouth at the crunch
    var broken = false
    var pieceDX = 0.0, pieceDY = 0.0, pieceAngle = 0.0, pieceOpacity = 1.0
    var crumbT = -1.0        // 0...1 while crumbs fly, <0 = none
    var overlayOpacity = 1.0 // whole intro layer (fades into the app)

    static let duration = 1.9
    static let crunchTime = 0.64

    /// Crumbs: start point, velocity (px/s), size, chain-coloured?
    static let crumbs: [(x: Double, y: Double, vx: Double, vy: Double, size: Double, chain: Bool)] = [
        (600, 404, 210, -330, 20, true),
        (604, 512, 260, -150, 17, true),
        (596, 460, 120, -420, 14, false),
        (606, 430, 330, -260, 13, true),
        (598, 498, 160, -90, 15, false),
    ]

    static let still = LaunchPose()

    static func at(_ t: Double) -> LaunchPose {
        var p = LaunchPose()
        // 1. appear (0 – 0.2)
        let a = clamp01(t / 0.2)
        p.logoOpacity = easeOut(a)
        p.logoScale = 0.94 + 0.06 * easeOut(a)

        // 2. open wide, lean back (0.12 – 0.55)
        let o = easeInOut(clamp01((t - 0.12) / 0.43))
        p.jawAngle = 19 * o
        p.headAngle = -3.5 * o
        p.headDX = -6 * o

        // 3. snap shut, lunge (0.55 – 0.64), tiny overshoot, settle (0.64 – 0.82)
        if t >= 0.55 {
            let b = easeIn(clamp01((t - 0.55) / 0.09))
            p.jawAngle = 19 + (-1.8 - 19) * b
            p.headAngle = -3.5 + (2.5 + 3.5) * b
            p.headDX = -6 + (9 + 6) * b
        }
        if t >= crunchTime {
            let s = easeOut(clamp01((t - crunchTime) / 0.18))
            p.jawAngle = -1.8 * (1 - s)
            p.headAngle = 2.5 * (1 - s)
            p.headDX = 9 * (1 - s)
            let k = t - crunchTime
            p.shakeX = k < 0.22 ? 7 * exp(-k * 18) * sin(k * 95) : 0
            p.linkSquash = 1 - 0.07 * exp(-k * 14)
            // 4. the bitten-off piece drops away (crunch – +0.75)
            p.broken = true
            let u = clamp01(k / 0.75)
            p.pieceDX = 55 * u
            p.pieceDY = -30 * u + 620 * u * u
            p.pieceAngle = 34 * easeOut(u)
            p.pieceOpacity = 1 - easeIn(clamp01((k - 0.25) / 0.5))
            p.crumbT = k < 0.5 ? k / 0.5 : -1
        }

        // 5. push in and fade into the app (1.42 – 1.9)
        let e = easeInOut(clamp01((t - 1.42) / 0.48))
        p.logoScale *= 1 + 0.14 * e
        p.overlayOpacity = 1 - e
        return p
    }

    static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
    static func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    static func easeIn(_ x: Double) -> Double { x * x * x }
    static func easeInOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
}
