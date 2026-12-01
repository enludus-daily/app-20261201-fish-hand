import SwiftUI
import UIKit

/// 夕焼けの湖の木の桟橋：橙から紫の空・湖面のきらめき・木の板・版画風の線の魚の札・ブリキのルアー箱。
/// 見出しは太いセリフ、数字は等幅の太字。暗い地には生成りの文字、明るい札には濃い焦げ茶の文字（小さい灰色の文字を明るい地に置かない）
enum Theme {
    // 空と湖
    static let skyTop = Color(hex: 0x2E2152)
    static let skyMid = Color(hex: 0xB5487A)
    static let skyLow = Color(hex: 0xF58E4A)
    static let sun = Color(hex: 0xFFD27A)
    static let sunCore = Color(hex: 0xFFF2C9)
    static let hills = Color(hex: 0x3A2346)
    static let waterTop = Color(hex: 0x6B3F78)
    static let waterDeep = Color(hex: 0x1F2550)
    static let sparkle = Color(hex: 0xFFE0A3)
    static let reed = Color(hex: 0x2A2236)

    // 木の桟橋
    static let plank = Color(hex: 0x7A4B2E)
    static let plankLight = Color(hex: 0x9C6640)
    static let plankDark = Color(hex: 0x3E2516)
    static let grain = Color(hex: 0x5C3620)

    // 魚の札（白木）
    static let card = Color(hex: 0xF2DDB4)
    static let cardEdge = Color(hex: 0xC99A62)
    static let ink = Color(hex: 0x2B1A12)
    static let inkSoft = Color(hex: 0x5A3E2C)

    // 暗い地の上の文字
    static let cream = Color(hex: 0xFFF1DC)
    static let creamSoft = Color(hex: 0xF3D9BC)

    // ブリキのルアー箱
    static let tin = Color(hex: 0xA9B0B8)
    static let tinLight = Color(hex: 0xD6DBE0)
    static let tinDark = Color(hex: 0x4F5660)

    // ちょうちんの橙（主なボタン）
    static let lantern = Color(hex: 0xF7A04B)
    static let lanternDeep = Color(hex: 0xA9541E)

    static let good = Color(hex: 0x8FD18A)
    static let bad = Color(hex: 0xFF8A7A)
    static let mark = Color(hex: 0xE0453A)

    static func suit(_ s: Suit) -> Color {
        switch s {
        case .trout: Color(hex: 0xD2412E)
        case .bass: Color(hex: 0x3C8A4E)
        case .catfish: Color(hex: 0x2E67AE)
        case .carp: Color(hex: 0xD6951B)
        }
    }

    static func suitSoft(_ s: Suit) -> Color {
        switch s {
        case .trout: Color(hex: 0xF6C9BC)
        case .bass: Color(hex: 0xC8E2C4)
        case .catfish: Color(hex: 0xC4D6EE)
        case .carp: Color(hex: 0xF4DDA4)
        }
    }

    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 14
    static let radiusL: CGFloat = 22

    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .black, design: .serif) }
    static func label(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font { .system(size: size, weight: weight, design: .default) }
    static func digits(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .serif).monospacedDigit()
    }

    /// 夕焼けの空（湖ごとに少しずつ夜へ）
    static func sky(_ dusk: Double) -> LinearGradient {
        LinearGradient(colors: [skyTop.mix(Color(hex: 0x120E2A), dusk * 0.6),
                                skyMid.mix(Color(hex: 0x4A2A6A), dusk * 0.7),
                                skyLow.mix(Color(hex: 0x8A3E5E), dusk * 0.7)],
                       startPoint: .top, endPoint: .bottom)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }

    /// 2 つの色を混ぜる（t = 0 で自分、1 で other）
    func mix(_ other: Color, _ t: Double) -> Color {
        let a = UIColor(self), b = UIColor(other)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let k = CGFloat(max(0, min(1, t)))
        return Color(.sRGB, red: Double(r1 + (r2 - r1) * k), green: Double(g1 + (g2 - g1) * k), blue: Double(b1 + (b2 - b1) * k), opacity: Double(a1 + (a2 - a1) * k))
    }
}

