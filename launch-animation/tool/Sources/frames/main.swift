import Foundation

// Usage: frames OUTDIR t1 t2 ...  → OUTDIR/frame-<ms>.svg (390x844 phone, mirrors LaunchLogoCanvas)
let args = CommandLine.arguments
let outDir = args[1]
let W = 390.0, H = 844.0

func hex(_ c: (r: Int, g: Int, b: Int)) -> String { String(format: "#%02X%02X%02X", c.r, c.g, c.b) }
func f(_ x: Double) -> String { String(format: "%.3f", x) }

let headD: String = LaunchLogo.headCommands.map { c -> String in
    switch c {
    case let .move(x, y): return "M \(x) \(y)"
    case let .line(x, y): return "L \(x) \(y)"
    case let .quad(a, b, x, y): return "Q \(a) \(b) \(x) \(y)"
    case .close: return "Z"
    }
}.joined(separator: " ") + { let e = LaunchLogo.eye
    return " M \(e.cx + e.r) \(e.cy) A \(e.r) \(e.r) 0 1 0 \(e.cx - e.r) \(e.cy) A \(e.r) \(e.r) 0 1 0 \(e.cx + e.r) \(e.cy) Z" }()
let jawPts = LaunchLogo.jawPolygon.map { "\($0.0),\($0.1)" }.joined(separator: " ")
let skullPts = LaunchLogo.skullCutPolygon.map { "\($0.0),\($0.1)" }.joined(separator: " ")
func linkRect(_ l: (x: Double, y: Double, w: Double, h: Double, r: Double)) -> String {
    "<rect x='\(l.x)' y='\(l.y)' width='\(l.w)' height='\(l.h)' rx='\(l.r)'/>"
}
let a = LaunchLogo.arc
let chainShapes = linkRect(LaunchLogo.mouthLink) + linkRect(LaunchLogo.outerLink)
    + "<path d='M \(a.cx - a.r) \(a.cy) A \(a.r) \(a.r) 0 0 0 \(a.cx) \(a.cy + a.r)'/>"
let ink = hex(LaunchLogo.ink), chainC = hex(LaunchLogo.chainColor)

func svg(_ t: Double) -> String {
    let p = LaunchPose.at(t)
    let vb = LaunchLogo.viewBox
    let s = min(W * 0.7 / vb.w, H * 0.45 / vb.h) * p.logoScale
    let bx = LaunchLogo.breakX
    let np = LaunchLogo.neckPivot, hg = LaunchLogo.hinge, pc = LaunchLogo.pieceCenter
    let cy = LaunchLogo.mouthLink.y + LaunchLogo.mouthLink.h / 2
    var chain = ""
    if !p.broken {
        chain = chainShapes
    } else {
        chain = "<g clip-path='url(#left)'><g transform='translate(0 \(f(cy))) scale(1 \(f(p.linkSquash))) translate(0 \(f(-cy)))'>\(linkRect(LaunchLogo.mouthLink))</g></g>"
        if p.pieceOpacity > 0 {
            chain += "<g opacity='\(f(p.pieceOpacity))' transform='translate(\(f(p.pieceDX)) \(f(p.pieceDY))) rotate(\(f(p.pieceAngle)) \(pc.x) \(pc.y))'><g clip-path='url(#right)'>\(chainShapes)</g></g>"
        }
    }
    var crumbs = ""
    if p.crumbT >= 0 {
        let k = p.crumbT * 0.5
        for c in LaunchPose.crumbs {
            let x = c.x + c.vx * k, y = c.y + c.vy * k + 700 * k * k
            crumbs += "<rect opacity='\(f(1 - p.crumbT))' fill='\(c.chain ? chainC : ink)' x='\(-c.size / 2)' y='\(-c.size / 2)' width='\(c.size)' height='\(c.size)' transform='translate(\(f(x)) \(f(y))) rotate(\(f(k * 720)))'/>"
        }
    }
    return """
    <svg xmlns='http://www.w3.org/2000/svg' width='\(Int(W))' height='\(Int(H))' viewBox='0 0 \(Int(W)) \(Int(H))'>
    <defs>
      <clipPath id='left'><rect x='-2000' y='-2000' width='\(2000 + bx)' height='5000'/></clipPath>
      <clipPath id='right'><rect x='\(bx)' y='-2000' width='5000' height='5000'/></clipPath>
      <clipPath id='jaw'><polygon points='\(jawPts)'/></clipPath>
      <mask id='skull' maskUnits='userSpaceOnUse' x='-2000' y='-2000' width='5000' height='5000'><rect x='-2000' y='-2000' width='5000' height='5000' fill='white'/><polygon points='\(skullPts)' fill='black'/></mask>
    </defs>
    <rect width='100%' height='100%' fill='#FFFFFF'/>
    <text x='\(W / 2)' y='\(H / 2 + 6)' font-family='-apple-system, Helvetica, sans-serif' font-size='17' text-anchor='middle' fill='#000'>Hello, world! (home screen stand-in)</text>
    <g opacity='\(f(p.overlayOpacity))'>
      <rect width='100%' height='100%' fill='\(hex(LaunchLogo.ground))'/>
      <g opacity='\(f(p.logoOpacity))' transform='translate(\(f(W / 2 + p.shakeX * s)) \(f(H / 2))) scale(\(f(s))) translate(\(-(vb.x + vb.w / 2)) \(-(vb.y + vb.h / 2))) rotate(\(f(p.headAngle)) \(np.x) \(np.y)) translate(\(f(p.headDX)) 0)'>
        <g fill='none' stroke='\(chainC)' stroke-width='\(LaunchLogo.chainStroke)'>\(chain)</g>
        <path mask='url(#skull)' fill='\(ink)' fill-rule='evenodd' d='\(headD)'/>
        <g transform='rotate(\(f(p.jawAngle)) \(hg.x) \(hg.y))'><path clip-path='url(#jaw)' fill='\(ink)' fill-rule='evenodd' d='\(headD)'/></g>
        \(crumbs)
      </g>
    </g>
    </svg>
    """
}

for arg in args.dropFirst(2) {
    let t = Double(arg)!
    let name = String(format: "%@/frame-%04d.svg", outDir, Int((t * 1000).rounded()))
    try! svg(t).write(toFile: name, atomically: true, encoding: .utf8)
}
