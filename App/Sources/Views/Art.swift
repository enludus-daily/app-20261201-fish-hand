import SwiftUI

// MARK: 湖

/// 夕焼けの湖（Canvas）。上は空と夕日と山の影、下は湖面のきらめき。
/// 投げる 3 か所：左手前の浅瀬（葦）・まん中奥の深み（渦）・右の桟橋の下（杭）。
/// きらめきは 1 秒 10 回まで。止めている間（撮影・UI テスト・シートの間）は描き直さない
struct LakeScene: View {
    var lake: Lake
    var lastSpot: Spot?
    var castCount: Int = 0
    var floatStyle: Int = 0
    var animate: Bool

    var body: some View {
        Group {
            if Launch.isFreshUITest {
                // UI テストでは Canvas を描かない（CI のシミュレータは CPU で描くため重い）
                LinearGradient(colors: [Theme.skyMid, Theme.waterTop, Theme.waterDeep], startPoint: .top, endPoint: .bottom)
            } else if animate {
                TimelineView(.animation(minimumInterval: 0.1)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
                    Canvas { ctx, size in
                        LakeScene.draw(ctx: &ctx, size: size, lake: lake, t: t, lastSpot: lastSpot, castCount: castCount, floatStyle: floatStyle)
                    }
                }
            } else {
                // 止めている間は TimelineView を置かない（撮影・UI テスト・シートの間に描き直さない）
                let light = Launch.isFreshUITest
                Canvas { ctx, size in
                    LakeScene.draw(ctx: &ctx, size: size, lake: lake, t: 0, lastSpot: lastSpot, castCount: castCount, floatStyle: floatStyle, light: light)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// 投げる場所の中心（0〜1）
    static func center(_ spot: Spot) -> CGPoint {
        switch spot {
        case .shallows: CGPoint(x: 0.2, y: 0.8)
        case .deep: CGPoint(x: 0.5, y: 0.58)
        case .pier: CGPoint(x: 0.8, y: 0.8)
        }
    }

    static let horizon: CGFloat = 0.42

    static func draw(ctx: inout GraphicsContext, size: CGSize, lake: Lake, t: Double, lastSpot: Spot?, castCount: Int, floatStyle: Int, light: Bool = false) {
        let w = size.width, h = size.height
        let hy = h * horizon
        let dusk = lake.dusk
        // 空
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: hy + 1)),
                 with: .linearGradient(Gradient(colors: [Theme.skyTop.mix(Color(hex: 0x120E2A), dusk * 0.6),
                                                         Theme.skyMid.mix(Color(hex: 0x4A2A6A), dusk * 0.7),
                                                         Theme.skyLow.mix(Color(hex: 0x8A3E5E), dusk * 0.7)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: hy)))
        // 星（夜に近い湖ほど）
        if dusk > 0.3 && !light {
            var r = SeededRandom(seed: UInt64(lake.index) + 5)
            for _ in 0..<Int(30 * dusk) {
                let x = CGFloat(r.unit()) * w, y = CGFloat(r.unit()) * hy * 0.6
                let s = CGFloat(1 + r.unit() * 1.5)
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s)), with: .color(Theme.sunCore.opacity(0.5 + 0.4 * r.unit())))
            }
        }
        // 夕日（湖ごとに沈んでいく）
        let sunX = w * CGFloat(0.58 + 0.04 * Double(lake.index % 3))
        let sunR = min(w, h) * 0.12
        let sunY = hy - sunR * CGFloat(0.9 - dusk * 0.8)
        ctx.fill(Path(ellipseIn: CGRect(x: sunX - sunR * 1.8, y: sunY - sunR * 1.8, width: sunR * 3.6, height: sunR * 3.6)),
                 with: .radialGradient(Gradient(colors: [Theme.sun.opacity(0.55), Theme.sun.opacity(0)]), center: CGPoint(x: sunX, y: sunY), startRadius: sunR * 0.5, endRadius: sunR * 1.8))
        ctx.fill(Path(ellipseIn: CGRect(x: sunX - sunR, y: sunY - sunR, width: sunR * 2, height: sunR * 2)),
                 with: .linearGradient(Gradient(colors: [Theme.sunCore, Theme.sun]), startPoint: CGPoint(x: sunX, y: sunY - sunR), endPoint: CGPoint(x: sunX, y: sunY + sunR)))
        // 山の影（2 重）
        for layer in 0..<2 {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: hy))
            let steps = 7
            var r = SeededRandom(seed: UInt64(lake.index * 13 + layer))
            for i in 0...steps {
                let x = w * CGFloat(i) / CGFloat(steps)
                let peak = hy - h * (layer == 0 ? 0.07 : 0.12) * CGFloat(0.4 + r.unit() * 0.6)
                p.addLine(to: CGPoint(x: x, y: peak))
            }
            p.addLine(to: CGPoint(x: w, y: hy))
            p.closeSubpath()
            ctx.fill(p, with: .color(layer == 0 ? Theme.hills : Theme.hills.mix(Theme.skyMid, 0.35)))
        }
        // 湖
        let water = CGRect(x: 0, y: hy, width: w, height: h - hy)
        ctx.fill(Path(water), with: .linearGradient(Gradient(colors: [Theme.waterTop.mix(Theme.skyLow, 0.25 * (1 - dusk)), Theme.waterDeep]),
                                                    startPoint: CGPoint(x: 0, y: hy), endPoint: CGPoint(x: 0, y: h)))
        // 夕日の映り込み（縦に並ぶ光の線）
        for k in 0..<9 {
            let y = hy + 6 + CGFloat(k) * (h - hy) * 0.06
            let wobble = CGFloat(sin(t * 2 + Double(k)) * 6)
            let len = sunR * (1.6 - CGFloat(k) * 0.12)
            var p = Path()
            p.move(to: CGPoint(x: sunX - len / 2 + wobble, y: y))
            p.addLine(to: CGPoint(x: sunX + len / 2 + wobble, y: y))
            ctx.stroke(p, with: .color(Theme.sparkle.opacity(0.75 - Double(k) * 0.07)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        // きらめき
        var r = SeededRandom(seed: 77)
        for i in 0..<(light ? 0 : 26) {
            let bx = CGFloat(r.unit()) * w, by = hy + 10 + CGFloat(r.unit()) * (h - hy - 14)
            let phase = sin(t * 3 + Double(i) * 1.7)
            let a = 0.25 + 0.35 * max(0, phase)
            var p = Path()
            p.move(to: CGPoint(x: bx - 6, y: by))
            p.addLine(to: CGPoint(x: bx + 6, y: by))
            ctx.stroke(p, with: .color(Theme.sparkle.opacity(a)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
        // 深み：渦
        let dc = center(.deep)
        let dp = CGPoint(x: w * dc.x, y: h * dc.y)
        for k in 0..<3 {
            let rx = w * (0.16 - CGFloat(k) * 0.045), ry = h * (0.07 - CGFloat(k) * 0.018)
            ctx.stroke(Path(ellipseIn: CGRect(x: dp.x - rx, y: dp.y - ry, width: rx * 2, height: ry * 2)),
                       with: .color(Color.black.opacity(0.25 + Double(k) * 0.1)), lineWidth: 3)
        }
        ctx.fill(Path(ellipseIn: CGRect(x: dp.x - w * 0.06, y: dp.y - h * 0.025, width: w * 0.12, height: h * 0.05)), with: .color(Color.black.opacity(0.35)))
        // 浅瀬：明るい水と葦
        let sc = center(.shallows)
        let sp = CGPoint(x: w * sc.x, y: h * sc.y)
        ctx.fill(Path(ellipseIn: CGRect(x: sp.x - w * 0.2, y: sp.y - h * 0.07, width: w * 0.4, height: h * 0.16)),
                 with: .color(Theme.sparkle.opacity(0.13)))
        for i in 0..<(light ? 0 : 9) {
            let x = w * (0.01 + 0.025 * CGFloat(i))
            let top = h * (0.6 + 0.04 * CGFloat(i % 3))
            var p = Path()
            p.move(to: CGPoint(x: x, y: h))
            let sway = CGFloat(sin(t + Double(i)) * 2)
            p.addQuadCurve(to: CGPoint(x: x + 6 + sway, y: top), control: CGPoint(x: x - 4, y: (h + top) / 2))
            ctx.stroke(p, with: .color(Theme.reed), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: x + 3, y: top - 2, width: 6, height: 16)), with: .color(Theme.plankDark))
        }
        // 桟橋（右から湖へ）
        let deckY = h * 0.66
        let deckX = w * 0.7
        for k in 0..<4 {
            let px = deckX + CGFloat(k) * (w - deckX) / 3.2
            ctx.fill(Path(CGRect(x: px, y: deckY, width: 7, height: h - deckY)), with: .color(Theme.plankDark))
            // 杭の映り
            ctx.fill(Path(CGRect(x: px, y: h - 8, width: 7, height: 8)), with: .color(Theme.sparkle.opacity(0.2)))
        }
        var deck = Path()
        deck.move(to: CGPoint(x: deckX - 8, y: deckY))
        deck.addLine(to: CGPoint(x: w, y: deckY - h * 0.05))
        deck.addLine(to: CGPoint(x: w, y: deckY + 4))
        deck.addLine(to: CGPoint(x: deckX - 8, y: deckY + 12))
        deck.closeSubpath()
        ctx.fill(deck, with: .color(Theme.plank))
        ctx.stroke(deck, with: .color(Theme.plankDark), lineWidth: 2)
        // 投げたところ：浮きと波紋
        if let spot = lastSpot {
            let c = center(spot)
            let p = CGPoint(x: w * c.x, y: h * c.y)
            for k in 0..<3 {
                let grow = (t * 0.8 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                let rr = 10 + 30 * CGFloat(t == 0 ? Double(k) / 3 + 0.2 : grow)
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x - rr, y: p.y - rr * 0.35, width: rr * 2, height: rr * 0.7)),
                           with: .color(Theme.sparkle.opacity(0.6 * (1 - Double(rr - 10) / 34))), lineWidth: 1.5)
            }
            let bob = CGFloat(sin(t * 4)) * 2
            Bobber.draw(ctx: &ctx, at: CGPoint(x: p.x, y: p.y + bob), size: 9, style: floatStyle)
        }
    }
}

