import Foundation
import Observation
import SwiftUI

enum Screen: Equatable { case home, play }

enum Sheet: String, Identifiable {
    case result, book, days, settings, paywall, howto
    var id: String { rawValue }
}

/// 勝負の見せ方の段階（大きさ → 倍率 → 点）
struct Reveal: Equatable {
    var result: HandResult
    var stage = 0
}

/// 遊び終わりのまとめ
struct RunSummary: Equatable {
    var kind: RunKind
    var lakes: Int
    var lakeCount: Int
    var score: Int
    var best: HandKind
    var won: Bool
    var streak: Int
    var newBest: Bool
    var lastLake: Lake
    var missedBy: Int
    var lakeScores: [Int] = []
}

@MainActor
@Observable
final class AppModel {
    // 保存
    var save: SaveData
    private let persists: Bool
    var onboarded: Bool { didSet { if persists { UserDefaults.standard.set(onboarded, forKey: "onboarded") } } }
    var soundOn: Bool { didSet { if persists { UserDefaults.standard.set(soundOn, forKey: "soundOn") } } }
    var hapticsOn: Bool { didSet { if persists { UserDefaults.standard.set(hapticsOn, forKey: "hapticsOn") } } }
    /// 浮きの色（Pro）：0 赤白・1 夜光・2 金・3 桜
    var floatStyle: Int { didSet { if persists { UserDefaults.standard.set(floatStyle, forKey: "floatStyle") } } }
    var lastPaywallDay: String? { didSet { if persists { UserDefaults.standard.set(lastPaywallDay, forKey: "lastPaywallDay") } } }

    // 画面
    var screen: Screen = .home
    var activeSheet: Sheet?
    var onboardingPage = 0
    /// 撮影中（動きを止める）
    var still = false
    /// UI テスト：動きを止め、待ちを短くする
    var calm = false
    var reduceMotion = false
    var now: Date
    let calendar = Calendar.current

    // 課金
    let purchases: PurchaseStore
    var isPro = false
    var forcePro = false

    // 遊び
    var run = RunState(kind: .free, seed: 1)
    var reveal: Reveal?
    var summary: RunSummary?
    var banner: String?
    /// 最後に投げた場所と、釣れた枠（水しぶき・札の出方）
    var lastSpot: Spot?
    var lastSlot: Int?
    var castCount = 0
    /// 釣具屋：5 枚持っているときに選んだ札
    var pendingOffer: String?
    @ObservationIgnored private var revealTask: Task<Void, Never>?

    // 手応え（振動のきっかけ）
    var pressTick = 0
    var castTick = 0
    var bigTick = 0
    var bootTick = 0
    var markTick = 0
    var scoreTick = 0
    var clearTick = 0
    var loseTick = 0

    init(persists: Bool = true, now: Date = Date()) {
        self.persists = persists
        self.now = now
        let d = UserDefaults.standard
        if persists {
            save = SaveData.load()
            onboarded = d.bool(forKey: "onboarded")
            soundOn = d.object(forKey: "soundOn") as? Bool ?? true
            hapticsOn = d.object(forKey: "hapticsOn") as? Bool ?? true
            floatStyle = d.integer(forKey: "floatStyle")
            lastPaywallDay = d.string(forKey: "lastPaywallDay")
        } else {
            save = SaveData()
            onboarded = false
            soundOn = true
            hapticsOn = true
            floatStyle = 0
            lastPaywallDay = nil
        }
        let bundle = Bundle.main.bundleIdentifier ?? "com.enludus.daily.024"
        let pro = ProductID.pro(bundleID: bundle)
        purchases = PurchaseStore(productIDs: [pro], proProductIDs: [pro])
        save.refreshStreak(today: today, yesterday: yesterday)
    }

    // MARK: 日付

    var today: String { Days.key(now, calendar: calendar) }
    var yesterday: String { Days.offset(now, days: -1, calendar: calendar) }
    var playedToday: Bool { save.days[today] != nil }

    var pro: Bool { isPro || forcePro }

    func syncPro() { isPro = purchases.entitlements.isPro }

    // MARK: 始める

    func startDaily() {
        press()
        begin(RunState(kind: .daily(today), seed: Days.seed(today)))
    }

