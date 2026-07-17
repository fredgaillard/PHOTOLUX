import SwiftUI

struct DepthSceneView: View {
    let apIdx: Int
    let focal: Double
    let distance: Double
    let near: Double
    let far: Double

    var body: some View {
        Canvas { ctx, size in draw(&ctx, size: size) }
            .frame(height: 196)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(colors: [Color(0x0F1013), Color(0x0A0B0D)], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(T.engrave, lineWidth: 1))
            )
    }

    private func blurPx(_ d: Double) -> Double {
        let f = focal, s = distance * 1000, dd = d * 1000, N = Exp.fStops[apIdx]
        let C = (f * f * abs(dd - s)) / (N * dd * (s - f))
        return min(8, max(0, C * 11))
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        let W = size.width, H = size.height
        let baseY = H - 42
        let dmin = distance * 0.42, dmax = distance * 2.8
        func xm(_ d: Double) -> Double {
            if d >= 1e6 { return W * 0.96 }
            let t = (log2(d) - log2(dmin)) / (log2(dmax) - log2(dmin))
            return (0.20 + min(1, max(0, t)) * 0.72) * W
        }
        let dBar = distance * 0.6, dSub = distance, dTree = distance * 2.2
        let xCam = W * 0.09

        // Sol
        ctx.fill(Path(CGRect(x: 0, y: baseY, width: W, height: H - baseY)), with: .color(Color(0x111318)))
        var ground = Path(); ground.move(to: CGPoint(x: 12, y: baseY)); ground.addLine(to: CGPoint(x: W - 12, y: baseY))
        ctx.stroke(ground, with: .color(T.engrave), lineWidth: 1.5)

        // Zone de netteté
        let zx0 = xm(near), zx1 = xm(far >= 1e6 ? 1e6 : far)
        let band = Path(roundedRect: CGRect(x: zx0, y: 30, width: max(4, zx1 - zx0), height: baseY - 30), cornerRadius: 3)
        ctx.fill(band, with: .color(T.ok.opacity(0.12)))
        ctx.stroke(band, with: .color(T.ok), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        ctx.draw(Text("ZONE DE NETTETÉ (titre)").font(.system(size: 10, weight: .semibold)).foregroundColor(T.ok),
                 at: CGPoint(x: min(W - 55, max(55, (zx0 + zx1) / 2)), y: 22), anchor: .center)

        // Plan de mise au point
        var plane = Path(); plane.move(to: CGPoint(x: xm(dSub), y: 34)); plane.addLine(to: CGPoint(x: xm(dSub), y: baseY))
        ctx.stroke(plane, with: .color(T.amber.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

        // Appareil (net)
        drawCamera(&ctx, x: xCam, base: baseY)
        label(&ctx, L("APPAREIL"), x: xCam, y: baseY + 16)

        // Barrière
        blurred(&ctx, blur: blurPx(dBar)) { c in drawFence(&c, x: xm(dBar), base: baseY) }
        label(&ctx, L("BARRIÈRE"), x: xm(dBar), y: baseY + 16)
        tag(&ctx, blurPx(dBar), x: xm(dBar), y: baseY + 27)

        // Arbre
        blurred(&ctx, blur: blurPx(dTree)) { c in drawTree(&c, x: xm(dTree), base: baseY) }
        label(&ctx, L("ARBRE"), x: xm(dTree), y: baseY + 16)
        tag(&ctx, blurPx(dTree), x: xm(dTree), y: baseY + 27)

        // Sujet (au point)
        blurred(&ctx, blur: blurPx(dSub)) { c in drawSubject(&c, x: xm(dSub), base: baseY) }
        ctx.draw(Text("SUJET").font(.system(size: 9.5, weight: .semibold)).foregroundColor(T.amberSoft),
                 at: CGPoint(x: xm(dSub), y: baseY + 16), anchor: .center)
        tag(&ctx, blurPx(dSub), x: xm(dSub), y: baseY + 27)
    }

    private func blurred(_ ctx: inout GraphicsContext, blur: Double, _ body: (inout GraphicsContext) -> Void) {
        ctx.drawLayer { layer in
            if blur > 0.05 { layer.addFilter(.blur(radius: blur)) }
            body(&layer)
        }
    }

    private func drawCamera(_ ctx: inout GraphicsContext, x: Double, base: Double) {
        var legs = Path()
        legs.move(to: CGPoint(x: x - 2, y: base - 18)); legs.addLine(to: CGPoint(x: x - 12, y: base))
        legs.move(to: CGPoint(x: x + 6, y: base - 18)); legs.addLine(to: CGPoint(x: x + 14, y: base))
        ctx.stroke(legs, with: .color(Color(0x6A6F79)), lineWidth: 2)
        ctx.fill(Path(roundedRect: CGRect(x: x - 16, y: base - 38, width: 32, height: 20), cornerRadius: 3), with: .color(Color(0x2A2D33)))
        ctx.stroke(Path(roundedRect: CGRect(x: x - 16, y: base - 38, width: 32, height: 20), cornerRadius: 3), with: .color(T.steel), lineWidth: 1.2)
        ctx.fill(Path(ellipseIn: CGRect(x: x - 4, y: base - 35, width: 14, height: 14)), with: .color(Color(0x14161A)))
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: base - 31, width: 6, height: 6)), with: .color(T.glass))
    }

    private func drawFence(_ ctx: inout GraphicsContext, x: Double, base: Double) {
        let wood = Color(0xB07A4A), post = Color(0x9A6A3E)
        ctx.fill(Path(roundedRect: CGRect(x: x - 22, y: base - 28, width: 44, height: 4.5), cornerRadius: 1), with: .color(wood))
        ctx.fill(Path(roundedRect: CGRect(x: x - 22, y: base - 15, width: 44, height: 4.5), cornerRadius: 1), with: .color(wood))
        for px in [-22.0, -3.0, 16.0] {
            ctx.fill(Path(CGRect(x: x + px, y: base - 34, width: 5, height: 34)), with: .color(post))
        }
    }

    private func drawSubject(_ ctx: inout GraphicsContext, x: Double, base: Double) {
        let grad = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [T.amberSoft, Color(0xE39A2C)]),
            startPoint: CGPoint(x: x, y: base - 60), endPoint: CGPoint(x: x, y: base))

        // Jambes
        var legs = Path()
        legs.move(to: CGPoint(x: x - 3.2, y: base - 27)); legs.addLine(to: CGPoint(x: x - 3.2, y: base))
        legs.move(to: CGPoint(x: x + 3.2, y: base - 27)); legs.addLine(to: CGPoint(x: x + 3.2, y: base))
        ctx.stroke(legs, with: grad, style: StrokeStyle(lineWidth: 5, lineCap: .round))

        // Bras
        var arms = Path()
        arms.move(to: CGPoint(x: x - 7, y: base - 44)); arms.addLine(to: CGPoint(x: x - 9.5, y: base - 28))
        arms.move(to: CGPoint(x: x + 7, y: base - 44)); arms.addLine(to: CGPoint(x: x + 9.5, y: base - 28))
        ctx.stroke(arms, with: grad, style: StrokeStyle(lineWidth: 4, lineCap: .round))

        // Torse (épaules → hanches)
        var torso = Path()
        torso.move(to: CGPoint(x: x - 8, y: base - 46))
        torso.addLine(to: CGPoint(x: x + 8, y: base - 46))
        torso.addLine(to: CGPoint(x: x + 6, y: base - 26))
        torso.addLine(to: CGPoint(x: x - 6, y: base - 26))
        torso.closeSubpath()
        ctx.fill(torso, with: grad)

        // Tête
        ctx.fill(Path(ellipseIn: CGRect(x: x - 5.5, y: base - 58, width: 11, height: 11)), with: grad)
    }

    private func drawTree(_ ctx: inout GraphicsContext, x: Double, base: Double) {
        let foli = GraphicsContext.Shading.radialGradient(
            Gradient(colors: [Color(0x5AA06A), Color(0x2F5D3C)]),
            center: CGPoint(x: x - 5, y: base - 52), startRadius: 0, endRadius: 24)
        ctx.fill(Path(roundedRect: CGRect(x: x - 4, y: base - 32, width: 8, height: 32), cornerRadius: 2), with: .color(Color(0x6B4A2B)))
        ctx.fill(Path(ellipseIn: CGRect(x: x - 20, y: base - 66, width: 40, height: 40)), with: foli)
        ctx.fill(Path(ellipseIn: CGRect(x: x - 24, y: base - 50, width: 24, height: 24)), with: foli)
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: base - 50, width: 24, height: 24)), with: foli)
    }

    private func label(_ ctx: inout GraphicsContext, _ s: String, x: Double, y: Double) {
        ctx.draw(Text(s).font(.system(size: 9.5, weight: .semibold)).foregroundColor(T.steel), at: CGPoint(x: x, y: y), anchor: .center)
    }
    private func tag(_ ctx: inout GraphicsContext, _ blur: Double, x: Double, y: Double) {
        let net = blur < 1
        ctx.draw(Text(net ? "net" : "flou").font(.mono(8.5)).foregroundColor(net ? T.ok : T.hot), at: CGPoint(x: x, y: y), anchor: .center)
    }
}