/// 浮き（Pro で色を選べる）
enum Bobber {
    static func colors(_ style: Int) -> (Color, Color) {
        switch style {
        case 1: (Color(hex: 0x9CFF8A), Color(hex: 0x1E3A2A))
        case 2: (Color(hex: 0xF5C542), Color(hex: 0x5A3A0A))
        case 3: (Color(hex: 0xFF9EC4), Color.white)
        default: (Color(hex: 0xE5402F), Color.white)
        }
    }

    static func draw(ctx: inout GraphicsContext, at p: CGPoint, size s: CGFloat, style: Int) {
        let (top, bottom) = colors(style)
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2)), with: .color(bottom))
        var cap = Path()
        cap.addArc(center: p, radius: s, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        cap.closeSubpath()
        ctx.fill(cap, with: .color(top))
        ctx.stroke(Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2)), with: .color(Theme.ink), lineWidth: 1.5)
        var stick = Path()
        stick.move(to: CGPoint(x: p.x, y: p.y - s))
        stick.addLine(to: CGPoint(x: p.x, y: p.y - s * 2))
        ctx.stroke(stick, with: .color(Theme.ink), lineWidth: 2)
    }
}

// MARK: 魚

/// 版画風の魚（太い輪郭・数本の彫りの線）。種類ごとに模様が違う
struct FishGlyph: View {
    var suit: Suit
    var body: some View {
        Group {
            if Launch.isFreshUITest {
                // UI テストでは Canvas を描かない
                Capsule().fill(Theme.suit(suit)).padding(.vertical, 8).padding(.horizontal, 4)
            } else {
                Canvas { ctx, size in FishGlyph.draw(ctx: &ctx, rect: CGRect(origin: .zero, size: size), suit: suit) }
            }
        }
        .accessibilityHidden(true)
    }

