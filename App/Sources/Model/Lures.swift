import Foundation

/// ルアー札の効き目
enum Effect: Equatable, Sendable {
    /// その種類 1 匹ごとに倍率 +n
    case suitMult(Suit, Int)
    /// その種類 1 匹ごとに大きさ +n
    case suitChips(Suit, Int)
    /// その種類 1 匹ごとに ×x
    case suitTimes(Suit, Double)
    /// その役を含むと倍率 +n
    case handMult(HandKind, Int)
    case handChips(HandKind, Int)
    case handTimes(HandKind, Double)
    /// 大物（8 以上）1 匹ごとに
    case bigChips(Int)
    case bigMult(Int)
    /// 小魚（3 以下）1 匹ごとに
    case smallMult(Int)
    case smallChips(Int)
    /// 長靴 1 足ごとに
    case bootMult(Int)
    case bootTimes(Double)
    case flatMult(Int)
    case evenMult(Int)
    case oddChips(Int)
    /// 大きさの合計をもう一度足す
    case ruler
    /// 投げ直し +1
    case extraRedraw
    /// 勝負 +1
    case extraHand
    /// まき餌：浅瀬で、ひとつ前の魚と同じ種類が出やすい
    case chum
    /// 夜釣り：深みで長靴が出ない（かわりに大物）
    case night
    /// 桟橋の下で、その種類が半分
    case pierSuit(Suit)
    /// 銀のスプーン：桟橋の下で大物も出る
    case spoon
    /// 磁石：深みの長靴が半分
    case magnet
}

/// ルアー札の見た目の形
enum LureShape: Int, Sendable {
    case spinner, worm, minnow, spoon, fly, jig, bobber, net, boot, rod, lantern, hook
}

struct Lure: Identifiable, Equatable, Sendable {
    let id: String
    let ja: String
    let en: String
    let effect: Effect
    let isPro: Bool

    var name: String { tr(ja, en) }

    var shape: LureShape {
        switch effect {
        case .suitMult: .spinner
        case .suitChips: .worm
        case .suitTimes: .minnow
        case .handMult, .handChips: .jig
        case .handTimes: .fly
        case .bigChips, .bigMult: .net
        case .smallMult, .smallChips: .bobber
        case .bootMult, .bootTimes: .boot
        case .flatMult, .ruler, .evenMult, .oddChips: .rod
        case .extraRedraw, .extraHand: .hook
        case .chum, .night: .lantern
        case .pierSuit, .spoon, .magnet: .spoon
        }
    }

    /// 札の色（種類の札は、その種類の色）
    var suit: Suit? {
        switch effect {
        case .suitMult(let s, _), .suitChips(let s, _), .suitTimes(let s, _), .pierSuit(let s): s
        default: nil
        }
    }

