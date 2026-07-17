import SwiftUI

struct LensView: View {
    let apIdx: Int
    let focal: Double
    let distance: Double
    let near: Double
    let far: Double

    private var N: Double { Exp.fStops[apIdx] }

    var body: some View {
        Canvas { ctx, size in draw(&ctx, size: size) }
            .frame(maxWidth: 340)
            .frame(maxWidth: .infinity)
            .aspectRatio(340.0/214.0, contentMode: .fit)
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        let scale = size.width / 340
        ctx.scaleBy(x: scale, y: scale)

        let CX = 170.0, PPS = 40.0
        func clamp(_ x: Double) -> Double { max(26, min(314, x)) }
        func pos(_ d: Double) -> Double { clamp(CX + log2(d / distance) * PPS) }

        // Corps
        ctx.fill(Path(roundedRect: CGRect(x: 8, y: 8, width: 324, height: 198), cornerRadius: 16),
                 with: .linearGradient(Gradient(colors: [Color(0x31353D), Color(0x23262C), Color(0x1B1D22), Color(0x101216)]),
                                       startPoint: CGPoint(x: 0, y: 8), endPoint: CGPoint(x: 0, y: 206)))
        ctx.stroke(Path(roundedRect: CGRect(x: 8, y: 8, width: 324, height: 198), cornerRadius: 16),
                   with: .color(T.engrave), lineWidth: 1.5)
        for y in [64.0, 138.0] {
            line(&ctx, 14, y, 326, y, Color(0x0D0F12), 2)
            line(&ctx, 14, y + 1.5, 326, y + 1.5, Color(0x3D424B), 0.7)
        }

        // Repère central
        line(&ctx, CX, 30, CX, 184, T.hot.opacity(0.55), 1, dash: [3, 3])
        var tri = Path(); tri.move(to: CGPoint(x: CX - 6, y: 30)); tri.addLine(to: CGPoint(x: CX + 6, y: 30)); tri.addLine(to: CGPoint(x: CX, y: 40)); tri.closeSubpath()
        ctx.fill(tri, with: .color(T.hot))

        // Bague 1 : diaphragme
        txt(&ctx, L("OUVERTURE (titre)"), 10, Color(0x6A6F79), x: 18, y: 22, anchor: .leading)
        for (i, f) in Exp.fStops.enumerated() {
            let x = 44 + Double(i) * (252 / 8)
            let on = (f == N)
            ctx.draw(Text(fStr(f)).font(.mono(on ? 15 : 11, on ? .bold : .regular)).foregroundColor(on ? T.amber : Color(0x7D828C)),
                     at: CGPoint(x: x, y: 48), anchor: .center)
            if on { ctx.fill(Path(ellipseIn: CGRect(x: x - 2.2, y: 56.8, width: 4.4, height: 4.4)), with: .color(T.amber)) }
        }

        // Bague 2 : profondeur de champ
        txt(&ctx, L("PROFONDEUR DE CHAMP (titre)"), 10, Color(0x6A6F79), x: 18, y: 86, anchor: .leading)
        let yb0 = 94.0, yb1 = 112.0
        for rf in [5.6, 11.0, 22.0] where rf != N {
            let r = Exp.dofCalc(N: rf, focal: focal, distance: distance)
            for (x, _) in [(pos(r.near), r.near), (pos(r.far.isInfinite ? 1e6 : r.far), r.far)] {
                line(&ctx, x, yb0 + 3, x, yb1 - 3, Color(0x4A4E57), 1)
                ctx.draw(Text(fStr(rf)).font(.mono(8)).foregroundColor(Color(0x5A5F68)), at: CGPoint(x: x, y: yb1 + 11), anchor: .center)
            }
        }
        let xN = pos(near), xF = pos(far.isInfinite ? 1e6 : far)
        let bandRect = CGRect(x: min(xN, xF), y: yb0, width: abs(xF - xN), height: yb1 - yb0)
        ctx.fill(Path(roundedRect: bandRect, cornerRadius: 2), with: .color(T.amber.opacity(0.20)))
        ctx.stroke(Path(roundedRect: bandRect, cornerRadius: 2), with: .color(T.amber), lineWidth: 1.2)
        for x in [xN, xF] {
            line(&ctx, x, yb0 - 4, x, yb1 + 4, T.amber, 2)
            ctx.draw(Text(fStr(N)).font(.mono(11, .bold)).foregroundColor(T.amber), at: CGPoint(x: x, y: yb1 + 13), anchor: .center)
        }

        // Bague 3 : distance
        let yd = 162.0
        for d in [0.5, 0.7, 1, 1.5, 2, 3, 5, 10, 20] {
            let x = CX + log2(Double(d) / distance) * PPS
            if x < 28 || x > 312 { continue }
            line(&ctx, x, yd, x, yd + 8, T.steel, 1)
            let lab = d >= 100 ? "∞" : (Double(d).truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(d))" : frNum(Double(d)))
            ctx.draw(Text(lab).font(.mono(9.5)).foregroundColor(Color(0x9096A0)), at: CGPoint(x: x, y: yd + 21), anchor: .center)
        }
        ctx.draw(Text("∞").font(.mono(12)).foregroundColor(Color(0x9096A0)), at: CGPoint(x: 316, y: yd + 21), anchor: .center)
        line(&ctx, CX, yd - 2, CX, yd + 10, T.amberSoft, 2.5)
        ctx.draw(Text("\(frNum(distance)) m").font(.mono(11, .bold)).foregroundColor(T.amberSoft), at: CGPoint(x: CX, y: yd - 6), anchor: .center)
        txt(&ctx, L("MISE AU POINT (titre)"), 10, Color(0x6A6F79), x: 18, y: yd + 21, anchor: .leading)
    }

    // Helpers
    private func line(_ ctx: inout GraphicsContext, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ c: Color, _ w: Double, dash: [CGFloat] = []) {
        var p = Path(); p.move(to: CGPoint(x: x1, y: y1)); p.addLine(to: CGPoint(x: x2, y: y2))
        ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w, dash: dash))
    }
    private func txt(_ ctx: inout GraphicsContext, _ s: String, _ size: CGFloat, _ c: Color, x: Double, y: Double, anchor: UnitPoint = .center) {
        ctx.draw(Text(s).font(.system(size: size, weight: .semibold)).foregroundColor(c), at: CGPoint(x: x, y: y), anchor: anchor)
    }
}