    static func outline(_ r: CGRect) -> Path {
        var p = Path()
        let nose = CGPoint(x: r.minX + r.width * 0.04, y: r.midY)
        let tailJoin = CGPoint(x: r.minX + r.width * 0.74, y: r.midY)
        p.move(to: nose)
        p.addQuadCurve(to: tailJoin, control: CGPoint(x: r.minX + r.width * 0.36, y: r.minY - r.height * 0.05))
        p.addQuadCurve(to: nose, control: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY + r.height * 0.05))
        p.closeSubpath()
        return p
    }

    static func draw(ctx: inout GraphicsContext, rect: CGRect, suit: Suit) {
        let r = rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.18)
        let color = Theme.suit(suit)
        let line = max(1.5, r.width * 0.03)
        // 尾
        var tail = Path()
        tail.move(to: CGPoint(x: r.minX + r.width * 0.7, y: r.midY))
        tail.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.05))
        tail.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.05), control: CGPoint(x: r.maxX - r.width * 0.08, y: r.midY))
        tail.closeSubpath()
        ctx.fill(tail, with: .color(color))
        ctx.stroke(tail, with: .color(Theme.ink), style: StrokeStyle(lineWidth: line, lineJoin: .round))
        // 背びれ
        var fin = Path()
        fin.move(to: CGPoint(x: r.minX + r.width * 0.3, y: r.minY + r.height * 0.12))
        fin.addLine(to: CGPoint(x: r.minX + r.width * 0.45, y: r.minY - r.height * 0.18))
        fin.addLine(to: CGPoint(x: r.minX + r.width * 0.56, y: r.minY + r.height * 0.14))
        ctx.fill(fin, with: .color(color.mix(Theme.ink, 0.25)))
        ctx.stroke(fin, with: .color(Theme.ink), style: StrokeStyle(lineWidth: line * 0.8, lineJoin: .round))
        // 胴
        let b = outline(r)
        ctx.fill(b, with: .color(color))
        // 模様（クリップして彫る）
        ctx.drawLayer { layer in
            layer.clip(to: b)
            switch suit {
            case .trout:
                // 赤い帯と黒い点
                layer.fill(Path(CGRect(x: r.minX, y: r.midY - r.height * 0.08, width: r.width, height: r.height * 0.16)), with: .color(Theme.suitSoft(.trout).opacity(0.8)))
                var rr = SeededRandom(seed: 3)
                for _ in 0..<9 {
                    let x = r.minX + r.width * CGFloat(0.2 + 0.5 * rr.unit()), y = r.minY + r.height * CGFloat(0.2 + 0.25 * rr.unit())
                    layer.fill(Path(ellipseIn: CGRect(x: x, y: y, width: line * 1.3, height: line * 1.3)), with: .color(Theme.ink))
                }
            case .bass:
                // 横の黒い縞
                var p = Path()
                p.move(to: CGPoint(x: r.minX + r.width * 0.15, y: r.midY))
                for i in 1...6 {
                    p.addLine(to: CGPoint(x: r.minX + r.width * (0.15 + 0.1 * CGFloat(i)), y: r.midY + (i % 2 == 0 ? -1 : 1) * r.height * 0.06))
                }
                layer.stroke(p, with: .color(Theme.ink), style: StrokeStyle(lineWidth: line * 1.4, lineJoin: .round))
                layer.fill(Path(CGRect(x: r.minX, y: r.midY + r.height * 0.18, width: r.width, height: r.height)), with: .color(Theme.suitSoft(.bass)))
            case .catfish:
                // 腹の明るい色
                layer.fill(Path(CGRect(x: r.minX, y: r.midY + r.height * 0.12, width: r.width, height: r.height)), with: .color(Theme.suitSoft(.catfish)))
            case .carp:
                // うろこ
                for row in 0..<3 {
                    for col in 0..<5 {
                        let x = r.minX + r.width * (0.18 + 0.11 * CGFloat(col)) + (row % 2 == 0 ? 0 : r.width * 0.055)
                        let y = r.minY + r.height * (0.25 + 0.22 * CGFloat(row))
                        var a = Path()
                        a.addArc(center: CGPoint(x: x, y: y), radius: r.width * 0.05, startAngle: .degrees(-60), endAngle: .degrees(60), clockwise: false)
                        layer.stroke(a, with: .color(Theme.ink.opacity(0.7)), lineWidth: line * 0.6)
                    }
                }
            }
            // 彫りの線（えら）
            var gill = Path()
            gill.move(to: CGPoint(x: r.minX + r.width * 0.2, y: r.minY + r.height * 0.18))
            gill.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.2, y: r.maxY - r.height * 0.18), control: CGPoint(x: r.minX + r.width * 0.27, y: r.midY))
            layer.stroke(gill, with: .color(Theme.ink), lineWidth: line * 0.8)
        }
        ctx.stroke(b, with: .color(Theme.ink), style: StrokeStyle(lineWidth: line, lineJoin: .round))
        // 目
        let eye = CGRect(x: r.minX + r.width * 0.1, y: r.midY - r.height * 0.16, width: r.width * 0.07, height: r.width * 0.07)
        ctx.fill(Path(ellipseIn: eye), with: .color(Theme.card))
        ctx.stroke(Path(ellipseIn: eye), with: .color(Theme.ink), lineWidth: line * 0.7)
        ctx.fill(Path(ellipseIn: eye.insetBy(dx: eye.width * 0.28, dy: eye.height * 0.28)), with: .color(Theme.ink))
        // ナマズのひげ
        if suit == .catfish {
            for k in 0..<2 {
                var w = Path()
                w.move(to: CGPoint(x: r.minX + r.width * 0.06, y: r.midY + CGFloat(k) * 3))
                w.addQuadCurve(to: CGPoint(x: r.minX - r.width * 0.03, y: r.midY + r.height * (0.35 + 0.15 * CGFloat(k))),
                               control: CGPoint(x: r.minX - r.width * 0.06, y: r.midY))
                ctx.stroke(w, with: .color(Theme.ink), lineWidth: line * 0.7)
            }
        }
    }
}

