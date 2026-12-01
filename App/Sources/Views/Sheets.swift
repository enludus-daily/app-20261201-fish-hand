import StoreKit
import SwiftUI

struct SheetContent: View {
    let sheet: Sheet
    var body: some View {
        switch sheet {
        case .result: ResultSheet()
        case .book: BookSheet()
        case .days: DaysSheet()
        case .settings: SettingsSheet()
        case .paywall: PaywallSheet()
        case .howto: HowtoSheet()
        }
    }
}

/// シートの共通の枠（板の地・上に見出しと閉じる）
private struct SheetFrame<Content: View, Bottom: View>: View {
    @Environment(AppModel.self) private var model
    var title: String
    var closeID = "main.close"
    @ViewBuilder var content: Content
    @ViewBuilder var bottom: Bottom

    var body: some View {
        ZStack {
            PlankBackground().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    content
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                Text(title).font(Theme.title(22)).foregroundStyle(Theme.cream).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Button { model.press(); model.activeSheet = nil } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .heavy)).frame(width: 20)
                }
                .buttonStyle(ChipButtonStyle())
                .accessibilityLabel(tr("閉じる", "Close"))
                .accessibilityIdentifier(closeID)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)
            .background(Theme.plankDark.ignoresSafeArea(edges: .top))
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottom
        }
    }
}

extension SheetFrame where Bottom == EmptyView {
    init(title: String, closeID: String = "main.close", @ViewBuilder content: () -> Content) {
        self.title = title
        self.closeID = closeID
        self.content = content()
        self.bottom = EmptyView()
    }
}

// MARK: 結果

