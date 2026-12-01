import Foundation

// 夕暮れの湖で 5 匹釣って、ポーカーの役で点を作る決まり（画面から切り離してテストする）。
// 数字は Python の試作で種 0〜79 を回して決めた（README「うれしい・怖いを数字で」）。

/// 決まった乱数（SplitMix64）。日付の種から、毎回同じ魚が出る
struct SeededRandom: Codable, Equatable, Sendable {
    private(set) var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// lo...hi（両端を含む）
    mutating func int(_ lo: Int, _ hi: Int) -> Int {
        lo + Int(next() % UInt64(hi - lo + 1))
    }

    /// 0..<1
    mutating func unit() -> Double {
        Double(next() >> 11) / Double(UInt64(1) << 53)
    }

    /// 重み付きで 1 つ選ぶ
    mutating func pick(_ weights: [Int]) -> Int {
        var x = int(0, weights.reduce(0, +) - 1)
        for (i, w) in weights.enumerated() {
            if x < w { return i }
            x -= w
        }
        return weights.count - 1
    }
}

/// 魚の種類（＝マーク）。赤のマス・緑のバス・青のナマズ・金のコイ
enum Suit: Int, Codable, CaseIterable, Sendable {
    case trout, bass, catfish, carp

    var name: String {
        switch self {
        case .trout: tr("マス", "Trout")
        case .bass: tr("バス", "Bass")
        case .catfish: tr("ナマズ", "Catfish")
        case .carp: tr("コイ", "Carp")
        }
    }

    var colorName: String {
        switch self {
        case .trout: tr("赤", "Red")
        case .bass: tr("緑", "Green")
        case .catfish: tr("青", "Blue")
        case .carp: tr("金", "Gold")
        }
    }
}

/// 釣れたもの：魚（種類と大きさ 1〜10）か、長靴（外れ。役にも点にもならない）
enum Catch: Codable, Equatable, Hashable, Sendable {
    case fish(Suit, Int)
    case boot

    var suit: Suit? { if case .fish(let s, _) = self { return s } else { return nil } }
    var size: Int { if case .fish(_, let n) = self { return n } else { return 0 } }
    var isBoot: Bool { self == .boot }
    /// 大物は大きさ 8 以上
    var isBig: Bool { size >= Rules.bigSize }

    var name: String {
        switch self {
        case .fish(let s, let n): trf("%@ %d", "%@ %d", s.name, n)
        case .boot: tr("長靴", "Old boot")
        }
    }

    /// 札に書く長さ（大きさ 1 ＝ 6cm）
    var centimeters: Int { size * 6 }
}

/// 投げる場所
enum Spot: Int, Codable, CaseIterable, Sendable {
    /// 浅瀬：小さい魚（1〜5）だけ。外れなし。赤と緑が多い
    case shallows
    /// 桟橋の下：中くらい（3〜8）。長靴 1 割。種類はばらばら
    case pier
    /// 深み：大物（8〜10）2 割・長靴 3 割・残りは 4〜7。青と金が多い
    case deep

    var name: String {
        switch self {
        case .shallows: tr("浅瀬", "Shallows")
        case .pier: tr("桟橋の下", "Under the pier")
        case .deep: tr("深み", "Deep water")
        }
    }

    var hint: String {
        switch self {
        case .shallows: tr("小さい 1〜5・赤と緑", "Small 1–5 · red & green")
        case .pier: tr("中くらい 3〜8・長靴 1 割", "Mid 3–8 · 10% boots")
        case .deep: tr("大物 2 割・長靴 3 割", "20% big · 30% boots")
        }
    }
}

enum Rules {
    static let handSize = 5
    static let hands = 3
    static let redraws = 2
    static let maxLures = 5
    static let bigSize = 8
    static let shallowsWeights = [3, 3, 1, 1]
    static let deepWeights = [1, 1, 3, 3]
    static let pierBoot = 0.10
    static let deepBoot = 0.30
    static let magnetBoot = 0.15
    /// 深みで、長靴の次の 2 割が大物
    static let deepBig = 0.50
    static let chumChance = 0.5
    static let pierSuitChance = 0.5

