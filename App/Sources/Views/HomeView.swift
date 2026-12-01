import SwiftUI

/// ホーム：夕焼けの湖と見本の役、今日の湖の記録、役の図鑑と大物の記録。「今日の湖へ」は画面の下に固定
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            PlankBackground().ignoresSafeArea()
            if sizeClass == .regular {
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 12) {
                        Header()
                        Hero().frame(maxHeight: 560)
                        Spacer(minLength: 0)
                    }
                    ScrollView {
                        VStack(spacing: 12) {
                            TodayCard()
                            StatsCard()
                        }
                    }
                    .frame(width: 340)
                }
                .padding(16)
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        Header()
                        Hero().frame(height: 270)
                        TodayCard()
                        StatsCard()
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 14)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                Shortcuts()
                HStack(spacing: 8) {
                    if let current = model.save.current, !current.finished {
                        Button { model.resume() } label: {
                            Text(trf("つづき（湖 %d）", "Resume (lake %d)", current.lakeIndex + 1)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .buttonStyle(ChipButtonStyle(wide: true))
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("main.resume")
                    } else {
                        Button { model.startFree() } label: { Text(tr("自由に釣る", "Free play")).lineLimit(1).minimumScaleFactor(0.6) }
                            .buttonStyle(ChipButtonStyle(wide: true))
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("main.free")
                    }
                    Button { model.startDaily() } label: {
                        Text(model.playedToday ? tr("今日の湖をもう一度", "Today's lakes again") : tr("今日の湖へ", "Today's lakes"))
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .buttonStyle(LanternButtonStyle())
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("main.daily")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(Theme.plankDark.ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) { Rectangle().fill(Theme.plankLight).frame(height: 2) }
            // シートが出ている間は、下に隠れたボタンを読み上げ・UI テストの対象から外す
            .accessibilityHidden(model.activeSheet != nil)
        }
    }
}

private struct Header: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("ゆうやけ釣りポーカー", "Fish Hand")).font(Theme.title(26)).foregroundStyle(Theme.cream)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(model.now, format: .dateTime.month().day().weekday(.wide))
                    .font(Theme.label(14, .heavy)).foregroundStyle(Theme.creamSoft)
            }
            Spacer()
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.lanternDeep)
                    Text("\(model.save.streak)").font(Theme.digits(24)).foregroundStyle(Theme.ink)
                }
                Text(tr("日つづけて", "day streak")).font(Theme.label(11, .heavy)).foregroundStyle(Theme.inkSoft)
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: Theme.radiusM).fill(Theme.card))
            .accessibilityElement(children: .combine)
        }
    }
}

/// 夕焼けの湖と、見本の 5 匹（フラッシュ）
private struct Hero: View {
    @Environment(AppModel.self) private var model

    static let sample: [Catch] = [.fish(.carp, 3), .fish(.carp, 5), .fish(.carp, 6), .fish(.carp, 8), .fish(.carp, 9)]

    var body: some View {
        let score = Score.of(Hero.sample, lures: [])
        ZStack(alignment: .bottom) {
            LakeScene(lake: Lake(index: 0), lastSpot: .deep, floatStyle: model.pro ? model.floatStyle : 0,
                      animate: !(model.still || model.calm || model.reduceMotion || model.activeSheet != nil))
            VStack(spacing: 6) {
                HStack(spacing: -10) {
                    ForEach(0..<5, id: \.self) { i in
                        FishCard(item: Hero.sample[i])
                            .frame(width: 62)
                            .rotationEffect(.degrees(Double(i - 2) * 6))
                            .offset(y: abs(Double(i - 2)) * 5)
                    }
                }
                Text(trf("金のコイ 5 匹で %@ ─ %d × %d = %d 点", "5 gold carp: %@ — %d × %d = %d pts", score.kind.name, score.chips, score.mult, score.points))
                    .font(Theme.label(13, .heavy)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(Theme.card))
            }
            .padding(.bottom, 12)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusL).stroke(Theme.plankDark, lineWidth: 4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("夕焼けの湖。金のコイ 5 匹でフラッシュの見本", "A lake at sunset. Example: five gold carp make a flush"))
    }
}