struct ResultSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let s = model.summary {
            SheetFrame(title: s.won ? tr("全部の湖を超えた！", "Every lake cleared!") : tr("今日の釣りはここまで", "That's it for today")) {
                VStack(spacing: 10) {
                    LakeDots(cleared: s.lakes, total: s.lakeCount)
                    Text(headline(s)).font(Theme.title(24)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                    HStack(spacing: 8) {
                        number("\(s.lakes)", tr("超えた湖", "Lakes"))
                        number("\(s.score)", tr("合計の点", "Points"))
                        number(s.kind.countsForStreak ? "\(s.streak)" : "—", tr("日つづけて", "day streak"))
                    }
                    Text(trf("いちばんの役：%@", "Best hand: %@", s.best.name)).font(Theme.label(15, .heavy)).foregroundStyle(Theme.lanternDeep)
                }
                .frame(maxWidth: .infinity)
                .woodCard()

                if !s.won {
                    Text(trf("%@ の目標まで、あと %d 点だった。", "You were %2$d points short at %1$@.", s.lastLake.name, s.missedBy))
                        .font(Theme.label(15, .heavy)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .woodCard()
                }
                Text(advice(s)).font(Theme.label(15, .semibold)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .woodCard()
                LakeLog(summary: s)
                if s.newBest && s.kind.countsForStreak {
                    Text(tr("連続の日数が、いちばん長くなった！", "Your longest streak yet!"))
                        .font(Theme.label(15, .heavy)).foregroundStyle(Theme.cream)
                        .frame(maxWidth: .infinity)
                }
            } bottom: {
                HStack(spacing: 10) {
                    Button { model.retry() } label: { Text(tr("もう一度", "Play again")).lineLimit(1).minimumScaleFactor(0.7) }
                        .buttonStyle(ChipButtonStyle(wide: true))
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("main.retry")
                    Button { model.activeSheet = nil; model.quit() } label: { Text(tr("ホームへ", "Home")).lineLimit(1) }
                        .buttonStyle(LanternButtonStyle())
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("main.home")
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .background(Theme.plankDark.ignoresSafeArea(edges: .bottom))
            }
        } else {
            SheetFrame(title: tr("結果", "Results")) {
                Text(tr("まだ結果がない。今日の湖で釣ってみよう", "No results yet. Try today's lakes")).font(Theme.label(16)).foregroundStyle(Theme.cream)
            }
        }
    }

    private func number(_ v: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(v).font(Theme.digits(24)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.label(12, .heavy)).foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }

    private func headline(_ s: RunSummary) -> String {
        if s.won { return tr("夕なぎの湾の向こうまで", "All the way past the bay") }
        switch s.lakes {
        case 0: return tr("最初の池で、日が沈んだ", "The sun set at the first pond")
        case 1...3: return tr("いい手ごたえ", "Nice bites")
        case 4...6: return tr("腕のいい釣り人", "A skilled angler")
        default: return tr("あと少しで湾だった！", "So close to the bay!")
        }
    }

    private func advice(_ s: RunSummary) -> String {
        switch s.lakes {
        case 0: return tr("同じ大きさをそろえるなら、桟橋の下。小さい魚を集めるなら浅瀬。いらない魚は逃がして投げ直そう。",
                          "For matching sizes, try under the pier. For small fry, the shallows. Release fish you don't need and recast.")
        case 1...3: return tr("札は役に合わせて選ぶと強い。フラッシュを狙うなら、その色のスピナーやワーム。",
                              "Pick lures that fit your hands. Going for flushes? Grab spinners or worms of that color.")
        default: return tr("後半の湖は倍率の掛け算が要る。フライの札（×2）を役と合わせよう。",
                           "Later lakes need multipliers. Pair fly lures (×2) with the hands you make.")
        }
    }
}

/// 湖ごとの点と目標
private struct LakeLog: View {
    var summary: RunSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("湖の記録", "Lake log")).font(Theme.title(17)).foregroundStyle(Theme.ink)
            ForEach(0..<min(summary.lakeCount, max(summary.lakeScores.count, 1)), id: \.self) { i in
                let lake = Lake(index: i)
                let score = i < summary.lakeScores.count ? summary.lakeScores[i] : 0
                let cleared = score >= lake.target
                HStack(spacing: 8) {
                    Image(systemName: cleared ? "flag.fill" : "xmark.circle.fill")
                        .foregroundStyle(cleared ? Theme.lanternDeep : Theme.mark)
                    Text(lake.name).font(Theme.label(14, .heavy)).foregroundStyle(Theme.ink).lineLimit(1)
                    Spacer()
                    Text("\(score)").font(Theme.digits(15)).foregroundStyle(Theme.ink)
                    Text("/ \(lake.target)").font(Theme.digits(12, .bold)).foregroundStyle(Theme.inkSoft)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .woodCard()
    }
}

// MARK: 図鑑

struct BookSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let s = model.save
        SheetFrame(title: tr("図鑑", "Book")) {
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("役", "Hands")).font(Theme.title(18)).foregroundStyle(Theme.ink)
                ForEach(HandKind.allCases.reversed(), id: \.self) { k in
                    HStack(spacing: 8) {
                        Image(systemName: s.handsMade.contains(k) ? "checkmark.seal.fill" : "seal")
                            .foregroundStyle(s.handsMade.contains(k) ? Theme.lanternDeep : Theme.inkSoft)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(k.name).font(Theme.label(14, .heavy)).foregroundStyle(Theme.ink)
                            Text(k.rule).font(Theme.label(12, .semibold)).foregroundStyle(Theme.inkSoft)
                        }
                        Spacer()
                        Text("×\(k.mult)").font(Theme.digits(16)).foregroundStyle(Theme.ink)
                    }
                }
            }
            .woodCard()
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("魚", "Fish")).font(Theme.title(18)).foregroundStyle(Theme.ink)
                ForEach(Suit.allCases, id: \.self) { suit in
                    HStack(spacing: 10) {
                        FishGlyph(suit: suit).frame(width: 64, height: 36)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(trf("%@（%@）", "%@ (%@)", suit.name, suit.colorName)).font(Theme.label(15, .heavy)).foregroundStyle(Theme.ink)
                            Text(where_(suit)).font(Theme.label(12, .semibold)).foregroundStyle(Theme.inkSoft)
                        }
                        Spacer()
                        Text(s.biggest[suit].map { trf("最大 %dcm", "Max %dcm", $0 * 6) } ?? tr("まだ", "Not yet"))
                            .font(Theme.digits(14)).foregroundStyle(Theme.ink)
                    }
                }
                Text(trf("釣った魚 %d 匹・長靴 %d 足", "%d fish caught · %d boots", s.fishTotal, s.bootsTotal))
                    .font(Theme.label(13, .heavy)).foregroundStyle(Theme.ink)
            }
            .woodCard()
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(tr("ルアー札", "Lures")).font(Theme.title(18)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(s.luresSeen.count)/\(model.pro ? Lure.all.count : Lure.free.count)").font(Theme.digits(15)).foregroundStyle(Theme.lanternDeep)
                }
                ForEach(model.pro ? Lure.all : Lure.free) { l in
                    if s.luresSeen.contains(l.id) {
                        LureCard(lure: l)
                    } else {
                        HStack {
                            Image(systemName: "questionmark.square.dashed").foregroundStyle(Theme.inkSoft)
                            Text(tr("まだ手にしていない札", "Not found yet")).font(Theme.label(13, .semibold)).foregroundStyle(Theme.inkSoft)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .woodCard()
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("湖", "Lakes")).font(Theme.title(18)).foregroundStyle(Theme.ink)
                ForEach(Lake.all) { lake in
                    HStack {
                        Text("\(lake.index + 1)").font(Theme.digits(14)).foregroundStyle(Theme.ink).frame(width: 24)
                        Text(lake.name).font(Theme.label(14, .heavy)).foregroundStyle(Theme.ink)
                        if lake.isPro {
                            Text("PRO").font(Theme.label(9, .black)).foregroundStyle(Theme.cream)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Capsule().fill(Color(hex: 0x6B3FA0)))
                        }
                        Spacer()
                        Text(trf("%d 点", "%d pts", lake.target)).font(Theme.digits(14)).foregroundStyle(Theme.ink)
                    }
                }
            }
            .woodCard()
        }
    }

    private func where_(_ s: Suit) -> String {
        switch s {
        case .trout, .bass: tr("浅瀬に多い", "Common in the shallows")
        case .catfish, .carp: tr("深みに多い", "Common in deep water")
        }
    }
}