    /// 効き目の説明
    var detail: String {
        switch effect {
        case .suitMult(let s, let n): trf("%@ 1 匹ごとに 倍率 +%d", "+%2$d mult per %1$@", s.name, n)
        case .suitChips(let s, let n): trf("%@ 1 匹ごとに 大きさ +%d", "+%2$d size per %1$@", s.name, n)
        case .suitTimes(let s, let x): trf("%@ 1 匹ごとに ×%@", "×%2$@ per %1$@", s.name, Lure.format(x))
        case .handMult(let h, let n): trf("%@ を含むと 倍率 +%d", "+%2$d mult with %1$@", h.name, n)
        case .handChips(let h, let n): trf("%@ を含むと 大きさ +%d", "+%2$d size with %1$@", h.name, n)
        case .handTimes(let h, let x): trf("%@ を含むと ×%@", "×%2$@ with %1$@", h.name, Lure.format(x))
        case .bigChips(let n): trf("大物（8 以上）1 匹ごとに 大きさ +%d", "+%d size per big fish (8+)", n)
        case .bigMult(let n): trf("大物（8 以上）1 匹ごとに 倍率 +%d", "+%d mult per big fish (8+)", n)
        case .smallMult(let n): trf("小魚（3 以下）1 匹ごとに 倍率 +%d", "+%d mult per small fry (3 or less)", n)
        case .smallChips(let n): trf("小魚（3 以下）1 匹ごとに 大きさ +%d", "+%d size per small fry (3 or less)", n)
        case .bootMult(let n): trf("長靴 1 足ごとに 倍率 +%d", "+%d mult per old boot", n)
        case .bootTimes(let x): trf("長靴 1 足ごとに ×%@", "×%@ per old boot", Lure.format(x))
        case .flatMult(let n): trf("いつも 倍率 +%d", "Always +%d mult", n)
        case .evenMult(let n): trf("大きさが偶数の魚 1 匹ごとに 倍率 +%d", "+%d mult per even-sized fish", n)
        case .oddChips(let n): trf("大きさが奇数の魚 1 匹ごとに 大きさ +%d", "+%d size per odd-sized fish", n)
        case .ruler: tr("大きさの合計を、もう一度足す", "Counts total size twice")
        case .extraRedraw: tr("捨てて投げ直す回数 +1", "+1 recast per hand")
        case .extraHand: tr("1 つの湖で勝負 +1", "+1 hand per lake")
        case .chum: tr("浅瀬で、ひとつ前の魚と同じ種類が出やすい", "Shallows: often the same kind as your last fish")
        case .night: tr("深みで長靴が出ない（かわりに大物）", "Deep water: no boots, big fish instead")
        case .pierSuit(let s): trf("桟橋の下で、半分は%@", "Under the pier: half are %@", s.name)
        case .spoon: tr("桟橋の下でも大物（〜10）が出る", "Big fish (up to 10) under the pier too")
        case .magnet: tr("深みの長靴が半分になる", "Halves boots in deep water")
        }
    }

    static func format(_ x: Double) -> String {
        x == x.rounded() ? String(Int(x)) : String(format: "%g", x)
    }

    static func find(_ id: String) -> Lure? { all.first { $0.id == id } }