/// 長靴（外れ）
struct BootGlyph: View {
    var body: some View {
        if Launch.isFreshUITest {
            RoundedRectangle(cornerRadius: 4).fill(Color(hex: 0x4E5A3C)).padding(10).accessibilityHidden(true)
        } else {
            art
        }
    }

    private var art: some View {
        Canvas { ctx, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: size.width * 0.22, dy: size.height * 0.1)
            var p = Path()
            p.move(to: CGPoint(x: r.minX + r.width * 0.15, y: r.minY))
            p.addLine(to: CGPoint(x: r.minX + r.width * 0.6, y: r.minY))
            p.addLine(to: CGPoint(x: r.minX + r.width * 0.6, y: r.minY + r.height * 0.6))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.1), control: CGPoint(x: r.maxX, y: r.minY + r.height * 0.62))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + r.width * 0.12, y: r.maxY))
            p.closeSubpath()
            ctx.fill(p, with: .color(Color(hex: 0x4E5A3C)))
            ctx.stroke(p, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            // しずく
            ctx.fill(Path(ellipseIn: CGRect(x: r.minX + r.width * 0.3, y: r.maxY + 1, width: 4, height: 6)), with: .color(Theme.catfishDrop))
        }
        .accessibilityHidden(true)
    }
}

extension Theme {
    static let catfishDrop = Color(hex: 0x6EA6E0)
}

