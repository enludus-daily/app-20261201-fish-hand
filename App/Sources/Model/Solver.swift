import Foundation

/// 自動の解き手（テスト・撮影・デモ・ヒントに使う）。
/// 上手：投げる場所と捨てる魚を、少しずつ試して（モンテカルロ）選び、釣具屋では役に合う札を選ぶ。
/// でたらめ：場所も捨てる魚も札も、でたらめ
struct Solver {
    var smart: Bool
    var samples = 6
    /// 「フラッシュまであと 1 匹」で終わった勝負の数（テスト用）
    var nearFlushes = 0
    private var trial: SeededRandom
    private var dice: SeededRandom

    init(smart: Bool, seed: UInt64 = 999, samples: Int = 6) {
        self.smart = smart
        self.samples = samples
        trial = SeededRandom(seed: seed)
        dice = SeededRandom(seed: seed ^ 0xABCDEF)
    }

    /// 1 回の遊びを最後まで
    mutating func play(_ run: inout RunState) {
        var guardSteps = 0
        while !run.finished && guardSteps < 5000 {
            guardSteps += 1
            step(&run)
        }
    }

    /// 1 手進める
    mutating func step(_ run: inout RunState) {
        switch run.phase {
        case .casting:
            run.cast(chooseSpot(run))
        case .deciding:
            if let plan = chooseDiscard(run) {
                run.marked = plan
                run.redraw()
            } else if let r = run.showdown(), r.nearFlush {
                nearFlushes += 1
            }
        case .shop:
            if let id = chooseLure(run) {
                run.take(id, replacing: run.lureIDs.count >= Rules.maxLures ? weakest(run) : nil)
            } else {
                run.skipShop()
            }
        case .lost, .won:
            break
        }
    }

    // MARK: 投げる場所

    /// 空いた枠をすべて同じ場所で埋めたときの、点の見込みが最も高い場所
    mutating func chooseSpot(_ run: RunState) -> Spot {
        guard smart else { return Spot(rawValue: dice.int(0, 2)) ?? .pier }
        let keep = Set(run.slots.indices.filter { run.slots[$0] != nil })
        var best: (Double, Spot) = (-1, .pier)
        for spot in Spot.allCases {
            let v = expected(run, keep: keep, spot: spot)
            if v > best.0 { best = (v, spot) }
        }
        return best.1
    }

    // MARK: 捨てる魚

    /// 捨てる枠（nil なら勝負）
    mutating func chooseDiscard(_ run: RunState) -> Set<Int>? {
        guard run.redrawsLeft > 0 else { return nil }
        if !smart {
            guard dice.unit() >= 0.5 else { return nil }
            let drop = Set((0..<Rules.handSize).filter { _ in dice.unit() < 0.5 })
            return drop.isEmpty ? nil : drop
        }
        let stand = Double(run.preview.points)
        var best: (Double, Set<Int>?) = (stand, nil)
        for keep in Solver.candidates(run.slots) where keep.count < Rules.handSize {
            for spot in Spot.allCases {
                let v = expected(run, keep: keep, spot: spot)
                if v > best.0 { best = (v, Set(0..<Rules.handSize).subtracting(keep)) }
            }
        }
        return best.1
    }

    /// 残す枠の候補：同じ大きさの組・同じ種類・続く大きさ・大物・何も残さない
    static func candidates(_ slots: [Catch?]) -> [Set<Int>] {
        let fish: [(Int, Catch)] = slots.enumerated().compactMap { i, c in
            guard let c, !c.isBoot else { return nil }
            return (i, c)
        }
        var out: Set<Set<Int>> = [Set(0..<slots.count), []]
        var bySize: [Int: [Int]] = [:]
        var bySuit: [Suit: [Int]] = [:]
        for (i, c) in fish {
            bySize[c.size, default: []].append(i)
            if let s = c.suit { bySuit[s, default: []].append(i) }
        }
        out.insert(Set(bySize.values.filter { $0.count >= 2 }.flatMap { $0 }))
        for v in bySuit.values where v.count >= 2 { out.insert(Set(v)) }
        for w in 1...6 {
            var seen: [Int: Int] = [:]
            for (i, c) in fish where c.size >= w && c.size <= w + 4 && seen[c.size] == nil { seen[c.size] = i }
            if seen.count >= 3 { out.insert(Set(seen.values)) }
        }
        out.insert(Set(fish.filter { $0.1.size >= 7 }.map { $0.0 }))
        return Array(out)
    }

    /// 残す枠を決めて、空きを同じ場所で埋めたときの点の平均（本物の乱数は使わない）
    mutating func expected(_ run: RunState, keep: Set<Int>, spot: Spot) -> Double {
        let lures = run.lures
        let set = run.lureSet
        var total = 0
        for _ in 0..<samples {
            var hand: [Catch] = []
            var prev = run.lastCatch
            for i in 0..<Rules.handSize {
                if keep.contains(i), let c = run.slots[i] {
                    hand.append(c)
                } else {
                    let c = Rules.draw(spot, rng: &trial, lures: set, previous: prev)
                    if !c.isBoot { prev = c }
                    hand.append(c)
                }
            }
            total += Score.of(hand, lures: lures).points
        }
        return Double(total) / Double(samples)
    }

    // MARK: 釣具屋

    /// 札の見込みを、試しに数回の勝負で比べる
    mutating func chooseLure(_ run: RunState) -> String? {
        let offers = run.offerIDs
        guard !offers.isEmpty else { return nil }
        guard smart else { return offers[dice.int(0, offers.count - 1)] }
        var best: (Double, String?) = (-1, nil)
        for id in offers {
            var ids = run.lureIDs
            if ids.count >= Rules.maxLures, let w = weakest(run) { ids.removeAll { $0 == w } }
            ids.append(id)
            var v = handValue(ids)
            if Lure.find(id)?.effect == .extraHand { v *= 1.33 }
            if v > best.0 { best = (v, id) }
        }
        return best.1
    }

    /// 札の組で、何回か勝負したときの点の平均
    mutating func handValue(_ ids: [String]) -> Double {
        var trialRun = RunState(kind: .practice, seed: 12_345)
        trialRun.lureIDs = ids
        trialRun.lakeIndex = 0
        var helper = Solver(smart: true, seed: 4242, samples: 3)
        var total = 0
        for _ in 0..<8 {
            while trialRun.phase == .casting || trialRun.phase == .deciding {
                if trialRun.phase == .casting {
                    trialRun.cast(helper.chooseSpot(trialRun))
                } else if let plan = helper.chooseDiscard(trialRun) {
                    trialRun.marked = plan
                    trialRun.redraw()
                } else {
                    total += trialRun.showdown()?.score.points ?? 0
                    // 湖を進めずに勝負だけ繰り返す
                    trialRun.phase = .casting
                    trialRun.lakeScore = 0
                    trialRun.handsUsed = 0
                    break
                }
            }
        }
        return Double(total) / 8
    }

    /// 入れ替えるなら、いちばん弱い札
    mutating func weakest(_ run: RunState) -> String? {
        let ids = run.lureIDs
        guard !ids.isEmpty else { return nil }
        var best: (Double, String?) = (-1, nil)
        for id in ids {
            let v = handValue(ids.filter { $0 != id })
            if v > best.0 { best = (v, id) }
        }
        return best.1
    }
}