    // 無料 30 枚・Pro でさらに 30 枚
    static let free: [Lure] = [
        Lure(id: "spin.red", ja: "赤いスピナー", en: "Red Spinner", effect: .suitMult(.trout, 2), isPro: false),
        Lure(id: "spin.green", ja: "緑のスピナー", en: "Green Spinner", effect: .suitMult(.bass, 2), isPro: false),
        Lure(id: "spin.blue", ja: "青いスピナー", en: "Blue Spinner", effect: .suitMult(.catfish, 2), isPro: false),
        Lure(id: "spin.gold", ja: "金のスピナー", en: "Gold Spinner", effect: .suitMult(.carp, 2), isPro: false),
        Lure(id: "worm.red", ja: "赤いワーム", en: "Red Worm", effect: .suitChips(.trout, 8), isPro: false),
        Lure(id: "worm.green", ja: "緑のワーム", en: "Green Worm", effect: .suitChips(.bass, 8), isPro: false),
        Lure(id: "worm.blue", ja: "青いワーム", en: "Blue Worm", effect: .suitChips(.catfish, 8), isPro: false),
        Lure(id: "worm.gold", ja: "金のワーム", en: "Gold Worm", effect: .suitChips(.carp, 8), isPro: false),
        Lure(id: "jig.pair", ja: "ふたごのジグ", en: "Twin Jig", effect: .handMult(.pair, 4), isPro: false),
        Lure(id: "jig.two", ja: "二連のジグ", en: "Double Jig", effect: .handMult(.twoPair, 6), isPro: false),
        Lure(id: "jig.three", ja: "三つ又のジグ", en: "Trident Jig", effect: .handMult(.three, 8), isPro: false),
        Lure(id: "jig.straight", ja: "はしごのジグ", en: "Ladder Jig", effect: .handMult(.straight, 10), isPro: false),
        Lure(id: "jig.flush", ja: "そろいのジグ", en: "Matching Jig", effect: .handMult(.flush, 10), isPro: false),
        Lure(id: "jig.full", ja: "満員のジグ", en: "Full Boat Jig", effect: .handMult(.fullHouse, 12), isPro: false),
        Lure(id: "fly.flush", ja: "虹色のフライ", en: "Rainbow Fly", effect: .handTimes(.flush, 2), isPro: false),
        Lure(id: "fly.straight", ja: "階段のフライ", en: "Stairway Fly", effect: .handTimes(.straight, 2), isPro: false),
        Lure(id: "fly.three", ja: "三羽のフライ", en: "Three-Feather Fly", effect: .handTimes(.three, 2), isPro: false),
        Lure(id: "net.big", ja: "大物の網", en: "Trophy Net", effect: .bigChips(15), isPro: false),
        Lure(id: "bob.small", ja: "小魚の浮き", en: "Minnow Float", effect: .smallMult(3), isPro: false),
        Lure(id: "boot.collector", ja: "長靴コレクター", en: "Boot Collector", effect: .bootMult(5), isPro: false),
        Lure(id: "rod.old", ja: "おじいちゃんの竿", en: "Grandpa's Rod", effect: .flatMult(4), isPro: false),
        Lure(id: "hook.bait", ja: "予備のエサ", en: "Spare Bait", effect: .extraRedraw, isPro: false),
        Lure(id: "hook.dusk", ja: "夕まずめ", en: "Golden Hour", effect: .extraHand, isPro: false),
        Lure(id: "lamp.chum", ja: "まき餌", en: "Chum Bucket", effect: .chum, isPro: false),
        Lure(id: "lamp.night", ja: "夜釣りのランタン", en: "Night Lantern", effect: .night, isPro: false),
        Lure(id: "spoon.red", ja: "赤い目印", en: "Red Pier Marker", effect: .pierSuit(.trout), isPro: false),
        Lure(id: "jig.high", ja: "気まぐれジグ", en: "Wildcard Jig", effect: .handMult(.high, 8), isPro: false),
        Lure(id: "fly.full", ja: "家族のフライ", en: "Family Fly", effect: .handTimes(.fullHouse, 2), isPro: false),
        Lure(id: "jig.pairchips", ja: "ふたごの重り", en: "Twin Sinker", effect: .handChips(.pair, 30), isPro: false),
        Lure(id: "spoon.green", ja: "緑の目印", en: "Green Pier Marker", effect: .pierSuit(.bass), isPro: false),
    ]

