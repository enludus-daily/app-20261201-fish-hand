import SwiftUI

/// 釣り場：上に湖（3 か所をタップして投げる）、下に 5 匹の魚の札とルアー箱。
/// 主なボタン（投げる場所・捨てて投げ直す・勝負・次へ）は画面の下に固定
struct PlayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            PlankBackground().ignoresSafeArea()
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 10) {
                        TopBar()
                        LakeArea().frame(maxHeight: 520)
                        HandRow()
                        PreviewLine()
                        Spacer(minLength: 0)
                    }
                    ScrollView {
                        VStack(spacing: 12) {
                            if model.run.phase == .shop && model.reveal == nil { ShopPanel() }
                            LureBox(vertical: true)
                            HandTable()
                        }
                    }
                    .frame(width: 320)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            } else {
                VStack(spacing: 8) {
                    TopBar()
                    if model.run.phase == .shop && model.reveal == nil {
                        LakeArea().frame(height: 150)
                        ScrollView { ShopPanel() }
                    } else {
                        LakeArea().frame(maxHeight: .infinity)
                        HandRow()
                        PreviewLine()
                    }
                    LureBox(vertical: false)
                }
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomBar()
                .accessibilityHidden(model.activeSheet != nil)
        }
    }
}

// MARK: 上

private struct TopBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let run = model.run
        HStack(spacing: 10) {
            Button { model.quit() } label: {
                Image(systemName: "chevron.backward").font(.system(size: 16, weight: .heavy)).frame(width: 22)
            }
            .buttonStyle(ChipButtonStyle())
            .accessibilityLabel(tr("ホームへ", "Home"))
            .accessibilityIdentifier("main.quit")
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(trf("湖 %d/%d", "Lake %d/%d", run.lakeIndex + 1, run.lakeCount))
                        .font(Theme.label(12, .black)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(Theme.lantern))
                    Text(run.lake.name).font(Theme.title(18)).foregroundStyle(Theme.cream).lineLimit(1).minimumScaleFactor(0.7)
                }
                ProgressBar(value: run.lakeScore, target: run.kind.isPractice ? max(run.lake.target, 1) : run.lake.target)
            }
            VStack(alignment: .trailing, spacing: 5) {
                HStack(spacing: 5) {
                    Text(tr("勝負", "Hands")).font(Theme.label(11, .heavy)).foregroundStyle(Theme.creamSoft)
                    Pips(left: run.handsLeft, total: run.handsPerLake, color: Theme.lantern)
                }
                HStack(spacing: 5) {
                    Text(tr("投げ直し", "Recasts")).font(Theme.label(11, .heavy)).foregroundStyle(Theme.creamSoft)
                    Pips(left: run.redrawsLeft, total: run.redrawsPerHand, color: Theme.sparkle)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("勝負 残り %d、投げ直し 残り %d", "%d hands left, %d recasts left", run.handsLeft, run.redrawsLeft))
        }
    }
}

/// 湖の目標までの点（木の溝に、橙の光）
struct ProgressBar: View {
    var value: Int
    var target: Int

    var body: some View {
        HStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.plankDark)
                    Capsule().fill(LinearGradient(colors: [Theme.lantern, Theme.sun], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, geo.size.width * min(1, Double(value) / Double(max(1, target)))))
                }
            }
            .frame(height: 10)
            Text("\(value)/\(target)").font(Theme.digits(13)).foregroundStyle(Theme.cream)
                .contentTransition(.numericText())
                .lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("目標 %d 点のうち %d 点", "%2$d of %1$d points", target, value))
    }
}

// MARK: 湖

