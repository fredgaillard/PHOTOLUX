import SwiftUI

extension Color {
    init(_ hex: UInt, _ alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// Palette (identique à la version web).
enum T {
    static let bg      = Color(0x16171B)
    static let panel   = Color(0x212329)
    static let panel2  = Color(0x282B32)
    static let engrave = Color(0x3A3E47)
    static let steel   = Color(0x8A8F99)
    static let steelHi = Color(0xC8CDD6)
    static let ink     = Color(0xEDEFF3)
    static let amber   = Color(0xFFB43D)
    static let amberSoft = Color(0xFFC96B)
    static let glass   = Color(0x5B9DD9)
    static let hot     = Color(0xE5533C)
    static let ok      = Color(0x6FCF97)
    static let chipBg  = Color(0x1A1C21)
}

extension Font {
    static func mono(_ size: CGFloat, _ w: Font.Weight = .regular) -> Font {
        .system(size: size, weight: w, design: .monospaced)
    }
    static func disp(_ size: CGFloat, _ w: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: w)
    }
}

/// Carte panneau arrondie, avec titre optionnel.
struct Card<Content: View>: View {
    var title: LocalizedStringKey? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                Text(title)
                    .textCase(.uppercase)
                    .font(.disp(12, .semibold)).tracking(1.4)
                    .foregroundStyle(T.steel)
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18).fill(T.panel)
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(T.engrave, lineWidth: 1))
        )
    }
}

/// Puce sélectionnable (ISO, etc.).
struct Chip: View {
    let label: String
    let on: Bool
    var fill: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.mono(13))
                .frame(maxWidth: fill ? .infinity : nil)
                .padding(.vertical, 8).padding(.horizontal, 12)
                .foregroundStyle(on ? T.ink : T.steel)
                .background(RoundedRectangle(cornerRadius: 11).fill(on ? T.panel2 : T.chipBg))
                .overlay(RoundedRectangle(cornerRadius: 11).stroke(on ? T.steel : T.engrave, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Ligne clé / valeur.
struct StatRow: View {
    let key: LocalizedStringKey
    let value: String
    var color: Color = T.ink
    var body: some View {
        HStack {
            Text(key).textCase(.uppercase).font(.disp(11)).tracking(1).foregroundStyle(T.steel)
            Spacer()
            Text(value).font(.mono(16)).foregroundStyle(color)
        }
        .padding(.vertical, 11).padding(.horizontal, 14)
        .background(RoundedRectangle(cornerRadius: 12).fill(T.chipBg))
    }
}

/// Encadré "astuce".
struct Tip<Content: View>: View {
    let emoji: String
    @ViewBuilder var content: Content
    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Text(emoji).font(.system(size: 16))
            content.font(.system(size: 12.5)).foregroundStyle(T.steel)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(T.chipBg)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(T.engrave, lineWidth: 1)))
    }
}