// MARK: 過去の日

struct DaysSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SheetFrame(title: tr("過去の日", "Past days")) {
            Text(model.pro ? tr("過去 30 日の湖を、もう一度釣れる。", "Replay the lakes of the last 30 days.")
                 : tr("遊んだ日の記録。過去の湖のやり直しは Pro。", "Your past days. Replaying old lakes is Pro."))
                .font(Theme.label(14, .semibold)).foregroundStyle(Theme.cream)
            VStack(spacing: 8) {
                ForEach(1...30, id: \.self) { back in
                    let day = Days.offset(model.now, days: -back, calendar: model.calendar)
                    let rec = model.save.days[day]
                    Button { model.startPast(day) } label: {
                        HStack(spacing: 10) {
                            Text(Days.short(day)).font(Theme.digits(16)).foregroundStyle(Theme.ink).frame(width: 54, alignment: .leading)
                            if let rec {
                                LakeDots(cleared: rec.lakes, total: Lake.freeCount)
                                Spacer()
                                Text("\(rec.score)").font(Theme.digits(14)).foregroundStyle(Theme.ink)
                            } else {
                                Text(tr("釣っていない", "Not played")).font(Theme.label(13, .heavy)).foregroundStyle(Theme.inkSoft)
                                Spacer()
                            }
                            Image(systemName: model.pro ? "arrow.counterclockwise" : "lock.fill").font(.system(size: 13, weight: .heavy)).foregroundStyle(Theme.lanternDeep)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 46)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: 設定

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        SheetFrame(title: tr("設定", "Settings")) {
            group(tr("音と振動", "Sound & haptics")) {
                Toggle(tr("効果音", "Sound effects"), isOn: $model.soundOn)
                Toggle(tr("振動", "Haptics"), isOn: $model.hapticsOn)
            }
            group(tr("Pro", "Pro")) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("浮きの色", "Float color")).font(Theme.label(15))
                    Picker(tr("浮きの色", "Float color"), selection: $model.floatStyle) {
                        Text(tr("赤白", "Classic")).tag(0)
                        Text(tr("夜光", "Glow")).tag(1)
                        Text(tr("金", "Gold")).tag(2)
                        Text(tr("桜", "Blossom")).tag(3)
                    }
                    .pickerStyle(.segmented)
                    .disabled(!model.pro)
                }
                Button { model.startPractice() } label: { Text(tr("目標なしの練習（湖 16・札 60）", "Practice, no targets (16 lakes, 60 lures)")).font(Theme.label(15)) }
                    .disabled(!model.pro)
                if !model.pro {
                    Button { model.press(); model.activeSheet = .paywall } label: { Text(tr("Pro を見る", "See Pro")) }
                        .buttonStyle(LanternButtonStyle())
                        .accessibilityIdentifier("settings.pro")
                }
                Button { Task { await model.purchases.restore(); model.syncPro() } } label: {
                    Text(tr("購入を復元", "Restore purchases")).font(Theme.label(15))
                }
            }
            group(tr("このアプリ", "About")) {
                Button { model.press(); model.activeSheet = .howto } label: { Text(tr("遊び方", "How to play")).font(Theme.label(15)) }
                Link(tr("プライバシーポリシー", "Privacy policy"), destination: URL(string: "https://github.com/enludus-daily/app-20261201-fish-hand/blob/main/PRIVACY.md")!)
                    .font(Theme.label(15))
                Text(tr("データはこの端末の中だけ。集めない・送らない。", "Your data stays on this device. Nothing is collected or sent."))
                    .font(Theme.label(13, .semibold)).foregroundStyle(Theme.ink)
            }
        }
        .tint(Theme.lanternDeep)
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(Theme.title(17)).foregroundStyle(Theme.ink)
            content()
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .woodCard()
    }
}

