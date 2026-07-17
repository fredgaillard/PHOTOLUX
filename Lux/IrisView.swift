import SwiftUI

/// Diaphragme à 9 lames. `openFrac` 0 (fermé) → 1 (ouvert).
struct IrisView: View {
    var openFrac: Double
    var glow: Bool = false
    var size: CGFloat = 170

    var body: some View {
        Canvas { ctx, sz in
            let scale = min(sz.width, sz.height) / 200
            ctx.scaleBy(x: scale, y: scale)
            draw(&ctx)
        }
        .frame(width: size, height: size)
    }

    private func draw(_ ctx: inout GraphicsContext) {
        let cx = 100.0, cy = 100.0, R = 84.0, n = 9
        let of = max(0, min(1, openFrac))
        let a = 7 + of * (R - 12)
        let rot = -Double.pi / 2 + Double.pi / Double(n)
        let bulge = 1.09

        func p(_ ang: Double, _ r: Double) -> CGPoint {
            CGPoint(x: cx + r * cos(ang), y: cy + r * sin(ang))
        }

        // Boîtier (bague)
        let ring = Path(ellipseIn: CGRect(x: cx-(R+13), y: cy-(R+13), width: 2*(R+13), height: 2*(R+13)))
        ctx.fill(ring, with: .radialGradient(
            Gradient(colors: [Color(0x41454E), Color(0x20232A), Color(0x0C0D10)]),
            center: CGPoint(x: cx, y: cy - 20), startRadius: 0, endRadius: R + 13))
        ctx.stroke(ring, with: .color(Color(0x0B0C0F)), lineWidth: 2)

        // Moletage
        for i in 0..<54 {
            let ang = Double(i) * 2 * .pi / 54
            var line = Path()
            line.move(to: p(ang, R + 7)); line.addLine(to: p(ang, R + 11))
            ctx.stroke(line, with: .color(Color(0x0B0C0F)), lineWidth: 1.1)
        }

        // Gorge + fond lumineux
        ctx.fill(Path(ellipseIn: CGRect(x: cx-(R+3), y: cy-(R+3), width: 2*(R+3), height: 2*(R+3))),
                 with: .color(Color(0x101216)))
        let holeColor = glow ? Color(0xFFD68C, 0.14 + of * 0.62) : Color(0x0C0D10)
        ctx.fill(Path(ellipseIn: CGRect(x: cx-R, y: cy-R, width: 2*R, height: 2*R)),
                 with: .radialGradient(
                    Gradient(colors: [holeColor, Color(0x0A0B0D), Color(0x050507)]),
                    center: CGPoint(x: cx, y: cy - 12), startRadius: 0, endRadius: R))

        // Lames
        let bladeA = Color(0x343841), bladeB = Color(0x2B2F36)
        for i in 0..<n {
            let a0 = rot + Double(i) * 2 * .pi / Double(n)
            let a1 = rot + Double(i + 1) * 2 * .pi / Double(n)
            let mid = (a0 + a1) / 2
            var path = Path()
            path.move(to: p(a0, a))
            path.addQuadCurve(to: p(a1, a), control: p(mid, a * bulge + 1.5))
            path.addLine(to: p(a1, R))
            for k in 1...7 {
                let ang = a1 + (a0 - a1) * Double(k) / 7
                path.addLine(to: p(ang, R))
            }
            path.closeSubpath()
            ctx.fill(path, with: .color(i % 2 == 0 ? bladeA : bladeB))
            ctx.stroke(path, with: .color(Color(0x101216)), lineWidth: 0.7)
        }

        // Contour de l'ouverture (ombre + lumière)
        var ap = Path()
        for i in 0..<n {
            let a0 = rot + Double(i) * 2 * .pi / Double(n)
            let a1 = rot + Double(i + 1) * 2 * .pi / Double(n)
            let mid = (a0 + a1) / 2
            if i == 0 { ap.move(to: p(a0, a)) }
            ap.addQuadCurve(to: p(a1, a), control: p(mid, a * bulge + 1.5))
        }
        ap.closeSubpath()
        ctx.stroke(ap, with: .color(.black.opacity(0.55)), lineWidth: 1.6)
        ctx.stroke(ap, with: .color(Color(0x7A808B, 0.6)), lineWidth: 0.7)

        // Reflet spéculaire
        var hi = Path()
        hi.addArc(center: CGPoint(x: cx, y: cy), radius: R + 9,
                  startAngle: .degrees(-150), endAngle: .degrees(-95), clockwise: false)
        ctx.stroke(hi, with: .color(.white.opacity(0.16)),
                   style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
    }
}
