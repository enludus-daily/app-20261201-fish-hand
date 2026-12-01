import Foundation

struct DayRecord: Codable, Equatable, Sendable {
    /// 超えた湖の数
    var lakes: Int
    var score: Int
    var best: HandKind
}

/// 保存するもの（勝負の終わりだけ書く）
struct SaveData: Codable, Equatable, Sendable {
    var streak = 0
    var bestStreak = 0
    var lastDaily: String?
    var days: [String: DayRecord] = [:]
    /// 自由に釣るで、いちばん遠くまで行った湖の数
    var bestLakes = 0
    var bestScore = 0
    /// 一度でも作った役
    var handsMade: Set<HandKind> = []
    /// 種類ごとの、いちばん大きい魚
    var biggest: [Suit: Int] = [:]
    var fishTotal = 0
    var bootsTotal = 0
    var playedTotal = 0
    /// 一度でも手にした札
    var luresSeen: Set<String> = []
    var tutorialDone = false
    /// 途中の遊び（勝負の終わりに書く。続きから遊べる）
    var current: RunState?

    /// 勝負のあと：役と魚の記録
    mutating func note(_ result: HandResult) {
        handsMade.insert(result.score.kind)
        for c in result.hand {
            switch c {
            case .fish(let s, let n):
                biggest[s] = max(biggest[s] ?? 0, n)
                fishTotal += 1
            case .boot:
                bootsTotal += 1
            }
        }
    }

    /// 今日の湖を終えたとき。連続日数を進める
    mutating func recordDaily(day: String, yesterday: String, record: DayRecord) -> (streak: Int, newBest: Bool) {
        let already = days[day] != nil
        if let old = days[day], old.score >= record.score {
            // 2 回目以降は良いほうを残す
        } else {
            days[day] = record
        }
        if !already {
            streak = (lastDaily == yesterday || lastDaily == day) ? streak + 1 : 1
            lastDaily = day
        }
        let newBest = streak > bestStreak
        bestStreak = max(bestStreak, streak)
        return (streak, newBest)
    }

    /// 開いたとき：昨日も今日も遊んでいなければ連続は 0
    mutating func refreshStreak(today: String, yesterday: String) {
        if lastDaily != today && lastDaily != yesterday { streak = 0 }
    }

    static func load() -> SaveData {
        guard let data = UserDefaults.standard.data(forKey: "save"),
              let s = try? JSONDecoder().decode(SaveData.self, from: data) else { return SaveData() }
        return s
    }

    func store() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: "save") }
    }
}

enum Days {
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    static func offset(_ date: Date, days: Int, calendar: Calendar = .current) -> String {
        key(calendar.date(byAdding: .day, value: days, to: date) ?? date, calendar: calendar)
    }

    /// "2026-12-01" → 20261201（今日の湖の種）
    static func number(_ key: String) -> Int {
        Int(key.replacingOccurrences(of: "-", with: "")) ?? 0
    }

    static func seed(_ key: String) -> UInt64 { UInt64(number(key)) &* 2_654_435_761 }

    static func short(_ key: String) -> String {
        let p = key.split(separator: "-")
        guard p.count == 3, let m = Int(p[1]), let d = Int(p[2]) else { return key }
        return "\(m)/\(d)"
    }
}