/// 魚の札（白木の札・角に大きさ・版画の魚）。選ぶと持ち上がって「逃がす」
struct FishCard: View {
    var item: Catch?
    var marked = false
    var glow = false
    var fresh = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                if let item {
                    RoundedRectangle(cornerRadius: Theme.radiusS)
                        .fill(item.suit.map { Theme.suitSoft($0).mix(Theme.card, 0.45) } ?? Theme.card.mix(Theme.tin, 0.3))
                    VStack(spacing: 0) {
                        HStack {
                            Text(item.isBoot ? "0" : "\(item.size)")
                                .font(Theme.digits(w * 0.34))
                                .foregroundStyle(item.suit.map(Theme.suit) ?? Theme.inkSoft)
                                .shadow(color: Theme.ink.opacity(0.4), radius: 0, x: 1, y: 1)
                            Spacer(minLength: 0)
                        }
                        Group {
                            if let s = item.suit { FishGlyph(suit: s) } else { BootGlyph() }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        Text(item.isBoot ? tr("長靴", "Old boot") : trf("%dcm", "%dcm", item.centimeters))
                            .font(Theme.label(max(9, w * 0.16), .heavy))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(w * 0.08)
                } else {
                    RoundedRectangle(cornerRadius: Theme.radiusS)
                        .fill(Color.black.opacity(0.22))
                    RoundedRectangle(cornerRadius: Theme.radiusS)
                        .stroke(Theme.creamSoft.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    Image(systemName: "water.waves").font(.system(size: w * 0.26, weight: .bold)).foregroundStyle(Theme.creamSoft.opacity(0.8))
                }
                RoundedRectangle(cornerRadius: Theme.radiusS)
                    .stroke(glow ? Theme.sun : (item == nil ? Color.clear : Theme.ink), lineWidth: glow ? 3 : 1.5)
                if marked {
                    RoundedRectangle(cornerRadius: Theme.radiusS).fill(Theme.ink.opacity(0.35))
                    Text(tr("逃がす", "Release"))
                        .font(Theme.label(max(10, w * 0.17), .black))
                        .foregroundStyle(Theme.cream)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .padding(.horizontal, 4).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.mark))
                        .rotationEffect(.degrees(-12))
                }
            }
            .shadow(color: Color.black.opacity(item == nil ? 0 : 0.45), radius: 0, x: 0, y: 3)
        }
        .aspectRatio(0.72, contentMode: .fit)
        .offset(y: marked ? -10 : 0)
        .scaleEffect(fresh ? 1.06 : 1)
    }
}

