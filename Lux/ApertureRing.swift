import SwiftUI

/// Bague d'ouverture tournante, comme sur un objectif.
/// Les valeurs défilent en perspective cylindrique ; on fait glisser
/// horizontalement pour tourner, et ça s'accroche sur chaque cran.
struct ApertureRing: View {
    @Binding var value: Double
    let stops: [Double]

    @State private var rot: Double = 0             // rotation courante (rad)
    @GestureState private var dragRot: Double = 0  // delta pendant le glissement

    private let step = 0.42                         // écart angulaire entre crans (rad)
    private let pxPerRad: Double = 150              // sensibilité du glissement

    var body: some View {
        let liveRot = rot + dragRot
        Canvas { ctx, size in
            let midX = size.width / 2
            let midY = size.height / 2
            let radiusX = size.width * 0.60

            // --- fond métallique de la bague ---
            let band = CGRect(x: 0, y: 4, width: size.width, height: size.height - 8)
            ctx.fill(Path(roundedRect: band, cornerRadius: 10),
                     with: .linearGradient(
                        Gradient(colors: [Color(0x141519), Color(0x2B2F37),
                                          Color(0x22252B), Color(0x141519)]),
                        startPoint: CGPoint(x: 0, y: band.minY),
                        endPoint: CGPoint(x: 0, y: band.maxY)))

            // --- crans (knurling) ---
            let fine = step / 5
            var path = Path()
            var j = -120
            while j <= 120 {
                let theta = Double(j) * fine - liveRot
                let c = cos(theta)
                if c > 0.05 {
                    let x = midX + sin(theta) * radiusX
                    let h = 5 + 6 * c
                    path.move(to: CGPoint(x: x, y: midY - h))
                    path.addLine(to: CGPoint(x: x, y: midY + h))
                }
                j += 1
            }
            ctx.stroke(path, with: .color(Color(0x3A3E47)), lineWidth: 1)

            // --- valeurs d'ouverture ---
            for i in stops.indices {
                let theta = Double(i) * step - liveRot
                let c = cos(theta)
                guard c > 0.10 else { continue }
                let x = midX + sin(theta) * radiusX
                let y = midY + (1 - c) * 5
                let selected = abs(theta) < step * 0.5
                let sz = 11 + 11 * c
                let op = pow(c, 1.15)
                let col = (selected ? T.amber : Color(0xB8BEC8)).opacity(op)
                let t = Text("ƒ/\(fStr(stops[i]))")
                    .font(.system(size: sz, weight: selected ? .bold : .semibold,
                                  design: .rounded))
                    .foregroundColor(col)
                ctx.draw(t, at: CGPoint(x: x, y: y), anchor: .center)
            }

            // --- dégradés d'ombre sur les bords (illusion de cylindre) ---
            let fadeW = size.width * 0.16
            ctx.fill(Path(CGRect(x: 0, y: 4, width: fadeW, height: size.height - 8)),
                     with: .linearGradient(
                        Gradient(colors: [Color(0x0E0F12), Color(0x0E0F12).opacity(0)]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: fadeW, y: 0)))
            ctx.fill(Path(CGRect(x: size.width - fadeW, y: 4, width: fadeW, height: size.height - 8)),
                     with: .linearGradient(
                        Gradient(colors: [Color(0x0E0F12).opacity(0), Color(0x0E0F12)]),
                        startPoint: CGPoint(x: size.width - fadeW, y: 0),
                        endPoint: CGPoint(x: size.width, y: 0)))

            // --- repère central fixe (index de l'objectif) ---
            var tri = Path()
            tri.move(to: CGPoint(x: midX - 6, y: 2))
            tri.addLine(to: CGPoint(x: midX + 6, y: 2))
            tri.addLine(to: CGPoint(x: midX, y: 11))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(T.amber))
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: midX, y: 12))
                p.addLine(to: CGPoint(x: midX, y: size.height - 6))
            }, with: .color(T.amber.opacity(0.35)), lineWidth: 1)
        }
        .frame(height: 62)
        .contentShape(Rectangle())
        .gesture(
            DragGesture()
                .updating($dragRot) { v, state, _ in
                    state = -Double(v.translation.width) / pxPerRad
                }
                .onEnded { v in
                    let raw = rot - Double(v.translation.width) / pxPerRad
                    var idx = Int((raw / step).rounded())
                    idx = min(max(idx, 0), stops.count - 1)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        rot = Double(idx) * step
                    }
                    value = stops[idx]
                }
        )
        .onAppear { syncFromValue() }
        .onChange(of: value) { _, _ in syncFromValue() }
    }

    private func syncFromValue() {
        if let i = stops.firstIndex(of: value) {
            let target = Double(i) * step
            if abs(target - rot) > 0.001 {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { rot = target }
            }
        }
    }
}