/// 木の板の地（横の板目と、板の継ぎ目）
struct PlankBackground: View {
    var body: some View {
        if Launch.isFreshUITest {
            // UI テストでは描画を軽くする（押せる判定が描き直しを待ち続けないように）
            Theme.plank.accessibilityHidden(true)
        } else {
            planks
        }
    }

    private var planks: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.plank))
            let h: CGFloat = 34
            var y: CGFloat = 0
            var row = 0
            while y < size.height {
                let shade = row % 2 == 0 ? Theme.plankLight.opacity(0.35) : Color.clear
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: h)), with: .color(shade))
                var seam = Path()
                seam.move(to: CGPoint(x: 0, y: y))
                seam.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(seam, with: .color(Theme.plankDark.opacity(0.8)), lineWidth: 2)
                // 板目
                for k in 0..<2 {
                    var g = Path()
                    let gy = y + h * (0.35 + 0.3 * CGFloat(k))
                    g.move(to: CGPoint(x: 0, y: gy))
                    var x: CGFloat = 0
                    while x < size.width {
                        x += 40
                        g.addQuadCurve(to: CGPoint(x: x, y: gy), control: CGPoint(x: x - 20, y: gy + ((row + k) % 2 == 0 ? 3 : -3)))
                    }
                    ctx.stroke(g, with: .color(Theme.grain.opacity(0.45)), lineWidth: 1)
                }
                // 釘
                let nx = CGFloat((row * 97) % 300) + 30
                ctx.fill(Path(ellipseIn: CGRect(x: nx, y: y + h / 2 - 2, width: 4, height: 4)), with: .color(Theme.plankDark))
                y += h
                row += 1
            }
        }
        .accessibilityHidden(true)
    }
}

/// 白木の札（板の地の上に置く、明るい札。角は少し丸く、下に厚み）
struct WoodCard: ViewModifier {
    var padding: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusM).fill(Theme.card)
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusM).stroke(Theme.cardEdge, lineWidth: 1.5))
                    .shadow(color: Theme.plankDark.opacity(0.7), radius: 0, x: 0, y: 3)
            )
    }
}

extension View {
    func woodCard(padding: CGFloat = 14) -> some View { modifier(WoodCard(padding: padding)) }
}

/// ちょうちんの橙の大きなボタン（下に濃い厚み）
struct LanternButtonStyle: ButtonStyle {
    var tint: Color = Theme.lantern
    var deep: Color = Theme.lanternDeep
    @Environment(\.isEnabled) private var enabled

    init(tint: Color = Theme.lantern, deep: Color = Theme.lanternDeep) {
        self.tint = tint
        self.deep = deep
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.title(19))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 8)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 16).fill(deep).offset(y: configuration.isPressed ? 1 : 4)
                    RoundedRectangle(cornerRadius: 16).fill(tint).offset(y: configuration.isPressed ? 1 : 0)
                }
            )
            .opacity(enabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// 濃い木の小さいボタン（生成りの文字）
struct ChipButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    var wide = false

    init(wide: Bool = false) { self.wide = wide }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(15, .heavy))
            .foregroundStyle(Theme.cream)
            .padding(.horizontal, 12)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 44)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.45)).offset(y: configuration.isPressed ? 1 : 3)
                    RoundedRectangle(cornerRadius: 12).fill(Theme.plankDark).offset(y: configuration.isPressed ? 1 : 0)
                    RoundedRectangle(cornerRadius: 12).stroke(Theme.plankLight, lineWidth: 1).offset(y: configuration.isPressed ? 1 : 0)
                }
            )
            .opacity(enabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}

/// 残りの数を丸で（勝負・投げ直し）
struct Pips: View {
    var left: Int
    var total: Int
    var color: Color
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                Circle().fill(i < left ? color : Color.clear)
                    .overlay(Circle().stroke(color, lineWidth: 1.5))
                    .frame(width: 10, height: 10)
            }
        }
    }
}
