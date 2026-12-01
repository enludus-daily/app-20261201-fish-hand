import Foundation

/// 遊び方（今日の湖・自由に釣る・過去の日・練習）
enum RunKind: Codable, Equatable, Sendable {
    case daily(String)
    case free
    case past(String)
    case practice

    var countsForStreak: Bool {
        if case .daily = self { return true }
        return false
    }

    var isPractice: Bool { self == .practice }
}

/// 1 回の勝負の結果
struct HandResult: Equatable, Sendable {
    var hand: [Catch]
    var score: Score
    var nearFlush: Bool
}

/// 1 回の遊び（湖を順に進む）。画面から切り離して、解き手でテストする。
/// 保存は勝負の終わりだけ（Codable で丸ごと書く）
struct RunState: Codable, Equatable, Sendable {
    enum Phase: String, Codable, Sendable {
        /// 空いた枠に投げる
        case casting
        /// 5 匹そろった：捨てる魚を選ぶか、勝負
        case deciding
        /// 湖の目標を超えた：釣具屋で札をえらぶ
        case shop
        /// 目標に届かなかった（おしまい）
        case lost
        /// 最後の湖まで超えた
        case won
    }

    var kind: RunKind
    var seed: UInt64
    var rng: SeededRandom
    /// 進める湖の数（無料 8・Pro 16）
    var lakeCount: Int
    var lakeIndex = 0
    var lakeScore = 0
    var handsUsed = 0
    var redrawsUsed = 0
    var slots: [Catch?] = Array(repeating: nil, count: Rules.handSize)
    /// 捨てる魚に選んだ枠
    var marked: Set<Int> = []
    var lureIDs: [String] = []
    var offerIDs: [String] = []
    var phase: Phase = .casting
    var lastCatch: Catch?
    var totalScore = 0
    var bestHand: HandKind = .high
    var fishCaught = 0
    var proPool = false
    /// 湖ごとの点（超えた湖と、最後の湖）
    var lakeScores: [Int] = []

    init(kind: RunKind, seed: UInt64, lakeCount: Int = Lake.freeCount, proPool: Bool = false) {
        self.kind = kind
        self.seed = seed
        self.rng = SeededRandom(seed: seed)
        self.lakeCount = lakeCount
        self.proPool = proPool
    }

    // MARK: 見る

    var lake: Lake { Lake(index: lakeIndex) }
    var lures: [Lure] { lureIDs.compactMap(Lure.find) }
    var lureSet: LureSet { LureSet(lures) }
    var handsPerLake: Int { Rules.hands + lureSet.extraHands }
    var handsLeft: Int { max(0, handsPerLake - handsUsed) }
    var redrawsPerHand: Int { Rules.redraws + lureSet.extraRedraws }
    var redrawsLeft: Int { max(0, redrawsPerHand - redrawsUsed) }
    var hand: [Catch] { slots.compactMap { $0 } }
    var emptyCount: Int { slots.filter { $0 == nil }.count }
    var isFull: Bool { emptyCount == 0 }
    var offers: [Lure] { offerIDs.compactMap(Lure.find) }
    var finished: Bool { phase == .lost || phase == .won }
    /// 今の 5 匹の点（そろっていなくても、見込みとして出す）
    var preview: Score { Score.of(hand, lures: lures) }
    var lakesCleared: Int { phase == .won ? lakeCount : lakeIndex }

    // MARK: 動かす

    /// 空いた枠に 1 匹釣る。釣れた枠を返す
    @discardableResult
    mutating func cast(_ spot: Spot) -> Int? {
        guard phase == .casting, let i = slots.firstIndex(where: { $0 == nil }) else { return nil }
        let c = Rules.draw(spot, rng: &rng, lures: lureSet, previous: lastCatch)
        slots[i] = c
        if !c.isBoot { lastCatch = c; fishCaught += 1 }
        if isFull { phase = .deciding }
        return i
    }

    /// 捨てる魚を選ぶ・やめる
    mutating func toggle(_ i: Int) {
        guard phase == .deciding, slots.indices.contains(i), slots[i] != nil, redrawsLeft > 0 else { return }
        if marked.contains(i) { marked.remove(i) } else { marked.insert(i) }
    }

    var canRedraw: Bool { phase == .deciding && !marked.isEmpty && redrawsLeft > 0 }

    /// 選んだ魚を逃がして、投げ直す
    mutating func redraw() {
        guard canRedraw else { return }
        for i in marked { slots[i] = nil }
        marked = []
        redrawsUsed += 1
        phase = .casting
    }

    /// 勝負：役を決めて点を足す
    @discardableResult
    mutating func showdown() -> HandResult? {
        guard phase == .deciding else { return nil }
        let h = hand
        let score = Score.of(h, lures: lures)
        let result = HandResult(hand: h, score: score, nearFlush: HandKind.nearFlush(h))
        lakeScore += score.points
        totalScore += score.points
        bestHand = max(bestHand, score.kind)
        handsUsed += 1
        slots = Array(repeating: nil, count: Rules.handSize)
        marked = []
        redrawsUsed = 0
        lastCatch = nil
        let lakeDone = lakeScore >= lake.target || handsLeft == 0
        if lakeDone { lakeScores.append(lakeScore) }
        if lakeScore >= lake.target {
            if lakeIndex + 1 >= lakeCount {
                phase = .won
            } else {
                phase = .shop
                makeOffer()
            }
        } else if handsLeft == 0 {
            if kind.isPractice {
                // 練習は目標に届かなくても次へ
                phase = .shop
                makeOffer()
            } else {
                phase = .lost
            }
        } else {
            phase = .casting
        }
        return result
    }

    /// 釣具屋：持っていない札から 3 枚（種と湖から決まる）
    mutating func makeOffer() {
        let pool = (proPool ? Lure.all : Lure.free).filter { !lureIDs.contains($0.id) }
        var r = SeededRandom(seed: seed &* 31 &+ UInt64(lakeIndex) &+ 7)
        var picked: [String] = []
        while picked.count < min(3, pool.count) {
            let l = pool[r.int(0, pool.count - 1)]
            if !picked.contains(l.id) { picked.append(l.id) }
        }
        offerIDs = picked
    }

    /// 札をえらぶ。5 枚持っているときは、入れ替える札を選ぶ
    mutating func take(_ id: String, replacing old: String? = nil) {
        guard phase == .shop, offerIDs.contains(id) else { return }
        if let old, let k = lureIDs.firstIndex(of: old) {
            lureIDs[k] = id
        } else if lureIDs.count < Rules.maxLures {
            lureIDs.append(id)
        } else {
            return
        }
        nextLake()
    }

    /// 札をえらばずに次の湖へ
    mutating func skipShop() {
        guard phase == .shop else { return }
        nextLake()
    }

    private mutating func nextLake() {
        offerIDs = []
        lakeIndex += 1
        lakeScore = 0
        handsUsed = 0
        redrawsUsed = 0
        phase = .casting
    }
}
