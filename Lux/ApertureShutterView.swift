import SwiftUI

struct ApertureShutterView: View {
    @State private var apIdx: Int = 2
    @State private var ev1: Double = 13
    @State private var iso1: Int = 100
    @State private var recipTick = 1

    private var N: Double { Exp.fStops[apIdx] }
    private var t: Double { Exp.timeFor(N, ev: ev1, iso: Double(iso1)) }
    private var scene: (ico: String, name: String) { Exp.evLabel(ev1) }
    private var showRecipTip: Bool { recipTick % 3 == 0 }
    private var over: Int { Exp.overshoot(t) }
    private var shutterLabel: String {
        switch over {
        case 1:  return "> 1/8000"
        case -1: return "> 8 s"
        default: return Exp.snapShutter(t)
        }
    }
    private var overWarning: String {
        over == 1
            ? L("⚠︎ Dépassement : trop de lumière, même à 1/8000 s. Ferme l'ouverture ou baisse l'ISO.")
            : L("⚠︎ Dépassement : trop sombre, même à 8 s. Ouvre l'ouverture ou monte l'ISO.")
    }

    var body: some View {
        VStack(spacing: 14) {
            Card(title: "ISO") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Exp.isos, id: \.self) { v in
                            Chip(label: "\(v)", on: v == iso1, fill: true) { iso1 = v }
                        }
                    }
                }
            }

            Card(title: "Contexte") {
                Text("Lumière ambiante (EV)").font(.disp(11)).tracking(1).foregroundStyle(T.steel)
                Text("\(scene.ico) \(L(scene.name))")
                    .font(.disp(18, .semibold)).foregroundStyle(T.amber)
                Slider(value: $ev1, in: 4...16, step: 1).tint(T.amber)
                HStack {
                    Text("Bougie (emoji)").font(.mono(9)).foregroundStyle(T.steel)
                    Spacer()
                    Text("Plein soleil (emoji)").font(.mono(9)).foregroundStyle(T.steel)
                }
                Text("EV = lumière de la scène (à ISO 100). **+1 EV = 2× moins de lumière.**")
                    .font(.system(size: 12)).foregroundStyle(T.steel)
            }

            Card(title: "Ouverture et temps d'exposition") {
                ZStack {
                    IrisView(openFrac: 1 - (Double(apIdx) / 8) * 0.92, glow: true)
                    VStack(spacing: 2) {
                        Text("f/\(fStr(N))").font(.mono(26)).foregroundStyle(T.ink)
                        Text("OUVERTURE (titre)").font(.disp(9)).tracking(2).foregroundStyle(T.steel)
                    }
                }
                .frame(maxWidth: .infinity)

                Slider(value: Binding(
                    get: { Double(apIdx) },
                    set: { apIdx = Int($0.rounded()) }), in: 0...8, step: 1).tint(T.amber)

                StatRow(key: "Vitesse pour même expo", value: shutterLabel,
                        color: over != 0 ? T.hot : T.amber)

                if over != 0 {
                    Text(overWarning)
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(T.hot)
                } else if showRecipTip {
                    Tip(emoji: "⚖️") {
                        Text("**Réciprocité :** ouvrir d'un cran laisse entrer 2× plus de lumière → il faut un temps 2× plus court pour garder la même exposition.")
                    }
                } else {
                    Text(recipNote)
                        .font(.system(size: 13)).foregroundStyle(T.steel)
                }
            }
            .onChange(of: apIdx) { _, _ in recipTick += 1 }

            TapView(apIdx: apIdx, ev1: ev1, iso1: $iso1)
        }
    }

    private var recipNote: String {
        if apIdx > 0 {
            return L("À f/%@, il faut %@ s pour une expo correcte. Par rapport à f/%@, tu as fermé d'un cran → moitié de lumière → temps 2× plus long.",
                     fStr(N), Exp.snapShutter(t), fStr(Exp.fStops[apIdx-1]))
        }
        return L("À f/%@, il faut %@ s. C'est ta plus grande ouverture : temps le plus court possible ici.",
                 fStr(N), Exp.snapShutter(t))
    }
}