/// 今日の湖（全員同じ魚）
private struct TodayCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(tr("今日の湖", "Today's lakes")).font(Theme.title(19)).foregroundStyle(Theme.ink)
                Spacer()
                Text(trf("湖 %d・目標 %d 点まで", "%d lakes · up to %d pts", Lake.freeCount, Lake.targets[Lake.freeCount - 1]))
                    .font(Theme.label(12, .heavy)).foregroundStyle(Theme.inkSoft)
            }
            if let rec = model.save.days[model.today] {
                HStack(spacing: 10) {
                    LakeDots(cleared: rec.lakes, total: Lake.freeCount)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(trf("%d 点", "%d pts", rec.score)).font(Theme.digits(18)).foregroundStyle(Theme.lanternDeep)
                        Text(rec.best.name).font(Theme.label(12, .heavy)).foregroundStyle(Theme.ink)
                    }
                }
                Text(rec.lakes >= Lake.freeCount ? tr("全部の湖を超えた！ 明日はちがう魚が来る", "All lakes cleared! New fish tomorrow")
                     : trf("湖 %d まで。もう一度で記録をのばせる", "Reached lake %d. Try again to beat it", rec.lakes + 1))
                    .font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
            } else {
                Text(tr("今日はだれでも同じ魚が出る。浅瀬・桟橋の下・深みに投げて 5 匹、役を作って 8 つの湖を超えよう。",
                        "Everyone gets the same fish today. Cast into the shallows, under the pier or deep water, make hands, and clear 8 lakes."))
                    .font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .woodCard()
    }
}

/// 超えた湖の数
struct LakeDots: View {
    var cleared: Int
    var total: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<total, id: \.self) { i in
                Image(systemName: i < cleared ? "flag.fill" : "flag")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(i < cleared ? Theme.lanternDeep : Theme.inkSoft)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("湖 %d / %d", "Lakes %d / %d", cleared, total))
    }
}

private struct StatsCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let s = model.save
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("役の図鑑", "Hand book")).font(Theme.title(19)).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(s.handsMade.count)/\(HandKind.allCases.count)").font(Theme.digits(16)).foregroundStyle(Theme.lanternDeep)
            }
            HStack(spacing: 4) {
                ForEach(HandKind.allCases, id: \.self) { k in
                    Image(systemName: s.handsMade.contains(k) ? "checkmark.seal.fill" : "seal")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(s.handsMade.contains(k) ? Theme.lanternDeep : Theme.cardEdge)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(trf("役 %d 種を作った", "%d hands made", s.handsMade.count))
            Text(tr("いちばんの大物", "Biggest catches")).font(Theme.label(14, .black)).foregroundStyle(Theme.ink)
            HStack(spacing: 6) {
                ForEach(Suit.allCases, id: \.self) { suit in
                    VStack(spacing: 2) {
                        FishGlyph(suit: suit).frame(height: 26).opacity(s.biggest[suit] == nil ? 0.3 : 1)
                        Text(s.biggest[suit].map { trf("%dcm", "%dcm", $0 * 6) } ?? "—")
                            .font(Theme.digits(13)).foregroundStyle(Theme.ink)
                        Text(suit.name).font(Theme.label(11, .heavy)).foregroundStyle(Theme.inkSoft)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.suitSoft(suit).opacity(0.6)))
                }
            }
            HStack(spacing: 8) {
                stat("\(s.bestLakes)", tr("自由の最高の湖", "Best free run"))
                stat("\(s.bestScore)", tr("1 回の最高点", "Best score"))
                stat("\(s.bestStreak)", tr("最長の連続", "Best streak"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .woodCard()
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.digits(20)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.label(11, .heavy)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct Shortcuts: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 8) {
            Button { model.press(); model.activeSheet = .book } label: {
                Label(tr("図鑑", "Book"), systemImage: "book.closed.fill").lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("main.book")
            Button { model.press(); model.activeSheet = .days } label: {
                Label(tr("過去の日", "Past days"), systemImage: "calendar").lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("main.days")
            Button { model.press(); model.activeSheet = .settings } label: {
                Label(tr("設定", "Settings"), systemImage: "gearshape.fill").lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("main.settings")
        }
        .buttonStyle(ChipButtonStyle(wide: true))
    }
}