// MARK: 遊び方

struct HowtoSheet: View {
    var body: some View {
        SheetFrame(title: tr("遊び方", "How to play")) {
            ForEach(Spot.allCases, id: \.self) { spot in
                VStack(alignment: .leading, spacing: 3) {
                    Text(spot.name).font(Theme.label(16, .heavy)).foregroundStyle(Theme.ink)
                    Text(spot.hint).font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .woodCard(padding: 12)
            }
            Text(tr("点 ＝（魚の大きさの合計 ＋ 札の足し）×（役の倍率 ＋ 札の足し）× 札の掛け算。長靴は 0 で、フラッシュとストレートの邪魔になる。",
                    "Points = (total size + lure bonus) × (hand mult + lure bonus) × lure multipliers. Boots count as 0 and break flushes and straights."))
                .font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .woodCard(padding: 12)
            Text(tr("1 つの湖で勝負は 3 回、1 回の勝負で投げ直しは 2 回。3 回の合計が目標を超えたら次の湖へ。超えられなかったら、その日はおしまい。",
                    "Each lake gives you 3 hands and 2 recasts per hand. Beat the target with the 3-hand total to move on. Miss it and the day is over."))
                .font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .woodCard(padding: 12)
            HandTable()
            Text(tr("ルアーの札：スピナー＝その色 1 匹ごとに倍率、ワーム＝その色 1 匹ごとに大きさ、ジグ＝役で倍率、フライ＝役で掛け算、ランタン・目印＝釣れる魚が変わる。ルアー箱は 5 枚まで。",
                    "Lures: spinners add mult per fish of a color, worms add size, jigs add mult for a hand, flies multiply for a hand, lanterns and markers change what bites. Your box holds 5."))
                .font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .woodCard(padding: 12)
        }
    }
}

// MARK: Pro

struct PaywallSheet: View {
    @Environment(AppModel.self) private var model
    @State private var buying = false
    @State private var message: String?