// MARK: ルアー

/// ルアーの形
struct LureGlyph: View {
    var shape: LureShape
    var color: Color
    var body: some View {
        Canvas { ctx, size in
            let r = CGRect(origin: .zero, size: size).insetBy(dx: size.width * 0.12, dy: size.height * 0.12)
            let line = max(1.5, r.width * 0.05)
            let ink = GraphicsContext.Shading.color(Theme.ink)
            func hook(at p: CGPoint) {
                var h = Path()
                h.move(to: p)
                h.addLine(to: CGPoint(x: p.x, y: p.y + r.height * 0.18))
                h.addQuadCurve(to: CGPoint(x: p.x - r.width * 0.12, y: p.y + r.height * 0.12), control: CGPoint(x: p.x - r.width * 0.1, y: p.y + r.height * 0.3))
                ctx.stroke(h, with: ink, lineWidth: line * 0.8)
            }
            switch shape {
            case .spinner:
                var blade = Path(ellipseIn: CGRect(x: r.minX + r.width * 0.1, y: r.minY + r.height * 0.15, width: r.width * 0.5, height: r.height * 0.3))
                blade = blade.applying(.identity)
                ctx.fill(blade, with: .color(color))
                ctx.stroke(blade, with: ink, lineWidth: line)
                var wire = Path()
                wire.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.3))
                wire.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.55))
                ctx.stroke(wire, with: ink, lineWidth: line * 0.7)
                ctx.fill(Path(ellipseIn: CGRect(x: r.midX, y: r.minY + r.height * 0.4, width: r.width * 0.25, height: r.height * 0.2)), with: .color(Theme.tinDark))
                hook(at: CGPoint(x: r.maxX - r.width * 0.1, y: r.minY + r.height * 0.55))
            case .worm:
                var p = Path()
                p.move(to: CGPoint(x: r.minX, y: r.midY))
                p.addCurve(to: CGPoint(x: r.maxX, y: r.midY), control1: CGPoint(x: r.minX + r.width * 0.33, y: r.minY), control2: CGPoint(x: r.minX + r.width * 0.66, y: r.maxY))
                ctx.stroke(p, with: .color(Theme.ink), style: StrokeStyle(lineWidth: r.height * 0.24, lineCap: .round))
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: r.height * 0.17, lineCap: .round))
            case .minnow:
                FishGlyph.draw(ctx: &ctx, rect: r, suit: .trout)
                ctx.fill(Path(r.insetBy(dx: r.width * 0.3, dy: r.height * 0.42)), with: .color(color.opacity(0.9)))
                hook(at: CGPoint(x: r.midX, y: r.midY + r.height * 0.15))
            case .jig:
                ctx.fill(Path(ellipseIn: CGRect(x: r.minX, y: r.minY + r.height * 0.2, width: r.width * 0.4, height: r.width * 0.4)), with: .color(color))
                ctx.stroke(Path(ellipseIn: CGRect(x: r.minX, y: r.minY + r.height * 0.2, width: r.width * 0.4, height: r.width * 0.4)), with: ink, lineWidth: line)
                for k in 0..<5 {
                    var s = Path()
                    s.move(to: CGPoint(x: r.minX + r.width * 0.35, y: r.minY + r.height * 0.35))
                    s.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * (0.15 + 0.15 * CGFloat(k))))
                    ctx.stroke(s, with: .color(color.mix(Theme.ink, 0.2)), lineWidth: line * 0.8)
                }
                hook(at: CGPoint(x: r.minX + r.width * 0.2, y: r.minY + r.height * 0.5))
            case .fly:
                for k in 0..<3 {
                    var f = Path()
                    f.move(to: CGPoint(x: r.midX, y: r.midY))
                    f.addQuadCurve(to: CGPoint(x: r.minX + r.width * (0.1 + 0.3 * CGFloat(k)), y: r.minY), control: CGPoint(x: r.minX + r.width * 0.2 * CGFloat(k), y: r.midY))
                    ctx.stroke(f, with: .color(k == 1 ? color : color.mix(.white, 0.3)), style: StrokeStyle(lineWidth: line * 1.6, lineCap: .round))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: r.midX - r.width * 0.12, y: r.midY - r.height * 0.08, width: r.width * 0.24, height: r.height * 0.16)), with: ink)
                hook(at: CGPoint(x: r.midX + r.width * 0.12, y: r.midY))
            case .bobber:
                Bobber.draw(ctx: &ctx, at: CGPoint(x: r.midX, y: r.midY + r.height * 0.1), size: r.width * 0.28, style: 0)
            case .net:
                ctx.stroke(Path(ellipseIn: CGRect(x: r.minX, y: r.minY, width: r.width * 0.7, height: r.height * 0.6)), with: .color(color), lineWidth: line * 1.4)
                for k in 1..<4 {
                    var g = Path()
                    g.move(to: CGPoint(x: r.minX + r.width * 0.175 * CGFloat(k), y: r.minY + 2))
                    g.addLine(to: CGPoint(x: r.minX + r.width * 0.175 * CGFloat(k), y: r.minY + r.height * 0.58))
                    ctx.stroke(g, with: ink, lineWidth: 0.8)
                }
                var hdl = Path()
                hdl.move(to: CGPoint(x: r.minX + r.width * 0.6, y: r.minY + r.height * 0.5))
                hdl.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                ctx.stroke(hdl, with: .color(Theme.plank), style: StrokeStyle(lineWidth: line * 1.5, lineCap: .round))
            case .boot:
                var p = Path()
                p.move(to: CGPoint(x: r.minX + r.width * 0.2, y: r.minY))
                p.addLine(to: CGPoint(x: r.minX + r.width * 0.6, y: r.minY))
                p.addLine(to: CGPoint(x: r.minX + r.width * 0.6, y: r.midY))
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.15))
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                p.addLine(to: CGPoint(x: r.minX + r.width * 0.2, y: r.maxY))
                p.closeSubpath()
                ctx.fill(p, with: .color(color))
                ctx.stroke(p, with: ink, lineWidth: line)
            case .rod:
                var p = Path()
                p.move(to: CGPoint(x: r.minX, y: r.maxY))
                p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.midY + r.height * 0.1))
                ctx.stroke(p, with: .color(Theme.plank), style: StrokeStyle(lineWidth: line * 1.5, lineCap: .round))
                ctx.fill(Path(ellipseIn: CGRect(x: r.minX + r.width * 0.1, y: r.maxY - r.height * 0.3, width: r.width * 0.22, height: r.width * 0.22)), with: .color(color))
                ctx.stroke(Path(ellipseIn: CGRect(x: r.minX + r.width * 0.1, y: r.maxY - r.height * 0.3, width: r.width * 0.22, height: r.width * 0.22)), with: ink, lineWidth: line * 0.7)
            case .lantern:
                let body = CGRect(x: r.minX + r.width * 0.25, y: r.minY + r.height * 0.2, width: r.width * 0.5, height: r.height * 0.6)
                ctx.fill(Path(ellipseIn: body.insetBy(dx: -r.width * 0.15, dy: -r.height * 0.1)), with: .radialGradient(Gradient(colors: [color.opacity(0.6), color.opacity(0)]), center: CGPoint(x: body.midX, y: body.midY), startRadius: 2, endRadius: r.width * 0.5))
                ctx.fill(Path(roundedRect: body, cornerRadius: 4), with: .color(color))
                ctx.stroke(Path(roundedRect: body, cornerRadius: 4), with: ink, lineWidth: line)
                ctx.fill(Path(CGRect(x: body.minX - 2, y: body.minY - 4, width: body.width + 4, height: 5)), with: ink)
            case .hook:
                var h = Path()
                h.move(to: CGPoint(x: r.midX, y: r.minY))
                h.addLine(to: CGPoint(x: r.midX, y: r.maxY - r.height * 0.25))
                h.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.2, y: r.midY + r.height * 0.1), control: CGPoint(x: r.minX + r.width * 0.15, y: r.maxY + r.height * 0.1))
                ctx.stroke(h, with: .color(color), style: StrokeStyle(lineWidth: line * 1.6, lineCap: .round))
                ctx.fill(Path(ellipseIn: CGRect(x: r.midX - 4, y: r.minY - 2, width: 8, height: 8)), with: ink)
            case .spoon:
                let s = CGRect(x: r.minX + r.width * 0.2, y: r.minY, width: r.width * 0.5, height: r.height * 0.75)
                ctx.fill(Path(ellipseIn: s), with: .linearGradient(Gradient(colors: [Theme.tinLight, color]), startPoint: CGPoint(x: s.minX, y: s.minY), endPoint: CGPoint(x: s.maxX, y: s.maxY)))
                ctx.stroke(Path(ellipseIn: s), with: ink, lineWidth: line)
                hook(at: CGPoint(x: s.midX, y: s.maxY))
            }
        }
        .accessibilityHidden(true)
    }
}

