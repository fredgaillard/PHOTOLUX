import SwiftUI

struct TapView: View {
    let apIdx: Int
    let ev1: Double
    @Binding var iso1: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pourStart: Date? = nil
    @State private var filled = false
    @State private var duration: Double = 1.4
    @State private var token = 0

    private let EMPTY = 160.0

    private var openFrac: Double { 1 - (Double(apIdx) / 8) * 0.92 }
    private var streamW: Double { 4 + openFrac * 13 }
    private var fullY: Double { 96 + log2(Double(iso1) / 100) * 8 }
    private var N: Double { Exp.fStops[apIdx] }
    private var tSec: Double { Exp.timeFor(N, ev: ev1, iso: Double(iso1)) }
    private var over: Int { Exp.overshoot(tSec) }
    private var shutter: String {
        switch over {
        case 1:  return "> 1/8000"
        case -1: return "> 8 s"
        default: return Exp.snapShutter(tSec)
        }
    }
    private var stops: Int { Int(log2(Double(iso1) / 100).rounded()) }

    var body: some View {
        Card(title: "L'analogie du robinet") {
            Tip(emoji: "🪣") {
                Text("**Même exposition = même quantité d'eau à atteindre.** Le robinet (ouverture) règle le débit, le temps (vitesse) sa durée. L'ISO règle la sensibilité du réceptacle : plus il est élevé, moins il faut d'eau (de lumière).")
            }

            VStack(spacing: 0) {
                TimelineView(.animation(paused: reduceMotion)) { tl in
                    Canvas { ctx, size in draw(&ctx, size: size, now: tl.date) }
                        .frame(maxWidth: 200)
                        .frame(maxWidth: .infinity)
                        .aspectRatio(300.0/164.0, contentMode: .fit)
                }

                HStack {
                    Spacer()
                    Button(action: pour) {
                        Text(filled ? "💧 Reverser" : "💧 Verser (déclencher)")
                            .font(.disp(13, .semibold)).tracking(0.3)
                            .padding(.horizontal, 18).padding(.vertical, 8)
                            .foregroundStyle(Color(0x1A1206))
                            .background(Capsule()
                                .fill(LinearGradient(colors: [T.amberSoft, T.amber], startPoint: .top, endPoint: .bottom)))
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.top, -6)
            }

            StatRow(key: "Robinet (ouverture)", value: "f/\(fStr(N))", color: T.amber)
            StatRow(key: "Temps d'ouverture (vitesse)", value: shutter,
                    color: over != 0 ? T.hot : T.ink)

            Text(noteText).font(.system(size: 13)).foregroundStyle(T.steel)
        }
        .onChange(of: apIdx) { _, _ in resetPour() }
        .onChange(of: ev1) { _, _ in resetPour() }
        .onChange(of: iso1) { _, _ in resetPour() }
    }

    private var noteText: String {
        if filled {
            return stops == 0
                ? L("✓ Réceptacle rempli au bon niveau. ISO 100 : le trait est haut, il fallait beaucoup d'eau.")
                : L("✓ Réceptacle rempli au bon niveau. ISO %lld : trait plus bas, moins d'eau, atteint plus vite.", iso1)
        }
        if stops == 0 {
            return L("ISO 100 : capteur peu sensible → il faut beaucoup de lumière (trait haut). Appuie sur « Verser ».")
        }
        let sens = stops >= 4 ? L("très sensible") : L("plus sensible")
        return L("ISO %lld : capteur %@ → %lld diaph. de lumière en moins qu'à ISO 100 → moins d'eau (trait plus bas). Appuie sur « Verser ».", iso1, sens, stops)
    }

    private func resetPour() { pourStart = nil; filled = false; token += 1 }

    private func pour() {
        token += 1
        if reduceMotion { pourStart = nil; filled = true; return }
        filled = false
        let t = Exp.timeFor(N, ev: ev1, iso: Double(iso1))
        let dstops = log2(t / (1.0/125))
        duration = max(0.5, min(3.4, 1.4 + dstops * 0.28))
        pourStart = Date()
        let my = token
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            if my == token { pourStart = nil; filled = true }
        }
    }