    func startFree() {
        press()
        let seed = UInt64(Date().timeIntervalSince1970 * 1000) & 0xFFFF_FFFF
        begin(RunState(kind: .free, seed: seed, lakeCount: pro ? Lake.count : Lake.freeCount, proPool: pro))
    }

    func startPractice() {
        guard pro else { activeSheet = .paywall; return }
        press()
        activeSheet = nil
        let seed = UInt64(Date().timeIntervalSince1970 * 1000) & 0xFFFF_FFFF
        begin(RunState(kind: .practice, seed: seed, lakeCount: Lake.count, proPool: true))
    }

    func startPast(_ day: String) {
        guard pro else { activeSheet = .paywall; return }
        press()
        activeSheet = nil
        begin(RunState(kind: .past(day), seed: Days.seed(day)))
    }

    func resume() {
        guard let r = save.current, !r.finished else { return }
        press()
        begin(r)
    }

    func begin(_ state: RunState) {
        revealTask?.cancel()
        run = state
        reveal = nil
        summary = nil
        pendingOffer = nil
        lastSpot = nil
        lastSlot = nil
        banner = save.tutorialDone ? nil : tr("湖の 3 か所のどこかをタップして投げよう", "Tap one of the three spots to cast")
        screen = .play
    }

    func quit() {
        press()
        revealTask?.cancel()
        reveal = nil
        screen = .home
    }

    // MARK: 釣る

    func cast(_ spot: Spot) {
        guard reveal == nil, run.phase == .casting else {
            if run.phase == .deciding { banner = tr("5 匹そろった。捨てる魚を選ぶか、勝負", "Hand is full. Pick fish to release, or show down") }
            return
        }
        guard let i = run.cast(spot), let c = run.slots[i] else { return }
        lastSpot = spot
        lastSlot = i
        castCount += 1
        castTick += 1
        if c.isBoot {
            bootTick += 1
            play(.boot)
            banner = tr("長靴だ…（捨てて投げ直せる）", "An old boot… (you can recast)")
        } else if c.isBig {
            bigTick += 1
            play(.big)
            banner = trf("大物！ %@ %dcm", "Big one! %@ %dcm", c.suit?.name ?? "", c.centimeters)
        } else {
            play(.splash)
            banner = nil
        }
        if run.phase == .deciding {
            banner = hint()
        }
    }

    /// 5 匹そろったときのひとこと
    func hint() -> String {
        let p = run.preview
        if HandKind.nearFlush(run.hand) && run.redrawsLeft > 0 {
            return tr("フラッシュまで、あと 1 匹！", "One fish away from a flush!")
        }
        if run.redrawsLeft == 0 { return trf("%@ ─ 勝負しよう", "%@ — time to show down", p.kind.name) }
        return trf("いまは %@。捨てる魚をタップして投げ直せる", "%@ now. Tap fish to release and recast", p.kind.name)
    }

    func toggle(_ i: Int) {
        guard reveal == nil, run.phase == .deciding, run.slots.indices.contains(i), run.slots[i] != nil else { return }
        if run.redrawsLeft == 0 {
            banner = tr("投げ直しはもう使い切った", "No recasts left")
            play(.nope)
            return
        }
        run.toggle(i)
        markTick += 1
        play(.tap)
    }

    func redraw() {
        guard run.canRedraw else { return }
        press()
        let n = run.marked.count
        run.redraw()
        banner = trf("%d 匹を逃がした。投げ直そう", "Released %d. Cast again", n)
    }