    /// 1 匹釣る。乱数の使う順番は試作（Python）と同じ
    static func draw(_ spot: Spot, rng: inout SeededRandom, lures: LureSet, previous: Catch?) -> Catch {
        let u = rng.unit()
        switch spot {
        case .shallows:
            var suit = Suit(rawValue: rng.pick(shallowsWeights)) ?? .trout
            let size = rng.int(1, 5)
            if lures.chum, let p = previous?.suit, rng.unit() < chumChance { suit = p }
            return .fish(suit, size)
        case .pier:
            if u < pierBoot { return .boot }
            let suit: Suit
            if let favored = lures.pierSuit, rng.unit() < pierSuitChance {
                suit = favored
            } else {
                suit = Suit(rawValue: rng.int(0, 3)) ?? .trout
            }
            return .fish(suit, rng.int(3, lures.spoon ? 10 : 8))
        case .deep:
            let bootRate = lures.magnet ? magnetBoot : deepBoot
            if u < bootRate && !lures.night { return .boot }
            let suit = Suit(rawValue: rng.pick(deepWeights)) ?? .catfish
            if u < deepBig { return .fish(suit, rng.int(8, 10)) }
            return .fish(suit, rng.int(4, 7))
        }
    }
}

/// 役
enum HandKind: Int, Codable, CaseIterable, Sendable, Comparable {
    case high, pair, twoPair, three, straight, flush, fullHouse, four, straightFlush, five

    static func < (a: HandKind, b: HandKind) -> Bool { a.rawValue < b.rawValue }

    /// 役の倍率
    var mult: Int {
        switch self {
        case .high: 1
        case .pair: 2
        case .twoPair: 3
        case .three: 4
        case .straight: 5
        case .flush: 5
        case .fullHouse: 7
        case .four: 10
        case .straightFlush: 15
        case .five: 20
        }
    }

    /// この役が「含む」役（ワンペアの札は、ツーペアやフルハウスでも効く）
    var contains: Set<HandKind> {
        switch self {
        case .high: [.high]
        case .pair: [.pair]
        case .twoPair: [.twoPair, .pair]
        case .three: [.three, .pair]
        case .straight: [.straight]
        case .flush: [.flush]
        case .fullHouse: [.fullHouse, .three, .twoPair, .pair]
        case .four: [.four, .three, .pair]
        case .straightFlush: [.straightFlush, .straight, .flush]
        case .five: [.five, .four, .three, .pair]
        }
    }

    var name: String {
        switch self {
        case .high: tr("ばらばら", "High fish")
        case .pair: tr("ワンペア", "Pair")
        case .twoPair: tr("ツーペア", "Two pair")
        case .three: tr("スリーカード", "Three of a kind")
        case .straight: tr("ストレート", "Straight")
        case .flush: tr("フラッシュ", "Flush")
        case .fullHouse: tr("フルハウス", "Full house")
        case .four: tr("フォーカード", "Four of a kind")
        case .straightFlush: tr("ストレートフラッシュ", "Straight flush")
        case .five: tr("ファイブカード", "Five of a kind")
        }
    }

    var rule: String {
        switch self {
        case .high: tr("役なし", "No hand")
        case .pair: tr("同じ大きさが 2 匹", "2 fish of the same size")
        case .twoPair: tr("同じ大きさが 2 組", "Two sizes twice")
        case .three: tr("同じ大きさが 3 匹", "3 fish of the same size")
        case .straight: tr("大きさが 5 つ続く", "5 sizes in a row")
        case .flush: tr("同じ種類が 5 匹", "5 fish of one kind")
        case .fullHouse: tr("3 匹と 2 匹", "Three plus a pair")
        case .four: tr("同じ大きさが 4 匹", "4 fish of the same size")
        case .straightFlush: tr("同じ種類で 5 つ続く", "One kind, 5 in a row")
        case .five: tr("同じ大きさが 5 匹", "5 fish of the same size")
        }
    }

    /// 5 つの枠の役。長靴があると、フラッシュとストレートにならない
    static func evaluate(_ hand: [Catch]) -> HandKind {
        let fish = hand.filter { !$0.isBoot }
        var counts: [Int: Int] = [:]
        for f in fish { counts[f.size, default: 0] += 1 }
        let c = counts.values.sorted(by: >)
        let sizes = fish.map(\.size).sorted()
        let full = fish.count == Rules.handSize
        let flush = full && Set(fish.compactMap(\.suit)).count == 1
        let straight = full && counts.count == 5 && (sizes.last ?? 0) - (sizes.first ?? 0) == 4
        let top = c.first ?? 0
        let second = c.count > 1 ? c[1] : 0
        if top == 5 { return .five }
        if flush && straight { return .straightFlush }
        if top == 4 { return .four }
        if top == 3 && second == 2 { return .fullHouse }
        if flush { return .flush }
        if straight { return .straight }
        if top == 3 { return .three }
        if top == 2 && second == 2 { return .twoPair }
        if top == 2 { return .pair }
        return .high
    }

