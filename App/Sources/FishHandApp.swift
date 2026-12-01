import SwiftUI
import UIKit

@main
struct FishHandApp: App {
    /// アプリ全体で 1 つだけ
    private let model = Launch.shared

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        ZStack {
            if !model.onboarded {
                OnboardingView().transition(.opacity)
            } else if model.screen == .play {
                PlayView().transition(.opacity)
            } else {
                HomeView().transition(.opacity)
            }
        }
        .animation(Launch.isFreshUITest ? nil : .easeOut(duration: 0.25), value: model.screen)
        .transaction { t in
            if Launch.isFreshUITest {
                t.disablesAnimations = true
                t.animation = nil
            }
        }
        .environment(model)
        // 夕焼けの湖の色を自前で描くので、ダークに固定する（暗い板の地・生成りの文字）
        .preferredColorScheme(.dark)
        .sheet(item: $model.activeSheet, onDismiss: {
            if model.summary != nil { model.resultClosed() }
        }) { sheet in
            SheetContent(sheet: sheet)
                .environment(model)
                .environment(\.locale, Lang.locale)
                .presentationCornerRadius(Theme.radiusL)
                .presentationDetents([.large])
        }
        // 手応えの表（README）：押す・投げる・大物・長靴・逃がす札を選ぶ・点が決まる・湖を超えた・届かなかった
        .sensoryFeedback(trigger: model.pressTick) { _, _ in model.hapticsOn ? .selection : nil }
        .sensoryFeedback(trigger: model.castTick) { _, _ in model.hapticsOn ? .impact(weight: .light, intensity: 0.5) : nil }
        .sensoryFeedback(trigger: model.bigTick) { _, _ in model.hapticsOn ? .impact(weight: .heavy, intensity: 0.9) : nil }
        .sensoryFeedback(trigger: model.bootTick) { _, _ in model.hapticsOn ? .warning : nil }
        .sensoryFeedback(trigger: model.markTick) { _, _ in model.hapticsOn ? .impact(weight: .light, intensity: 0.4) : nil }
        .sensoryFeedback(trigger: model.scoreTick) { _, _ in model.hapticsOn ? .impact(weight: .medium, intensity: 0.7) : nil }
        .sensoryFeedback(trigger: model.clearTick) { _, _ in model.hapticsOn ? .success : nil }
        .sensoryFeedback(trigger: model.loseTick) { _, _ in model.hapticsOn ? .error : nil }
        .modifier(WideOverride(on: Launch.scene == "wide" || Launch.scene == "widehome"))
        .task { await Launch.run(model) }
        .task { await model.purchases.load(); model.syncPro() }
        .onAppear { model.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, v in model.reduceMotion = v }
        .onChange(of: scenePhase) { _, phase in
            guard !model.still, !Launch.isDemo, !Launch.isFreshUITest else { return }
            if phase == .active {
                model.now = Date()
                model.save.refreshStreak(today: model.today, yesterday: model.yesterday)
            }
        }
        .environment(\.locale, Lang.locale)
    }
}

/// 撮影の場面 wide だけ、広い画面の並べ方（size class regular）を強制する（Duo の内側は CI で描かれないため）
struct WideOverride: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on {
            // CI の Duo は外側の画面（幅 466pt）しか撮れないので、内側に近い幅 820pt で並べて縮めて撮る
            GeometryReader { geo in
                let target: CGFloat = 820
                let scale = geo.size.width / target
                content
                    .environment(\.horizontalSizeClass, .regular)
                    .frame(width: target, height: geo.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
            }
        } else {
            content
        }
    }
}

/// 起動の仕方：ふつう・撮影（-screenshotScene <名前>）・デモ（-demo）・UI テスト（-uiTestFresh）。
/// 撮影とデモは見本のデータで動かし、保存されたデータを書き換えない
@MainActor
enum Launch {
    /// 撮る画面の名前。後ろに _ja を付けると日本語で撮る（CI のシミュレータは英語のため）
    static var scene: String? {
        var value = UserDefaults.standard.string(forKey: "screenshotScene") ?? ""
        if value.hasSuffix("_ja") { value = String(value.dropLast(3)) }
        return value.isEmpty || value == "launch" ? nil : value
    }

    static var forcesJapanese: Bool {
        UserDefaults.standard.string(forKey: "screenshotScene")?.hasSuffix("_ja") ?? false
    }

    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    static var isFreshUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestFresh") }

    static let shared: AppModel = makeModel()