    func showdown() {
        guard reveal == nil, run.phase == .deciding else { return }
        press()
        save.tutorialDone = true
        guard let result = run.showdown() else { return }
        save.note(result)
        reveal = Reveal(result: result)
        banner = nil
        if calm || still {
            reveal?.stage = 3
            scoreTick += 1
            revealTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(self?.still == true ? 0 : 300))
                self?.afterReveal()
            }
            return
        }
        revealTask = Task { [weak self] in
            for s in 1...3 {
                try? await Task.sleep(for: .milliseconds(s == 1 ? 250 : 520))
                guard let self, !Task.isCancelled else { return }
                self.reveal?.stage = s
                self.scoreTick += 1
                let cue: SoundBox.Cue = s < 3 ? .tick : (result.score.points >= 100 ? .bigScore : .score)
                self.play(cue)
            }
            try? await Task.sleep(for: .milliseconds(900))
            self?.afterReveal()
        }
    }

    /// 勝負を見せ終わった：湖を超えた・終わった・次の勝負へ
    func afterReveal() {
        guard reveal != nil else { return }
        if !still { reveal = nil }
        switch run.phase {
        case .shop:
            clearTick += 1
            play(.clear)
            banner = trf("%@ を超えた！ 釣具屋で札を 1 枚", "%@ cleared! Pick a lure", Lake(index: run.lakeIndex).name)
            storeProgress()
        case .won, .lost:
            finishRun()
        default:
            storeProgress()
        }
    }

    /// 勝負の終わりに保存する（途中の遊びも）
    private func storeProgress() {
        save.current = run.finished ? nil : run
        for id in run.lureIDs { save.luresSeen.insert(id) }
        if persists { save.store() }
    }

    func finishRun() {
        revealTask?.cancel()
        let lakes = run.lakesCleared
        var streak = save.streak, newBest = false
        switch run.kind {
        case .daily(let day):
            let r = save.recordDaily(day: day, yesterday: yesterday, record: DayRecord(lakes: lakes, score: run.totalScore, best: run.bestHand))
            streak = r.streak
            newBest = r.newBest
        case .free:
            save.bestLakes = max(save.bestLakes, lakes)
        case .past, .practice:
            break
        }
        save.bestScore = max(save.bestScore, run.totalScore)
        save.playedTotal += 1
        for id in run.lureIDs { save.luresSeen.insert(id) }
        save.current = nil
        if persists { save.store() }
        let won = run.phase == .won
        summary = RunSummary(kind: run.kind, lakes: lakes, lakeCount: run.lakeCount, score: run.totalScore, best: run.bestHand,
                             won: won, streak: streak, newBest: newBest, lastLake: run.lake, missedBy: max(0, run.lake.target - run.lakeScore),
                             lakeScores: run.lakeScores)
        if won { clearTick += 1; play(.fanfare) } else { loseTick += 1; play(.lose) }
        activeSheet = .result
    }

    /// 結果を閉じたとき：湖を 3 つ以上超えた日だけ Pro を見せる（同じ日に 2 回出さない）
    func resultClosed() {
        guard let s = summary, s.lakes >= 3, !pro, lastPaywallDay != today, !still, !calm else { return }
        lastPaywallDay = today
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            self.activeSheet = .paywall
        }
    }

    // MARK: 釣具屋

    func take(_ id: String) {
        guard run.phase == .shop else { return }
        press()
        if run.lureIDs.count >= Rules.maxLures {
            pendingOffer = pendingOffer == id ? nil : id
            banner = pendingOffer == nil ? nil : tr("入れ替える札を、ルアー箱からタップ", "Tap a lure in your box to swap out")
            return
        }
        run.take(id)
        afterShop()
    }

    /// ルアー箱の札をタップ：入れ替え
    func tapLure(_ id: String) {
        guard run.phase == .shop, let offer = pendingOffer else {
            if let l = Lure.find(id) { press(); banner = "\(l.name)：\(l.detail)" }
            return
        }
        press()
        run.take(offer, replacing: id)
        afterShop()
    }

    func skipShop() {
        press()
        run.skipShop()
        afterShop()
    }

    private func afterShop() {
        pendingOffer = nil
        play(.reel)
        banner = trf("つぎは %@（目標 %d 点）", "Next: %@ (target %d)", run.lake.name, run.lake.target)
        storeProgress()
    }

    func retry() {
        press()
        activeSheet = nil
        switch run.kind {
        case .daily(let d): begin(RunState(kind: .daily(d), seed: Days.seed(d)))
        case .past(let d): begin(RunState(kind: .past(d), seed: Days.seed(d)))
        case .free: startFree()
        case .practice: startPractice()
        }
    }

    // MARK: 手応え

    func press() { pressTick += 1; play(.tap) }

    func play(_ cue: SoundBox.Cue) {
        guard !still, !calm else { return }
        SoundBox.shared.play(cue, on: soundOn)
    }
}