private struct LakeArea: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let animate = !(model.still || model.calm || model.reduceMotion || model.activeSheet != nil)
        GeometryReader { geo in
            ZStack(alignment: .top) {
                LakeScene(lake: model.run.lake, lastSpot: model.lastSpot, castCount: model.castCount,
                          floatStyle: model.pro ? model.floatStyle : 0, animate: animate)
                // 3 か所の札（タップで投げる）
                ForEach(Spot.allCases, id: \.self) { spot in
                    let c = LakeScene.center(spot)
                    Button { model.cast(spot) } label: {
                        Text(spot.name).font(Theme.label(13, .black)).foregroundStyle(Theme.cream)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .overlay(Capsule().stroke(model.run.phase == .casting ? Theme.sun.opacity(0.9) : Theme.creamSoft.opacity(0.3), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: geo.size.width * 0.31)
                    .position(x: geo.size.width * c.x, y: spot == .deep ? min(geo.size.height - 52, geo.size.height * c.y + 28) : geo.size.height - 20)
                    .disabled(model.run.phase != .casting || model.reveal != nil)
                    .accessibilityIdentifier("lake.\(spot)")
                }
                if let banner = model.banner {
                    Text(banner)
                        .font(Theme.label(14, .heavy)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(2).minimumScaleFactor(0.7)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(Theme.card))
                        .overlay(Capsule().stroke(Theme.cardEdge, lineWidth: 1))
                        .padding(.top, 10)
                        .padding(.horizontal, 12)
                        .allowsHitTesting(false)
                }
                if let reveal = model.reveal {
                    RevealCard(reveal: reveal)
                        .frame(maxHeight: .infinity, alignment: .center)
                        .allowsHitTesting(false)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusL).stroke(Theme.plankDark, lineWidth: 4))
        }
        .frame(minHeight: 140)
    }
}

/// 勝負の見せ方：役 → 大きさ → 倍率 → 点
private struct RevealCard: View {
    var reveal: Reveal

    var body: some View {
        let s = reveal.result.score
        VStack(spacing: 6) {
            Text(s.kind.name).font(Theme.title(30)).foregroundStyle(Theme.cream)
                .shadow(color: .black.opacity(0.6), radius: 0, x: 0, y: 2)
            HStack(spacing: 8) {
                chip("\(s.chips)", tr("大きさ", "Size"), Theme.catfishDrop, shown: reveal.stage >= 1)
                Text("×").font(Theme.title(22)).foregroundStyle(Theme.cream)
                chip(s.times > 1 ? "\(s.mult)×\(Lure.format(s.times))" : "\(s.mult)", tr("倍率", "Mult"), Theme.lantern, shown: reveal.stage >= 2)
            }
            if reveal.stage >= 3 {
                Text(trf("%d 点", "%d pts", s.points)).font(Theme.digits(36, .black)).foregroundStyle(Theme.sun)
                    .shadow(color: .black.opacity(0.6), radius: 0, x: 0, y: 2)
                    .transition(.scale.combined(with: .opacity))
            }
            if reveal.result.nearFlush {
                Text(tr("フラッシュまで、あと 1 匹だった…", "Just one fish short of a flush…"))
                    .font(Theme.label(13, .heavy)).foregroundStyle(Theme.cream)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM).fill(Color.black.opacity(0.62)))
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: reveal.stage)
        .accessibilityElement(children: .combine)
    }

    private func chip(_ value: String, _ label: String, _ color: Color, shown: Bool) -> some View {
        VStack(spacing: 0) {
            Text(shown ? value : "…").font(Theme.digits(26, .black)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.label(11, .heavy)).foregroundStyle(Theme.ink)
        }
        .frame(minWidth: 74, minHeight: 52)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(color))
        .scaleEffect(shown ? 1 : 0.85)
    }
}

// MARK: 手札

