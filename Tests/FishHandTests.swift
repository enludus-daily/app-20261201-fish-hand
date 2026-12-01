import Foundation
import Testing
@testable import FishHand

/// 役の判定と点の計算
struct HandTests {
    func f(_ s: Suit, _ n: Int) -> Catch { .fish(s, n) }

    @Test func everyHandKind() {
        #expect(HandKind.evaluate([f(.trout, 1), f(.bass, 3), f(.carp, 5), f(.catfish, 7), f(.trout, 9)]) == .high)
        #expect(HandKind.evaluate([f(.trout, 4), f(.bass, 4), f(.carp, 5), f(.catfish, 7), f(.trout, 9)]) == .pair)
        #expect(HandKind.evaluate([f(.trout, 4), f(.bass, 4), f(.carp, 7), f(.catfish, 7), f(.trout, 9)]) == .twoPair)
        #expect(HandKind.evaluate([f(.trout, 4), f(.bass, 4), f(.carp, 4), f(.catfish, 7), f(.trout, 9)]) == .three)
        #expect(HandKind.evaluate([f(.trout, 3), f(.bass, 4), f(.carp, 5), f(.catfish, 6), f(.trout, 7)]) == .straight)
        #expect(HandKind.evaluate([f(.carp, 1), f(.carp, 4), f(.carp, 5), f(.carp, 8), f(.carp, 9)]) == .flush)
        #expect(HandKind.evaluate([f(.trout, 4), f(.bass, 4), f(.carp, 4), f(.catfish, 7), f(.trout, 7)]) == .fullHouse)
        #expect(HandKind.evaluate([f(.trout, 4), f(.bass, 4), f(.carp, 4), f(.catfish, 4), f(.trout, 7)]) == .four)
        #expect(HandKind.evaluate([f(.bass, 2), f(.bass, 3), f(.bass, 4), f(.bass, 5), f(.bass, 6)]) == .straightFlush)
        #expect(HandKind.evaluate([f(.trout, 6), f(.bass, 6), f(.carp, 6), f(.catfish, 6), f(.trout, 6)]) == .five)
    }

    @Test func bootsBreakFlushesAndStraights() {
        #expect(HandKind.evaluate([f(.carp, 1), f(.carp, 4), f(.carp, 5), f(.carp, 8), .boot]) == .high)
        #expect(HandKind.evaluate([f(.trout, 3), f(.bass, 4), f(.carp, 5), f(.catfish, 6), .boot]) == .high)
        #expect(HandKind.evaluate([f(.trout, 3), f(.bass, 3), .boot, .boot, .boot]) == .pair)
    }

    @Test func nearFlushIsFourOfOneKindWithoutFlush() {
        #expect(HandKind.nearFlush([f(.carp, 1), f(.carp, 4), f(.carp, 5), f(.carp, 8), f(.trout, 2)]))
        #expect(!HandKind.nearFlush([f(.carp, 1), f(.carp, 4), f(.carp, 5), f(.carp, 8), f(.carp, 2)]))
        #expect(!HandKind.nearFlush([f(.carp, 1), f(.carp, 4), f(.carp, 5), f(.bass, 8), f(.trout, 2)]))
    }

    @Test func scoreIsSizeTimesMult() {
        let hand = [f(.carp, 3), f(.carp, 5), f(.carp, 6), f(.carp, 8), f(.carp, 9)]
        let plain = Score.of(hand, lures: [])
        #expect(plain.chips == 31)
        #expect(plain.mult == 5)
        #expect(plain.points == 155)
        // 金のスピナー：コイ 1 匹ごとに倍率 +2
        let spun = Score.of(hand, lures: [Lure.find("spin.gold")!])
        #expect(spun.mult == 15)
        #expect(spun.points == 465)
        #expect(spun.fired == ["spin.gold"])
        // 虹色のフライ：フラッシュで ×2
        let fly = Score.of(hand, lures: [Lure.find("spin.gold")!, Lure.find("fly.flush")!])
        #expect(fly.points == 930)
    }

    @Test func pairLuresWorkInBiggerHands() {
        let full = [f(.trout, 4), f(.bass, 4), f(.carp, 4), f(.catfish, 7), f(.trout, 7)]
        let s = Score.of(full, lures: [Lure.find("jig.pair")!])
        #expect(s.kind == .fullHouse)
        #expect(s.mult == 7 + 4)
        // ばらばら専用の札は、役があると効かない
        #expect(Score.of(full, lures: [Lure.find("jig.high")!]).fired.isEmpty)
    }

    @Test func lureCatalogHasThirtyFreeAndThirtyPro() {
        #expect(Lure.free.count == 30)
        #expect(Lure.pro.count == 30)
        #expect(Set(Lure.all.map(\.id)).count == 60)
        #expect(Lure.free.allSatisfy { !$0.isPro })
        #expect(Lure.pro.allSatisfy { $0.isPro })
    }
}