    /// 撮影の日（決まった日にして、今日の湖が毎回同じになるように）
    static func stageDate() -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 21, minute: 0)) ?? Date()
    }

    static func makeModel() -> AppModel {
        Lang.forcedJapanese = forcesJapanese
        if isFreshUITest {
            // シートの出入りの動きを止める（閉じかけのシートの下で、主なボタンが「押せない」と判定されないように）
            UIView.setAnimationsEnabled(false)
            let model = AppModel(persists: false, now: stageDate())
            model.soundOn = false
            model.calm = true
            return model
        }
        guard isDemo || scene != nil else { return AppModel() }
        let model = AppModel(persists: false, now: stageDate())
        model.still = scene != nil
        let name = scene ?? ""
        model.onboarded = !name.hasPrefix("onboarding")
        model.onboardingPage = name == "onboarding2" ? 1 : (name == "onboarding3" ? 2 : 0)
        if name != "empty" && !name.hasPrefix("onboarding") {
            model.save = sampleSave(model)
        }
        if isDemo { model.save.tutorialDone = true }
        return model
    }

    /// 見本：遊んで 6 日目くらい
    static func sampleSave(_ model: AppModel) -> SaveData {
        var s = SaveData()
        s.streak = 5
        s.bestStreak = 7
        s.lastDaily = model.yesterday
        s.tutorialDone = true
        s.fishTotal = 412
        s.bootsTotal = 37
        s.playedTotal = 21
        s.bestLakes = 6
        s.bestScore = 2140
        s.handsMade = [.high, .pair, .twoPair, .three, .straight, .flush, .fullHouse]
        s.biggest = [.trout: 9, .bass: 8, .catfish: 10, .carp: 9]
        s.luresSeen = Set(Lure.free.prefix(17).map(\.id))
        for (i, lakes) in [3, 5, 0, 6, 4, 7].enumerated() where lakes > 0 {
            let day = Days.offset(model.now, days: -(6 - i), calendar: model.calendar)
            s.days[day] = DayRecord(lakes: lakes, score: lakes * 260 + 90, best: lakes >= 6 ? .flush : .three)
        }
        return s
    }

    /// 上手な解き手で、決まった湖の最初まで進める
    static func advance(_ model: AppModel, to lake: Int, kind: RunKind? = nil) {
        var run = RunState(kind: kind ?? .daily(model.today), seed: Days.seed(model.today), lakeCount: lake >= Lake.freeCount ? Lake.count : Lake.freeCount,
                           proPool: lake >= Lake.freeCount)
        var solver = Solver(smart: true)
        var steps = 0
        while run.lakeIndex < lake && !run.finished && steps < 4000 {
            solver.step(&run)
            steps += 1
        }
        // 届かなかった種でも撮れるように、その湖から始める
        if run.finished || run.lakeIndex < lake {
            let keep = run.lureIDs
            run = RunState(kind: run.kind, seed: run.seed &+ 1, lakeCount: run.lakeCount, proPool: run.proPool)
            run.lureIDs = keep
            run.lakeIndex = lake
        }
        model.begin(run)
        model.banner = nil
    }

    /// 5 匹そろえる（上手な解き手の場所で）
    static func fillHand(_ model: AppModel) {
        var solver = Solver(smart: true)
        while model.run.phase == .casting {
            model.cast(solver.chooseSpot(model.run))
        }
    }

    static func run(_ model: AppModel) async {
        if isDemo {
            await Demo.play(model)
            return
        }
        guard let scene else { return }
        if scene.hasPrefix("onboarding") { return }
        switch scene {
        case "play":
            advance(model, to: 1)
            model.cast(.pier)
            model.cast(.deep)
            model.cast(.shallows)
        case "decide":
            advance(model, to: 2)
            fillHand(model)
            var solver = Solver(smart: true)
            if let plan = solver.chooseDiscard(model.run) { model.run.marked = plan }
            model.banner = model.hint()
        case "reveal", "wide":
            advance(model, to: 3)
            fillHand(model)
            if scene == "reveal" { model.showdown() } else { model.banner = model.hint() }
        case "shop":
            advance(model, to: 2)
            var solver = Solver(smart: true)
            var steps = 0
            while model.run.phase != .shop && !model.run.finished && steps < 400 {
                solver.step(&model.run)
                steps += 1
            }
            model.banner = trf("%@ を超えた！ 釣具屋で札を 1 枚", "%@ cleared! Pick a lure", model.run.lake.name)
        case "late":
            advance(model, to: 6)
            fillHand(model)
            model.banner = model.hint()
        case "pro":
            model.forcePro = true
            model.floatStyle = 1
            advance(model, to: 11, kind: .free)
            if model.run.lureIDs.count < 3 { model.run.lureIDs = ["minnow.blue", "fly.two", "spoon.silver", "rod.ruler", "jig.flush2"] }
            fillHand(model)
            model.banner = model.hint()
        case "result":
            advance(model, to: 0)
            var solver = Solver(smart: true)
            var steps = 0
            while !model.run.finished && steps < 4000 {
                solver.step(&model.run)
                steps += 1
            }
            model.finishRun()
        case "book": model.activeSheet = .book
        case "days": model.activeSheet = .days
        case "settings": model.activeSheet = .settings
        case "paywall": model.activeSheet = .paywall
        case "howto": model.activeSheet = .howto
        default: break
        }
    }
}

/// デモの再生（YouTube の録画用。人の操作なしで約 20 秒）
/// ホームの見本 → 今日の湖 → 深みと桟橋に投げて 5 匹 → いらない魚を逃がして投げ直し → 勝負（点が跳ねる）→ 何回か勝負 → 釣具屋 → 次の湖
@MainActor
enum Demo {
    static func play(_ model: AppModel) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
        model.soundOn = true
        model.onboarded = true
        await wait(2.0)
        model.startDaily()
        await wait(0.8)
        var solver = Solver(smart: true)
        var hands = 0
        let start = Date()
        while !model.run.finished && Date().timeIntervalSince(start) < 17 {
            switch model.run.phase {
            case .casting:
                model.cast(solver.chooseSpot(model.run))
                await wait(0.35)
            case .deciding:
                if let plan = solver.chooseDiscard(model.run) {
                    for i in plan.sorted() {
                        model.toggle(i)
                        await wait(0.2)
                    }
                    await wait(0.3)
                    model.redraw()
                    await wait(0.3)
                } else {
                    model.showdown()
                    hands += 1
                    // 点の見せ方を待つ
                    while model.reveal != nil { await wait(0.1) }
                    await wait(0.3)
                }
            case .shop:
                await wait(0.8)
                if let id = solver.chooseLure(model.run) { model.take(id) } else { model.skipShop() }
                await wait(0.8)
            case .won, .lost:
                break
            }
        }
        if model.run.finished && model.summary == nil { model.finishRun() }
    }
}