private struct HandRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let run = model.run
        // 勝負を見せている間は、勝負した 5 匹をそのまま見せる
        let shown: [Catch?] = model.reveal.map { r in r.result.hand.map { Optional($0) } } ?? run.slots
        HStack(spacing: 6) {
            ForEach(0..<Rules.handSize, id: \.self) { i in
                Button { model.toggle(i) } label: {
                    FishCard(item: i < shown.count ? shown[i] : nil, marked: model.reveal == nil && run.marked.contains(i),
                             glow: model.reveal != nil ? (i < shown.count && shown[i]?.isBoot == false && model.reveal!.result.score.kind != .high)
                                 : (run.phase == .deciding && highlight(i)),
                             fresh: model.reveal == nil && model.lastSlot == i && !model.still)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("main.fish\(i)")
                .accessibilityLabel(run.slots[i]?.name ?? tr("空き", "Empty"))
                .accessibilityValue(run.marked.contains(i) ? tr("逃がす", "Release") : "")
            }
        }
        .frame(maxHeight: 132)
        .animation(model.calm || model.still ? nil : .spring(response: 0.3, dampingFraction: 0.65), value: run.marked)
    }

    /// 役に入っている魚を光らせる（同じ大きさ・同じ種類 4 匹以上）
    private func highlight(_ i: Int) -> Bool {
        guard let c = model.run.slots[i], !c.isBoot else { return false }
        let hand = model.run.hand
        let sameSize = hand.filter { $0.size == c.size }.count
        let sameSuit = hand.filter { $0.suit == c.suit }.count
        let kind = model.run.preview.kind
        if kind == .flush || kind == .straightFlush || kind == .straight { return true }
        return sameSize >= 2 || sameSuit >= 4
    }
}

/// いまの役と点の見込み
private struct PreviewLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let run = model.run
        // 勝負を見せている間は、勝負した 5 匹の役と点
        let p = model.reveal?.result.score ?? run.preview
        HStack(spacing: 8) {
            if run.hand.isEmpty && model.reveal == nil {
                Text(tr("湖をタップして、5 匹釣ろう", "Tap the lake to catch 5 fish"))
                    .font(Theme.label(14, .heavy)).foregroundStyle(Theme.ink)
            } else {
                Text(p.kind.name).font(Theme.title(17)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                Text(p.times > 1 ? "\(p.chips) × \(p.mult) × \(Lure.format(p.times))" : "\(p.chips) × \(p.mult)")
                    .font(Theme.digits(15)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
                Text(trf("%d 点", "%d pts", p.points)).font(Theme.digits(18, .black)).foregroundStyle(Theme.lanternDeep)
                    .lineLimit(1).fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .woodCard(padding: 10)
        .accessibilityElement(children: .combine)
    }
}

// MARK: ルアー箱

private struct LureBox: View {
    @Environment(AppModel.self) private var model
    var vertical: Bool

    var body: some View {
        let lures = model.run.lures
        let fired = Set(model.reveal.flatMap { $0.stage >= 2 ? $0.result.score.fired : nil } ?? [])
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(tr("ルアー箱", "Tackle box")).font(Theme.label(12, .black)).foregroundStyle(Theme.cream)
                Spacer()
                Text("\(lures.count)/\(Rules.maxLures)").font(Theme.digits(12)).foregroundStyle(Theme.creamSoft)
            }
            if vertical {
                if lures.isEmpty {
                    Text(tr("湖を超えると、釣具屋で札がもらえる", "Clear a lake to pick a lure at the shop"))
                        .font(Theme.label(13, .semibold)).foregroundStyle(Theme.cream)
                }
                ForEach(lures) { l in
                    Button { model.tapLure(l.id) } label: { LureCard(lure: l, glow: fired.contains(l.id)) }
                        .buttonStyle(.plain)
                }
            } else {
                HStack(spacing: 5) {
                    ForEach(0..<Rules.maxLures, id: \.self) { i in
                        if i < lures.count {
                            Button { model.tapLure(lures[i].id) } label: {
                                LureCard(lure: lures[i], compact: true, glow: fired.contains(lures[i].id),
                                         selected: model.pendingOffer != nil)
                            }
                            .buttonStyle(.plain)
                        } else {
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Theme.creamSoft.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                                .frame(maxWidth: .infinity)
                                .frame(height: 64)
                        }
                    }
                }
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: Theme.radiusM).fill(Theme.tinDark.opacity(0.85)))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusM).stroke(Theme.tin, lineWidth: 1.5))
    }
}

// MARK: 釣具屋

