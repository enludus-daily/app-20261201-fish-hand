import SwiftUI

/// はじめての案内（3 ページ）。絵は本物の湖と札
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let page = model.onboardingPage
        ZStack {
            PlankBackground().ignoresSafeArea()
            VStack(spacing: 14) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(i == page ? Theme.lantern : Theme.creamSoft.opacity(0.5)).frame(width: i == page ? 26 : 10, height: 10)
                    }
                }
                .padding(.top, 8)
                Picture(page: page)
                    .frame(maxHeight: 380)
                VStack(alignment: .leading, spacing: 8) {
                    Text(title(page)).font(Theme.title(24)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail(page)).font(Theme.label(16, .semibold)).foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .woodCard(padding: 18)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Group {
                if page < 2 {
                    Button { model.press(); model.onboardingPage += 1 } label: { Text(tr("つぎへ", "Next")) }
                        .accessibilityIdentifier("main.onboardNext")
                } else {
                    Button { model.press(); model.onboarded = true } label: { Text(tr("湖へ行く", "Head to the lake")) }
                        .accessibilityIdentifier("main.onboardStart")
                }
            }
            .buttonStyle(LanternButtonStyle())
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 8)
        }
        .animation(model.calm ? nil : .easeOut(duration: 0.25), value: page)
    }

    private func title(_ p: Int) -> String {
        switch p {
        case 0: tr("5 匹釣って、役を作る", "Catch 5 fish. Make a hand.")
        case 1: tr("どこに投げるかで、出る魚が変わる", "Where you cast decides what bites")
        default: tr("ルアーの札で、点が跳ねる", "Lures make scores soar")
        }
    }

    private func detail(_ p: Int) -> String {
        switch p {
        case 0: tr("魚の種類がマーク、大きさが数字。同じ大きさでペア、同じ種類 5 匹でフラッシュ。3 回の勝負の合計で、湖の目標の点を超えよう。",
                   "Kind is the suit, size is the rank. Same sizes make pairs, five of one kind make a flush. Beat each lake's target over 3 hands.")
        case 1: tr("浅瀬は小さい魚ばかり、深みは大物か長靴の賭け。いらない魚は逃がして、1 回に 2 回まで投げ直せる。",
                   "Shallows give small fry. Deep water is a gamble: trophy fish or old boots. Release fish and recast up to twice per hand.")
        default: tr("湖を超えたら、釣具屋で札を 1 枚。役に合う札を集めると、点が何倍にもなる。毎日ちがう湖が来る。",
                    "Clear a lake, then pick a lure at the shop. Lures that fit your hands multiply your score. New lakes every day.")
        }
    }
}

/// 案内の絵
private struct Picture: View {
    var page: Int

    var body: some View {
        ZStack(alignment: .bottom) {
            LakeScene(lake: Lake(index: [0, 3, 6][page]), lastSpot: page == 1 ? .deep : .pier, animate: false)
            Group {
                switch page {
                case 0:
                    cards([.fish(.trout, 7), .fish(.bass, 7), .fish(.catfish, 4), .fish(.carp, 7), .fish(.trout, 2)],
                          caption: tr("大きさ 7 が 3 匹 ─ スリーカード", "Three 7s — three of a kind"))
                case 1:
                    cards([.fish(.catfish, 9), .boot, .fish(.carp, 10), .fish(.catfish, 6), .boot],
                          caption: tr("深み：大物 2 割・長靴 3 割", "Deep: 20% trophies, 30% boots"))
                default:
                    HStack(spacing: 6) {
                        LureCard(lure: Lure.free[0], compact: true, glow: true)
                        LureCard(lure: Lure.free[14], compact: true, glow: true)
                        LureCard(lure: Lure.free[17], compact: true)
                    }
                    .frame(maxWidth: 300)
                    .padding(.bottom, 14)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusL).stroke(Theme.plankDark, lineWidth: 4))
        .accessibilityHidden(true)
    }

    private func cards(_ hand: [Catch], caption: String) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 5) {
                ForEach(0..<hand.count, id: \.self) { i in FishCard(item: hand[i], glow: page == 0 && hand[i].size == 7).frame(width: 56) }
            }
            Text(caption).font(Theme.label(13, .heavy)).foregroundStyle(Theme.ink)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(Theme.card))
        }
        .padding(.bottom, 12)
    }
}