    var body: some View {
        SheetFrame(title: tr("釣りポーカー Pro", "Fish Hand Pro")) {
            Text(tr("一度の購入で、ずっと。今日の湖は無料のまま。", "One purchase, forever. Today's lakes stay free."))
                .font(Theme.label(15, .semibold)).foregroundStyle(Theme.cream)
            ZStack(alignment: .bottom) {
                LakeScene(lake: Lake(index: 11), lastSpot: .pier, floatStyle: 1, animate: false)
                HStack(spacing: 6) {
                    ForEach([Lure.pro[2], Lure.pro[12], Lure.pro[16]]) { l in LureCard(lure: l, compact: true, glow: true) }
                }
                .padding(10)
            }
            .frame(height: 190)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusM))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusM).stroke(Theme.plankDark, lineWidth: 3))
            .accessibilityHidden(true)
            perk("map.fill", tr("湖 16（9〜16 は夜の湖）", "16 lakes (9–16 are night lakes)"),
                 tr("自由に釣るで、湖 8 の先へ。目標は 32,000 点まで", "Go past lake 8 in free play. Targets up to 32,000"))
            perk("rectangle.stack.fill", tr("ルアー札 60 枚（＋30）", "60 lures (+30)"),
                 tr("ミノー（種類ごとに ×1.25）・銀のスプーン・幸運の長靴など", "Minnows (×1.25 per kind), Silver Spoon, Lucky Boot and more"))
            perk("calendar", tr("過去 30 日の湖をやり直す", "Replay the last 30 days"),
                 tr("連続が切れた日も、全部の湖を超えに行ける", "Go back and clear the days you missed"))
            perk("target", tr("目標なしの練習", "Practice without targets"), tr("札の組み合わせを、気楽に試せる", "Try lure combos with no pressure"))
            perk("circle.lefthalf.filled", tr("浮きの色 3 種", "3 float colors"), tr("夜光・金・桜", "Glow, gold, blossom"))
        } bottom: {
            VStack(spacing: 8) {
                if let product = model.purchases.products.first {
                    Button {
                        buying = true
                        Task {
                            let outcome = await model.purchases.purchase(product)
                            model.syncPro()
                            buying = false
                            switch outcome {
                            case .purchased: model.activeSheet = nil
                            case .failed: message = tr("購入できませんでした。時間をおいて試してください。", "The purchase didn't go through. Please try again later.")
                            case .pending: message = tr("承認を待っています。", "Waiting for approval.")
                            case .cancelled: break
                            }
                        }
                    } label: {
                        Text(trf("%@ で Pro にする", "Get Pro for %@", product.displayPrice))
                    }
                    .buttonStyle(LanternButtonStyle())
                    .disabled(buying || model.pro)
                    .accessibilityIdentifier("paywall.buy")
                } else {
                    Text(model.purchases.loadState == .loading ? tr("読み込み中…", "Loading…")
                         : tr("いまは購入できません。通信を確かめて、あとでもう一度開いてください。", "Purchases aren't available right now. Check your connection and try again later."))
                        .font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
                }
                if model.pro {
                    Text(tr("Pro を使っています。ありがとう！", "You have Pro. Thank you!")).font(Theme.label(15, .heavy)).foregroundStyle(Theme.good)
                }
                if let message {
                    Text(message).font(Theme.label(14, .semibold)).foregroundStyle(Theme.bad)
                }
                Button {
                    Task { await model.purchases.restore(); model.syncPro() }
                } label: {
                    Text(tr("購入を復元", "Restore purchases")).font(Theme.label(15, .heavy))
                }
                .foregroundStyle(Theme.cream)
                .frame(minHeight: 36)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(Theme.plankDark.ignoresSafeArea(edges: .bottom))
        }
        .task { if model.purchases.products.isEmpty { await model.purchases.load(); model.syncPro() } }
    }

    private func perk(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.lanternDeep).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.label(16, .heavy)).foregroundStyle(Theme.ink)
                Text(detail).font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .woodCard(padding: 12)
    }
}