/// 投げる場所の出方（怖い：深みは大物か長靴）
struct SpotTests {
    func rates(_ spot: Spot, lures: [Lure] = []) -> (boot: Double, big: Double, small: Double) {
        var rng = SeededRandom(seed: 5)
        let n = 20_000
        var boot = 0, big = 0, small = 0
        let set = LureSet(lures)
        for _ in 0..<n {
            let c = Rules.draw(spot, rng: &rng, lures: set, previous: nil)
            if c.isBoot { boot += 1 }
            if c.isBig { big += 1 }
            if !c.isBoot && c.size <= 5 { small += 1 }
        }
        return (Double(boot) / Double(n), Double(big) / Double(n), Double(small) / Double(n))
    }

    @Test func deepWaterIsBootsOrTrophies() {
        let r = rates(.deep)
        #expect(abs(r.boot - 0.30) < 0.015, "深みの長靴は 3 割: \(r.boot)")
        #expect(abs(r.big - 0.20) < 0.015, "深みの大物は 2 割: \(r.big)")
    }

    @Test func shallowsAreSafeAndSmall() {
        let r = rates(.shallows)
        #expect(r.boot == 0)
        #expect(r.big == 0)
        #expect(r.small == 1)
    }

    @Test func pierIsInBetween() {
        let r = rates(.pier)
        #expect(abs(r.boot - 0.10) < 0.015)
        #expect(r.big > 0.1 && r.big < 0.2)
    }

    @Test func nightLanternRemovesDeepBoots() {
        let r = rates(.deep, lures: [Lure.find("lamp.night")!])
        #expect(r.boot == 0)
        #expect(r.big > 0.45)
    }

    @Test func sameSeedSameFish() {
        var a = RunState(kind: .daily("2026-12-01"), seed: Days.seed("2026-12-01"))
        var b = RunState(kind: .daily("2026-12-01"), seed: Days.seed("2026-12-01"))
        for spot in [Spot.deep, .pier, .shallows, .deep, .pier] {
            a.cast(spot)
            b.cast(spot)
        }
        #expect(a.slots == b.slots)
        var c = RunState(kind: .daily("2026-12-02"), seed: Days.seed("2026-12-02"))
        for spot in [Spot.deep, .pier, .shallows, .deep, .pier] { c.cast(spot) }
        #expect(a.slots != c.slots)
    }
}

/// 1 回の遊びの進み方
struct RunTests {
    @Test func castFillsFiveThenDecide() {
        var run = RunState(kind: .free, seed: 1)
        for _ in 0..<4 { run.cast(.pier) }
        #expect(run.phase == .casting)
        run.cast(.pier)
        #expect(run.phase == .deciding)
        #expect(run.cast(.pier) == nil)
    }

    @Test func onlyTwoRecastsPerHand() {
        var run = RunState(kind: .free, seed: 2)
        for round in 0..<3 {
            while run.phase == .casting { run.cast(.shallows) }
            run.toggle(0)
            if round < 2 {
                #expect(run.canRedraw)
                run.redraw()
                #expect(run.emptyCount == 1)
            } else {
                #expect(!run.canRedraw, "投げ直しは 2 回まで")
            }
        }
    }

    @Test func showdownAddsPointsAndMovesOn() {
        var run = RunState(kind: .free, seed: 3)
        while run.phase == .casting { run.cast(.pier) }
        let expected = run.preview.points
        let r = run.showdown()
        #expect(r?.score.points == expected)
        #expect(run.lakeScore == expected)
        #expect(run.handsUsed == 1)
        #expect(run.hand.isEmpty)
    }

    @Test func missingTheTargetEndsTheRun() {
        var run = RunState(kind: .free, seed: 4)
        run.lakeIndex = 7
        for _ in 0..<3 {
            while run.phase == .casting { run.cast(.shallows) }
            run.showdown()
        }
        #expect(run.phase == .lost)
    }

    @Test func practiceNeverEnds() {
        var run = RunState(kind: .practice, seed: 4, lakeCount: Lake.count, proPool: true)
        run.lakeIndex = 7
        for _ in 0..<3 {
            while run.phase == .casting { run.cast(.shallows) }
            run.showdown()
        }
        #expect(run.phase == .shop)
    }

    @Test func shopOffersThreeNewLures() {
        var run = RunState(kind: .free, seed: 9)
        run.lureIDs = ["spin.red", "spin.green"]
        run.phase = .shop
        run.makeOffer()
        #expect(run.offerIDs.count == 3)
        #expect(Set(run.offerIDs).count == 3)
        #expect(run.offers.allSatisfy { !$0.isPro })
        #expect(run.offerIDs.allSatisfy { !run.lureIDs.contains($0) })
        let pick = run.offerIDs[0]
        run.take(pick)
        #expect(run.lureIDs.contains(pick))
        #expect(run.lakeIndex == 1)
        #expect(run.phase == .casting)
    }