private struct ShopPanel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "storefront.fill").foregroundStyle(Theme.lanternDeep)
                Text(tr("湖のほとりの釣具屋", "Lakeside tackle shop")).font(Theme.title(18)).foregroundStyle(Theme.ink)
            }
            Text(model.run.lureIDs.count >= Rules.maxLures
                 ? tr("ルアー箱がいっぱい。札を選んでから、入れ替える札をルアー箱でタップ", "Your box is full. Pick a lure, then tap one in your box to swap")
                 : trf("1 枚えらぼう。次は %@（目標 %d 点）", "Pick one. Next: %@ (target %d)", Lake(index: model.run.lakeIndex + 1).name, Lake(index: model.run.lakeIndex + 1).target))
                .font(Theme.label(13, .semibold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(model.run.offers.enumerated()), id: \.element.id) { i, l in
                Button { model.take(l.id) } label: { LureCard(lure: l, selected: model.pendingOffer == l.id) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("main.offer\(i)")
            }
        }
        .woodCard(padding: 12)
    }
}

// MARK: 役の表

struct HandTable: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("役と倍率", "Hands & mult")).font(Theme.title(16)).foregroundStyle(Theme.ink)
            ForEach(HandKind.allCases.reversed(), id: \.self) { k in
                HStack {
                    Image(systemName: model.save.handsMade.contains(k) ? "checkmark.seal.fill" : "seal")
                        .foregroundStyle(model.save.handsMade.contains(k) ? Theme.lanternDeep : Theme.inkSoft)
                    Text(k.name).font(Theme.label(13, .heavy)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    Text("×\(k.mult)").font(Theme.digits(14)).foregroundStyle(Theme.ink)
                }
            }
        }
        .woodCard(padding: 12)
    }
}

// MARK: 下

private struct BottomBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let run = model.run
        VStack(spacing: 8) {
            switch run.phase {
            case .casting:
                HStack(spacing: 8) {
                    ForEach(Spot.allCases, id: \.self) { spot in
                        Button { model.cast(spot) } label: {
                            VStack(spacing: 1) {
                                Text(spot.name).font(Theme.title(16)).lineLimit(1).minimumScaleFactor(0.6)
                                Text(spot.hint).font(Theme.label(10, .heavy)).lineLimit(1).minimumScaleFactor(0.5)
                            }
                        }
                        .buttonStyle(LanternButtonStyle(tint: tint(spot), deep: Theme.lanternDeep))
                        .disabled(model.reveal != nil)
                        .accessibilityIdentifier("main.cast.\(spot)")
                    }
                }
            case .deciding:
                HStack(spacing: 10) {
                    Button { model.redraw() } label: {
                        Text(run.marked.isEmpty ? trf("魚を選んで投げ直す（%d）", "Pick fish to recast (%d)", run.redrawsLeft)
                             : trf("%d 匹逃がして投げ直す", "Release %d & recast", run.marked.count))
                            .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChipButtonStyle(wide: true))
                    .frame(maxWidth: .infinity)
                    .disabled(!run.canRedraw || model.reveal != nil)
                    .accessibilityIdentifier("main.redraw")
                    Button { model.showdown() } label: { Text(tr("勝負！", "Show down!")).lineLimit(1) }
                        .buttonStyle(LanternButtonStyle())
                        .frame(maxWidth: .infinity)
                        .disabled(model.reveal != nil)
                        .accessibilityIdentifier("main.showdown")
                }
            case .shop:
                Button { model.skipShop() } label: { Text(tr("札をえらばずに次の湖へ", "Skip and go to the next lake")).lineLimit(1).minimumScaleFactor(0.7) }
                    .buttonStyle(ChipButtonStyle(wide: true))
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("main.skip")
            case .won, .lost:
                Button { model.activeSheet = .result } label: { Text(tr("結果を見る", "See results")) }
                    .buttonStyle(LanternButtonStyle())
                    .accessibilityIdentifier("main.result")
            }
        }
        .disabled(model.reveal != nil)
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(Theme.plankDark.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.plankLight).frame(height: 2) }
    }

    private func tint(_ spot: Spot) -> Color {
        switch spot {
        case .shallows: Color(hex: 0xF4C27A)
        case .pier: Theme.lantern
        case .deep: Color(hex: 0xE57A5A)
        }
    }
}