    // MARK: - Dessin

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, now: Date) {
        let scale = size.width / 300
        ctx.scaleBy(x: scale, y: scale)

        let sw = streamW
        let restAng = openFrac * 60 - 32          // manette : plus ouvert = plus relevée
        let openTarget = 34.0
        let p: Double = pourStart.map { min(1, now.timeIntervalSince($0) / max(0.001, duration)) } ?? 0
        let leverAng = pourStart != nil ? restAng + (openTarget - restAng) * min(1, p / 0.15) : restAng

        let waterTop: Double = {
            if let ps = pourStart {
                let pp = min(1, now.timeIntervalSince(ps) / duration)
                let e = 1 - pow(1 - pp, 2)
                return EMPTY - e * (EMPTY - fullY)
            }
            return filled ? fullY : EMPTY
        }()

        let waterGrad = GraphicsContext.Shading.linearGradient(
            Gradient(colors: [Color(0xFFD98A), Color(0xE39A2C)]),
            startPoint: CGPoint(x: 138, y: fullY), endPoint: CGPoint(x: 138, y: EMPTY))

        // Fixation murale + arrivée d'eau
        rrect(&ctx, 18, 32, 8, 26, 3, color: Color(0x4A4E57))
        rrect(&ctx, 22, 40, 72, 11, 5, color: Color(0x8A9099))
        rrect(&ctx, 26, 42, 60, 2.5, 1.2, color: .white.opacity(0.18))

        // Corps du robinet
        rrect(&ctx, 86, 26, 26, 40, 7, color: Color(0x8A9099))
        rrect(&ctx, 90, 30, 5, 30, 2, color: .white.opacity(0.2))

        // Bec col-de-cygne
        var spout = Path()
        spout.move(to: CGPoint(x: 110, y: 44))
        spout.addQuadCurve(to: CGPoint(x: 138, y: 46), control: CGPoint(x: 130, y: 32))
        spout.addLine(to: CGPoint(x: 138, y: 70))
        ctx.stroke(spout, with: .color(Color(0x8A9099)), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        ctx.stroke(spout, with: .color(Color(0xF1F3F6, 0.5)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        ctx.fill(Path(ellipseIn: CGRect(x: 131, y: 66, width: 14, height: 7)), with: .color(Color(0x0A0B0D)))

        // Manette de profil (vieux robinet) qui pivote
        ctx.fill(Path(roundedRect: CGRect(x: 94, y: 18, width: 10, height: 12), cornerRadius: 3), with: .color(Color(0x6B7078)))  // tige
        var hc = ctx
        hc.translateBy(x: 99, y: 20); hc.rotate(by: .degrees(leverAng)); hc.translateBy(x: -99, y: -20)
        rrect(&hc, 55, 16, 46, 8, 4, color: Color(0x9096A0))                                    // bras
        let knob = Path(ellipseIn: CGRect(x: 47, y: 12, width: 16, height: 16))
        hc.fill(knob, with: .radialGradient(Gradient(colors: [Color(0xF1F3F6), Color(0x6B7078)]),
                center: CGPoint(x: 52, y: 16), startRadius: 0, endRadius: 11))
        hc.stroke(knob, with: .color(Color(0x4A4E57)), lineWidth: 1)

        // Gouttes (repos) ou filet (versement)
        if pourStart == nil {
            let dur = 1.7 - openFrac * 1.1
            let dr = 2 + openFrac * 2.4
            let base = now.timeIntervalSinceReferenceDate / dur
            for k in 0..<3 {
                let phase = (base + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                let y = 74 + phase * 22
                let op = phase < 0.14 ? phase / 0.14 : (phase > 0.78 ? max(0, (1 - phase) / 0.22) : 1)
                ctx.fill(Path(ellipseIn: CGRect(x: 138 - dr, y: y - dr, width: 2*dr, height: 2*dr)),
                         with: .color(Color(0xFFC96B, op)))
            }
        } else {
            var stream = Path()
            stream.move(to: CGPoint(x: 138, y: 72)); stream.addLine(to: CGPoint(x: 138, y: waterTop))
            ctx.stroke(stream, with: waterGrad, style: StrokeStyle(lineWidth: sw, lineCap: .round))
        }

        // Réceptacle
        let bucket = CGRect(x: 98, y: 88, width: 80, height: 76)
        ctx.fill(Path(roundedRect: bucket, cornerRadius: 8), with: .color(.white.opacity(0.04)))
        rrect(&ctx, 102, 92, 4, 66, 2, color: .white.opacity(0.08))

        // Eau (clip à l'intérieur)
        var wc = ctx
        wc.clip(to: Path(roundedRect: CGRect(x: 100, y: 90, width: 76, height: 72), cornerRadius: 5))
        wc.fill(Path(CGRect(x: 100, y: waterTop, width: 76, height: EMPTY - waterTop)), with: waterGrad)
        if waterTop < EMPTY - 0.5 {
            var surf = Path()
            surf.move(to: CGPoint(x: 100, y: waterTop)); surf.addLine(to: CGPoint(x: 176, y: waterTop))
            wc.stroke(surf, with: .color(Color(0xFFE8B0)), lineWidth: 2)
        }

        // Bord du réceptacle
        ctx.stroke(Path(roundedRect: bucket, cornerRadius: 8), with: .color(T.steel), lineWidth: 2)

        // Trait "expo correcte"
        var target = Path()
        target.move(to: CGPoint(x: 100, y: fullY)); target.addLine(to: CGPoint(x: 176, y: fullY))
        ctx.stroke(target, with: .color(T.ok), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
        text(&ctx, L("EXPO CORRECTE · ISO %lld", iso1), 9, T.ok, x: 138, y: fullY - 6)
    }

    // Helpers de dessin
    private func rrect(_ ctx: inout GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, color: Color) {
        guard w > 0, h > 0 else { return }
        ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(color))
    }
    private func text(_ ctx: inout GraphicsContext, _ s: String, _ size: CGFloat, _ color: Color, x: Double, y: Double, mono: Bool = false) {
        let font: Font = mono ? .mono(size) : .system(size: size, weight: .medium)
        ctx.draw(Text(s).font(font).foregroundColor(color), at: CGPoint(x: x, y: y), anchor: .center)
    }
}