    /// 「フラッシュまであと 1 匹」：同じ種類が 4 匹でフラッシュにならなかった
    static func nearFlush(_ hand: [Catch]) -> Bool {
        let kind = evaluate(hand)
        guard kind != .flush && kind != .straightFlush else { return false }
        var counts: [Suit: Int] = [:]
        for case .fish(let s, _) in hand { counts[s, default: 0] += 1 }
        return (counts.values.max() ?? 0) == 4
    }
}

/// 点の内訳：（大きさの合計＋札の足し）×（役の倍率＋札の足し）×（札の掛け）
struct Score: Equatable, Sendable {
    var kind: HandKind
    var chips: Int
    var mult: Int
    var times: Double
    /// 効いた札（ID）
    var fired: [String]

    var points: Int { Int((Double(chips * mult) * times).rounded(.down)) }

    static func of(_ hand: [Catch], lures: [Lure]) -> Score {
        let kind = HandKind.evaluate(hand)
        let fish = hand.filter { !$0.isBoot }
        let boots = hand.count - fish.count
        var chips = fish.map(\.size).reduce(0, +)
        var mult = kind.mult
        var times = 1.0
        var fired: [String] = []
        func count(_ test: (Catch) -> Bool) -> Int { fish.filter(test).count }
        for lure in lures {
            let before = (chips, mult, times)
            switch lure.effect {
            case .suitMult(let s, let n): mult += n * count { $0.suit == s }
            case .suitChips(let s, let n): chips += n * count { $0.suit == s }
            case .suitTimes(let s, let x):
                let k = count { $0.suit == s }
                if k > 0 { times *= pow(x, Double(k)) }
            case .handMult(let h, let n): if kind.contains.contains(h) { mult += n }
            case .handChips(let h, let n): if kind.contains.contains(h) { chips += n }
            case .handTimes(let h, let x): if kind.contains.contains(h) { times *= x }
            case .bigChips(let n): chips += n * count { $0.isBig }
            case .bigMult(let n): mult += n * count { $0.isBig }
            case .smallMult(let n): mult += n * count { $0.size <= 3 }
            case .smallChips(let n): chips += n * count { $0.size <= 3 }
            case .bootMult(let n): mult += n * boots
            case .bootTimes(let x): if boots > 0 { times *= pow(x, Double(boots)) }
            case .flatMult(let n): mult += n
            case .evenMult(let n): mult += n * count { $0.size % 2 == 0 }
            case .oddChips(let n): chips += n * count { $0.size % 2 == 1 }
            case .ruler: chips += fish.map(\.size).reduce(0, +)
            case .extraRedraw, .extraHand, .chum, .night, .pierSuit, .spoon, .magnet: break
            }
            if before != (chips, mult, times) { fired.append(lure.id) }
        }
        return Score(kind: kind, chips: chips, mult: mult, times: times, fired: fired)
    }
}

/// 湖（無料 8・Pro 16）。目標の点は、3 回の勝負の合計で超える
struct Lake: Identifiable, Equatable, Sendable {
    let index: Int
    var id: Int { index }

    static let freeCount = 8
    static let count = 16

    static let targets = [60, 120, 220, 380, 620, 1000, 1600, 2500,
                          3800, 5400, 7400, 10000, 13500, 18000, 24000, 32000]

    var target: Int { Lake.targets[min(index, Lake.targets.count - 1)] }
    var isPro: Bool { index >= Lake.freeCount }

    var name: String {
        switch index {
        case 0: tr("ため池", "Farm Pond")
        case 1: tr("渓流", "Mountain Creek")
        case 2: tr("葦の湖", "Reed Lake")
        case 3: tr("河口", "River Mouth")
        case 4: tr("霧の沼", "Misty Marsh")
        case 5: tr("ダム湖", "Dam Reservoir")
        case 6: tr("山上湖", "Summit Lake")
        case 7: tr("夕なぎの湾", "Calm Dusk Bay")
        case 8: tr("星見の池", "Stargazer Pond")
        case 9: tr("古城の堀", "Castle Moat")
        case 10: tr("滝つぼ", "Waterfall Pool")
        case 11: tr("氷の湖", "Ice Lake")
        case 12: tr("火山の湖", "Crater Lake")
        case 13: tr("月の入江", "Moon Cove")
        case 14: tr("ぬしの淵", "Old One's Pool")
        default: tr("世界のはての湖", "Lake at World's End")
        }
    }

    /// 空の色の段階（0 夕方 → 1 夜）
    var dusk: Double { Double(index % Lake.freeCount) / Double(Lake.freeCount - 1) }

    static let all: [Lake] = (0..<count).map { Lake(index: $0) }
}