    @Test func fullBoxNeedsASwap() {
        var run = RunState(kind: .free, seed: 9)
        run.lureIDs = ["spin.red", "spin.green", "spin.blue", "spin.gold", "worm.red"]
        run.phase = .shop
        run.makeOffer()
        let pick = run.offerIDs[0]
        run.take(pick)
        #expect(run.phase == .shop, "5 枚のときは入れ替える札が要る")
        run.take(pick, replacing: "worm.red")
        #expect(run.lureIDs.count == 5)
        #expect(run.lureIDs.contains(pick))
        #expect(!run.lureIDs.contains("worm.red"))
    }

    @Test func extraLuresAddHandsAndRecasts() {
        var run = RunState(kind: .free, seed: 1)
        run.lureIDs = ["hook.bait", "hook.dusk"]
        #expect(run.handsPerLake == 4)
        #expect(run.redrawsPerHand == 3)
    }

    @Test func runStateSurvivesSaving() throws {
        var run = RunState(kind: .daily("2026-12-01"), seed: 77)
        run.cast(.deep)
        run.cast(.pier)
        run.lureIDs = ["spin.red"]
        var save = SaveData()
        save.current = run
        let data = try JSONEncoder().encode(save)
        let back = try JSONDecoder().decode(SaveData.self, from: data)
        #expect(back.current == run)
        // 続きから投げても、同じ魚が出る
        var a = run, b = back.current!
        a.cast(.shallows)
        b.cast(.shallows)
        #expect(a.slots == b.slots)
    }
}

/// 連続日数と記録
struct SaveTests {
    @Test func streakGrowsDayByDay() {
        var s = SaveData()
        _ = s.recordDaily(day: "2026-11-30", yesterday: "2026-11-29", record: DayRecord(lakes: 2, score: 300, best: .pair))
        let r = s.recordDaily(day: "2026-12-01", yesterday: "2026-11-30", record: DayRecord(lakes: 3, score: 500, best: .three))
        #expect(r.streak == 2)
        // 同じ日の 2 回目は、連続を増やさず、よいほうを残す
        let again = s.recordDaily(day: "2026-12-01", yesterday: "2026-11-30", record: DayRecord(lakes: 1, score: 100, best: .pair))
        #expect(again.streak == 2)
        #expect(s.days["2026-12-01"]?.score == 500)
    }

    @Test func skippingADayResetsTheStreak() {
        var s = SaveData()
        _ = s.recordDaily(day: "2026-11-28", yesterday: "2026-11-27", record: DayRecord(lakes: 2, score: 300, best: .pair))
        s.refreshStreak(today: "2026-12-01", yesterday: "2026-11-30")
        #expect(s.streak == 0)
    }

    @Test func handsAndBiggestFishAreNoted() {
        var s = SaveData()
        s.note(HandResult(hand: [.fish(.carp, 9), .fish(.carp, 9), .boot, .fish(.bass, 2), .fish(.trout, 5)],
                          score: Score.of([.fish(.carp, 9), .fish(.carp, 9), .boot, .fish(.bass, 2), .fish(.trout, 5)], lures: []), nearFlush: false))
        #expect(s.handsMade == [.pair])
        #expect(s.biggest[.carp] == 9)
        #expect(s.bootsTotal == 1)
        #expect(s.fishTotal == 4)
    }
}

/// うれしい・惜しいを数字で確かめる（README「うれしい・怖いを数字で」。試作の Python と同じ考え方）
struct BalanceTests {
    /// 種ごとの遊びを並べて走らせる（CI の時間を短くする）
    static func playAll(_ seeds: [UInt64], smart: Bool) async -> [(won: Bool, near: Int)] {
        await withTaskGroup(of: (Bool, Int).self) { group in
            for s in seeds {
                group.addTask {
                    var run = RunState(kind: .free, seed: s)
                    var solver = Solver(smart: smart, seed: smart ? s ^ 0x5A5A : s)
                    solver.play(&run)
                    return (run.phase == .won, solver.nearFlushes)
                }
            }
            var out: [(won: Bool, near: Int)] = []
            for await r in group { out.append((r.0, r.1)) }
            return out
        }
    }

    @Test func goodPlayersReachTheBayAndRandomOnesDont() async {
        let smart = await BalanceTests.playAll((0..<100).map { UInt64($0) * 7919 + 11 }, smart: true)
        let share = Double(smart.filter { $0.won }.count) / Double(smart.count)
        let nearPerRun = Double(smart.map { $0.near }.reduce(0, +)) / Double(smart.count)
        let random = await BalanceTests.playAll((0..<200).map { UInt64($0) * 104_729 + 3 }, smart: false)
        let randomShare = Double(random.filter { $0.won }.count) / Double(random.count)
        print("BalanceTests: smart \(share) near/run \(nearPerRun) random \(randomShare)")
        #expect(share >= 0.4, "札を役に合わせる解き手は 8 湖まで 4 割以上: \(share)")
        #expect(share <= 0.85, "上手でも全部は超えられない: \(share)")
        #expect(nearPerRun >= 1.0, "「フラッシュまであと 1 匹」が 1 回の遊びに 1 回以上: \(nearPerRun)")
        #expect(randomShare <= 0.1, "でたらめは 1 割以下: \(randomShare)")
    }
}