    static let pro: [Lure] = [
        Lure(id: "spoon.blue", ja: "青い目印", en: "Blue Pier Marker", effect: .pierSuit(.catfish), isPro: true),
        Lure(id: "spoon.gold", ja: "金の目印", en: "Gold Pier Marker", effect: .pierSuit(.carp), isPro: true),
        Lure(id: "spoon.silver", ja: "銀のスプーン", en: "Silver Spoon", effect: .spoon, isPro: true),
        Lure(id: "spoon.magnet", ja: "長靴よけの磁石", en: "Boot Magnet", effect: .magnet, isPro: true),
        Lure(id: "minnow.red", ja: "赤いミノー", en: "Red Minnow", effect: .suitTimes(.trout, 1.25), isPro: true),
        Lure(id: "minnow.green", ja: "緑のミノー", en: "Green Minnow", effect: .suitTimes(.bass, 1.25), isPro: true),
        Lure(id: "minnow.blue", ja: "青いミノー", en: "Blue Minnow", effect: .suitTimes(.catfish, 1.25), isPro: true),
        Lure(id: "minnow.gold", ja: "金のミノー", en: "Gold Minnow", effect: .suitTimes(.carp, 1.25), isPro: true),
        Lure(id: "fly.pair", ja: "つがいのフライ", en: "Mated Fly", effect: .handTimes(.pair, 1.5), isPro: true),
        Lure(id: "fly.two", ja: "二組のフライ", en: "Two-Pair Fly", effect: .handTimes(.twoPair, 2), isPro: true),
        Lure(id: "fly.four", ja: "四つ葉のフライ", en: "Clover Fly", effect: .handTimes(.four, 3), isPro: true),
        Lure(id: "fly.five", ja: "五つ星のフライ", en: "Five-Star Fly", effect: .handTimes(.five, 3), isPro: true),
        Lure(id: "fly.sf", ja: "流れ星のフライ", en: "Shooting Star Fly", effect: .handTimes(.straightFlush, 3), isPro: true),
        Lure(id: "fly.high", ja: "はぐれのフライ", en: "Stray Fly", effect: .handTimes(.high, 3), isPro: true),
        Lure(id: "rod.even", ja: "そろばんの竿", en: "Abacus Rod", effect: .evenMult(2), isPro: true),
        Lure(id: "rod.odd", ja: "でこぼこの竿", en: "Bumpy Rod", effect: .oddChips(12), isPro: true),
        Lure(id: "rod.ruler", ja: "魚の物差し", en: "Fish Ruler", effect: .ruler, isPro: true),
        Lure(id: "net.mult", ja: "ぬしの網", en: "Legend Net", effect: .bigMult(3), isPro: true),
        Lure(id: "bob.chips", ja: "小魚のバケツ", en: "Fry Bucket", effect: .smallChips(15), isPro: true),
        Lure(id: "boot.lucky", ja: "幸運の長靴", en: "Lucky Boot", effect: .bootTimes(1.5), isPro: true),
        Lure(id: "rod.master", ja: "名人の竿", en: "Master's Rod", effect: .flatMult(8), isPro: true),
        Lure(id: "hook.spare", ja: "替えの針", en: "Spare Hook", effect: .extraRedraw, isPro: true),
        Lure(id: "spin.red2", ja: "赤い大スピナー", en: "Big Red Spinner", effect: .suitMult(.trout, 4), isPro: true),
        Lure(id: "spin.green2", ja: "緑の大スピナー", en: "Big Green Spinner", effect: .suitMult(.bass, 4), isPro: true),
        Lure(id: "spin.blue2", ja: "青い大スピナー", en: "Big Blue Spinner", effect: .suitMult(.catfish, 4), isPro: true),
        Lure(id: "spin.gold2", ja: "金の大スピナー", en: "Big Gold Spinner", effect: .suitMult(.carp, 4), isPro: true),
        Lure(id: "jig.straight2", ja: "長いはしごのジグ", en: "Long Ladder Jig", effect: .handMult(.straight, 16), isPro: true),
        Lure(id: "jig.flush2", ja: "おそろいの大ジグ", en: "Big Matching Jig", effect: .handMult(.flush, 16), isPro: true),
        Lure(id: "jig.three2", ja: "三つ又の大ジグ", en: "Big Trident Jig", effect: .handMult(.three, 14), isPro: true),
        Lure(id: "jig.pair2", ja: "ふたごの大ジグ", en: "Big Twin Jig", effect: .handMult(.pair, 7), isPro: true),
    ]

    static let all: [Lure] = free + pro
}

/// 持っている札のうち、釣れ方を変えるもの
struct LureSet: Equatable, Sendable {
    var chum = false
    var night = false
    var spoon = false
    var magnet = false
    var pierSuit: Suit?
    var extraRedraws = 0
    var extraHands = 0

    init(_ lures: [Lure]) {
        for l in lures {
            switch l.effect {
            case .chum: chum = true
            case .night: night = true
            case .spoon: spoon = true
            case .magnet: magnet = true
            case .pierSuit(let s): if pierSuit == nil { pierSuit = s }
            case .extraRedraw: extraRedraws += 1
            case .extraHand: extraHands += 1
            default: break
            }
        }
    }
}
