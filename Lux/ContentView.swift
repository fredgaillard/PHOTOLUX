import SwiftUI

struct ContentView: View {
    @State private var mode = 0

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    Segmented(selection: $mode,
                              items: [L("Ouv. & Vitesse"),
                                      L("Ouv. & Profondeur"), L("Posemètre")])
                    switch mode {
                    case 0: ApertureShutterView()
                    case 1: ApertureDepthView()
                    default: LiveMeterView()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
                .frame(maxWidth: 440)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Text("PHOTOLUX").font(.disp(26, .bold)).tracking(3).foregroundStyle(T.ink)
                    Text(".").font(.disp(26, .bold)).foregroundStyle(T.amber)
                }
                Text("Exposition : ouverture, vitesse et profondeur de champ")
                    .font(.disp(10, .medium)).tracking(0.4)
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .foregroundStyle(T.steel)
            }
            Spacer()
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
    }
}

/// Sélecteur segmenté façon iOS avec pouce ambré.
struct Segmented: View {
    @Binding var selection: Int
    let items: [String]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items.indices, id: \.self) { i in
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) { selection = i }
                } label: {
                    Text(items[i])
                        .font(.disp(13.5, .semibold))
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundStyle(selection == i ? Color(0x1A1206) : T.steel)
                        .background(
                            Group {
                                if selection == i {
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(LinearGradient(colors: [T.amberSoft, T.amber],
                                                             startPoint: .top, endPoint: .bottom))
                                        .shadow(color: T.amber.opacity(0.35), radius: 5, y: 2)
                                }
                            }
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 13).fill(Color(0x111214))
                .overlay(RoundedRectangle(cornerRadius: 13).stroke(T.engrave, lineWidth: 1))
        )
    }
}

#Preview { ContentView() }