extension Lure {
    var color: Color {
        if let s = suit { return Theme.suit(s) }
        switch shape {
        case .boot: return Color(hex: 0x4E5A3C)
        case .lantern: return Theme.lantern
        case .net, .bobber: return Theme.sparkle
        case .hook: return Theme.tinDark
        case .spoon: return Theme.tin
        case .fly: return isPro ? Color(hex: 0x9B6BD6) : Color(hex: 0xE5402F)
        default: return isPro ? Color(hex: 0x9B6BD6) : Theme.lantern
        }
    }
}

/// ブリキのルアー札
struct LureCard: View {
    var lure: Lure
    var compact = false
    var glow = false
    var selected = false

    var body: some View {
        Group {
            if compact {
                VStack(spacing: 2) {
                    LureGlyph(shape: lure.shape, color: lure.color).frame(width: 34, height: 30)
                    Text(lure.name).font(Theme.label(9, .heavy)).foregroundStyle(Theme.ink)
                        .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center)
                }
                .padding(4)
                .frame(maxWidth: .infinity)
                .frame(height: 64)
            } else {
                HStack(spacing: 10) {
                    LureGlyph(shape: lure.shape, color: lure.color).frame(width: 46, height: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(lure.name).font(Theme.label(15, .black)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                            if lure.isPro {
                                Text("PRO").font(Theme.label(9, .black)).foregroundStyle(Theme.cream)
                                    .padding(.horizontal, 4).padding(.vertical, 1)
                                    .background(Capsule().fill(Color(hex: 0x6B3FA0)))
                            }
                        }
                        Text(lure.detail).font(Theme.label(13, .semibold)).foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(LinearGradient(colors: [Theme.tinLight, Theme.tin], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .topLeading) { Circle().fill(Theme.tinDark).frame(width: 4, height: 4).padding(5) }
                .overlay(alignment: .topTrailing) { Circle().fill(Theme.tinDark).frame(width: 4, height: 4).padding(5) }
        )
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(glow || selected ? Theme.sun : Theme.tinDark, lineWidth: glow || selected ? 3 : 1.5))
        .shadow(color: glow ? Theme.sun.opacity(0.8) : Color.black.opacity(0.4), radius: glow ? 6 : 0, x: 0, y: glow ? 0 : 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(lure.name)。\(lure.detail)")
    }
}
