import UIKit

/// The Prowl trail: a smooth, tapering curve following the finger, with a small cat
/// face following the fingertip. Drawn in code in the coat's accent colour.
final class ProwlTrail {
    private var points: [CGPoint] = []
    private var cat = CGPoint.zero
    private var look: CGFloat = 0
    private var tilt: CGFloat = 0
    private var phase: CGFloat = 0
    private var fadeStart: CFTimeInterval = 0
    var showCat = true

    private let catSize: CGFloat = 28
    private let catLift: CGFloat = 30
    private let fadeDuration: CFTimeInterval = 0.26

    var isActive: Bool { !points.isEmpty }

    func start(_ p: CGPoint) {
        points = [p]
        fadeStart = 0
        cat = CGPoint(x: p.x, y: p.y - catLift)
        phase = 0; look = 0; tilt = 0
    }

    func add(_ p: CGPoint) {
        points.append(p)
        chase(0.35)
    }

    func release() { if !points.isEmpty { fadeStart = CACurrentMediaTime() } }
    func clear() { points.removeAll(); fadeStart = 0 }

    /// Moves the cat's face part of the way towards the fingertip; its eyes look where it's going.
    private func chase(_ amount: CGFloat) {
        guard let target = points.last else { return }
        let dx = (target.x - cat.x) * amount
        let dy = (target.y - catLift - cat.y) * amount
        cat.x += dx
        cat.y += dy
        phase += hypot(dx, dy) / (catSize * 0.5)
        look += (max(-1, min(1, dx / 4)) - look) * 0.3
        tilt += (max(-1, min(1, dx / 3)) * 10 - tilt) * 0.25
    }

    /// Draws the trail and cat. Returns true while another frame is needed.
    func draw(in ctx: CGContext, color: UIColor, eye: UIColor) -> Bool {
        guard points.count >= 2 else { return false }
        var fade: CGFloat = 1
        if fadeStart > 0 {
            fade = 1 - CGFloat((CACurrentMediaTime() - fadeStart) / fadeDuration)
            if fade <= 0 { clear(); return false }
        } else {
            chase(0.25)
        }
        drawCurve(ctx, color, fade)
        if showCat { drawCat(ctx, color, eye, fade) }
        return true
    }

    private func drawCurve(_ ctx: CGContext, _ color: UIColor, _ fade: CGFloat) {
        let n = points.count
        let from = max(0, n - 90)
        let chunks = 10
        let per = max(2, (n - from) / chunks)
        var start = from, i = 0
        ctx.setLineJoin(.round)
        while start < n - 1 {
            let end = min(n - 1, start + per)
            let t = min(1, CGFloat(i + 1) / CGFloat(chunks))
            let path = CGMutablePath()
            path.move(to: points[start])
            if end > start + 1 {
                for k in (start + 1)..<end {
                    let mid = CGPoint(x: (points[k].x + points[k + 1].x) / 2, y: (points[k].y + points[k + 1].y) / 2)
                    path.addQuadCurve(to: mid, control: points[k])
                }
            }
            path.addLine(to: points[end])
            ctx.addPath(path)
            ctx.setLineWidth(1.5 + 4.5 * t)
            ctx.setLineCap(end == n - 1 ? .round : .butt)
            ctx.setStrokeColor(color.withAlphaComponent((0.16 + 0.66 * t) * fade).cgColor)
            ctx.strokePath()
            start = end
            i += 1
        }
    }

    /// A small cat face: round head, pointed ears, eyes that look where it's heading, a nose and whiskers.
    private func drawCat(_ ctx: CGContext, _ color: UIColor, _ eye: UIColor, _ fade: CGFloat) {
        let s = catSize
        ctx.saveGState()
        ctx.translateBy(x: cat.x, y: cat.y + sin(phase) * 0.03 * s)
        ctx.rotate(by: tilt * .pi / 180)

        // Ears, then the head over their base.
        ctx.setFillColor(color.withAlphaComponent(fade).cgColor)
        for side: CGFloat in [-1, 1] {
            ctx.move(to: CGPoint(x: side * 0.48 * s, y: -0.06 * s))
            ctx.addLine(to: CGPoint(x: side * 0.42 * s, y: -0.56 * s))
            ctx.addQuadCurve(to: CGPoint(x: side * 0.33 * s, y: -0.58 * s), control: CGPoint(x: side * 0.40 * s, y: -0.64 * s))
            ctx.addLine(to: CGPoint(x: side * 0.04 * s, y: -0.30 * s))
            ctx.closePath()
            ctx.fillPath()
        }
        ctx.fillEllipse(in: CGRect(x: -0.5 * s, y: -0.38 * s, width: s, height: 0.78 * s))

        // Whiskers.
        ctx.setStrokeColor(color.withAlphaComponent(fade * 0.8).cgColor)
        ctx.setLineWidth(0.035 * s)
        ctx.setLineCap(.round)
        for side: CGFloat in [-1, 1] {
            ctx.move(to: CGPoint(x: side * 0.40 * s, y: 0.10 * s)); ctx.addLine(to: CGPoint(x: side * 0.74 * s, y: 0.03 * s))
            ctx.move(to: CGPoint(x: side * 0.40 * s, y: 0.18 * s)); ctx.addLine(to: CGPoint(x: side * 0.74 * s, y: 0.22 * s))
        }
        ctx.strokePath()

        // Eyes and nose, in the background colour, glancing the way the cat moves.
        let lx = look * 0.05 * s
        ctx.setFillColor(eye.withAlphaComponent(fade).cgColor)
        ctx.fillEllipse(in: CGRect(x: -0.25 * s + lx, y: -0.10 * s, width: 0.13 * s, height: 0.17 * s))
        ctx.fillEllipse(in: CGRect(x: 0.12 * s + lx, y: -0.10 * s, width: 0.13 * s, height: 0.17 * s))
        ctx.move(to: CGPoint(x: -0.06 * s + lx * 0.6, y: 0.13 * s))
        ctx.addLine(to: CGPoint(x: 0.06 * s + lx * 0.6, y: 0.13 * s))
        ctx.addLine(to: CGPoint(x: lx * 0.6, y: 0.20 * s))
        ctx.closePath()
        ctx.fillPath()
        ctx.restoreGState()
    }
}
