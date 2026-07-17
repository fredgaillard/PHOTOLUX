import SwiftUI

struct ApertureDepthView: View {
    @State private var apIdx: Int = 0
    @State private var focal: Double = 50
    @State private var distance: Double = 2

    private var N: Double { Exp.fStops[apIdx] }
    private var dof: (near: Double, far: Double) { Exp.dofCalc(N: N, focal: focal, distance: distance) }

    var body: some View {
        VStack(spacing: 14) {
            Card(title: "Zone de netteté") {
                DepthSceneView(apIdx: apIdx, focal: focal, distance: distance,
                               near: dof.near, far: dof.far)

                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        IrisView(openFrac: 1 - (Double(apIdx) / 8) * 0.92, glow: false, size: 104)
                        VStack(spacing: 1) {
                            Text("f/\(fStr(N))").font(.mono(20)).foregroundStyle(T.ink)
                            Text("OUVERTURE (titre)").font(.disp(8)).tracking(1.5).foregroundStyle(T.steel)
                        }
                    }
                    VStack(alignment: .leading, spacing: 9) {
                        ctrlRow("Ouverture", "f/\(fStr(N))")
                        Slider(value: Binding(
                            get: { Double(apIdx) },
                            set: { apIdx = Int($0.rounded()) }), in: 0...8, step: 1).tint(T.amber)
                        ctrlRow("Focale", "\(Int(focal)) mm")
                        Slider(value: $focal, in: 24...200, step: 1).tint(T.amber)
                        ctrlRow("Distance", "\(frNum(distance)) m")
                        Slider(value: $distance, in: 0.5...15, step: 0.1).tint(T.amber)
                    }
                }

                StatRow(key: "Profondeur de champ", value: dofText, color: T.glass)
                StatRow(key: "Net de … à …", value: rangeText)
                Text(note).font(.system(size: 13)).foregroundStyle(T.steel)
                Tip(emoji: "🔎") {
                    Text("**Grande ouverture** (petit chiffre, f/1.4) = faible profondeur → fond flou. **Petite ouverture** (f/16) = grande profondeur → tout net.")
                }
            }

            Card(title: "Lecture sur l'objectif") {
                LensView(apIdx: apIdx, focal: focal, distance: distance, near: dof.near, far: dof.far)
                HStack(spacing: 16) {
                    legend(T.amber, L("Ouverture"))
                    legend(T.steelHi, L("Mise au point"))
                    legend(T.glass, L("Zone nette"))
                }
                Tip(emoji: "📐") {
                    Text("Sur l'échelle du milieu, ton **f/…** apparaît deux fois de part et d'autre du repère : à gauche le début de la zone nette, à droite la fin. Plus tu fermes, plus ils s'écartent.")
                }
            }
        }
    }

    private var dofText: String {
        dof.far.isInfinite ? L("∞ (illimitée)") : "\(frNum(dof.far - dof.near)) m"
    }
    private var rangeText: String {
        "\(frNum(dof.near)) m → " + (dof.far.isInfinite ? "∞" : "\(frNum(dof.far)) m")
    }
    private var note: String {
        if N <= 2.8 { return L("f/%@ : profondeur très courte — parfait pour un portrait avec fond fondu.", fStr(N)) }
        if N >= 11 { return L("f/%@ : grande profondeur — idéal paysage, tout est net.", fStr(N)) }
        return L("f/%@ : profondeur intermédiaire, polyvalente.", fStr(N))
    }
    private func ctrlRow(_ caption: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(caption).textCase(.uppercase).font(.mono(9)).tracking(1).foregroundStyle(T.steel)
            Spacer()
            Text(value).font(.mono(12)).foregroundStyle(T.ink)
        }
    }
    private func legend(_ c: Color, _ s: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 12, height: 12)
            Text(s).font(.system(size: 11)).foregroundStyle(T.steel)
        }
    }
}
