import Foundation
import SwiftUI

enum GameMode: Equatable {
    case endless
    case daily(key: String)
    case practice(tier: Int)
}

struct GameConfig: Identifiable {
    let id = UUID()
    let mode: GameMode
    let title: String
}

enum GameOutcome: Equatable {
    case answering
    case correct
    case wrong
    case timeout
    case gameOver
}

enum DailyKey {
    static func today() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: Date())
    }

    static func display(_ key: String) -> String {
        let input = DateFormatter()
        input.calendar = Calendar(identifier: .gregorian)
        input.locale = Locale(identifier: "en_US_POSIX")
        input.dateFormat = "yyyyMMdd"
        guard let date = input.date(from: key) else { return key }
        let output = DateFormatter()
        output.calendar = Calendar(identifier: .gregorian)
        output.locale = Locale(identifier: "ar_EG")
        output.dateFormat = "d MMMM yyyy"
        return output.string(from: date)
    }
}

final class ProgressStore: ObservableObject {
    static let shared = ProgressStore()

    @Published private(set) var bestScore: Int
    @Published private(set) var bestLevel: Int
    @Published private(set) var totalSolved: Int
    @Published private(set) var bestStreak: Int
    @Published private(set) var discovered: Set<String>
    @Published private(set) var dailyScores: [String: Int]
    @Published private(set) var mirrorStars: [String: Int]

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let bestScore = "qanun.bestScore"
        static let bestLevel = "qanun.bestLevel"
        static let totalSolved = "qanun.totalSolved"
        static let bestStreak = "qanun.bestStreak"
        static let discovered = "qanun.discovered"
        static let daily = "qanun.dailyScores"
        static let mirrorStars = "qanun.mirrorStars"
    }

    private init() {
        bestScore = defaults.integer(forKey: Keys.bestScore)
        bestLevel = defaults.integer(forKey: Keys.bestLevel)
        totalSolved = defaults.integer(forKey: Keys.totalSolved)
        bestStreak = defaults.integer(forKey: Keys.bestStreak)
        discovered = Set(defaults.stringArray(forKey: Keys.discovered) ?? [])
        if let saved = defaults.dictionary(forKey: Keys.daily) as? [String: Int] {
            dailyScores = saved
        } else {
            dailyScores = [:]
        }
        if let savedStars = defaults.dictionary(forKey: Keys.mirrorStars) as? [String: Int] {
            mirrorStars = savedStars
        } else {
            mirrorStars = [:]
        }
    }

    func mirrorStars(chapter: Int, level: Int) -> Int {
        mirrorStars[MirrorCampaign.key(chapter: chapter, level: level)] ?? 0
    }

    func isMirrorLevelUnlocked(chapter: Int, level: Int) -> Bool {
        let index = chapter * MirrorCampaign.levelsPerChapter + level
        if index <= 1 { return true }
        if level > 1 {
            return mirrorStars(chapter: chapter, level: level - 1) > 0
        }
        return chapter > 0 && mirrorStars(chapter: chapter - 1, level: MirrorCampaign.levelsPerChapter) > 0
    }

    func recordMirrorResult(chapter: Int, level: Int, stars: Int, moves: Int) {
        let key = MirrorCampaign.key(chapter: chapter, level: level)
        var updated = mirrorStars
        if stars > (updated[key] ?? 0) {
            updated[key] = stars
            mirrorStars = updated
            defaults.set(updated, forKey: Keys.mirrorStars)
        }
    }

    var totalMirrorStars: Int {
        mirrorStars.values.reduce(0, +)
    }

    var completedMirrorLevels: Int {
        mirrorStars.values.filter { $0 > 0 }.count
    }

    func recordDiscovered(_ family: RuleFamily) {
        guard !discovered.contains(family.rawValue) else { return }
        discovered = discovered.union([family.rawValue])
        defaults.set(Array(discovered), forKey: Keys.discovered)
    }

    func recordSolved(rule: Rule, streak: Int) {
        totalSolved += 1
        if streak > bestStreak { bestStreak = streak }
        discovered = discovered.union([rule.family.rawValue])
        defaults.set(totalSolved, forKey: Keys.totalSolved)
        defaults.set(bestStreak, forKey: Keys.bestStreak)
        defaults.set(Array(discovered), forKey: Keys.discovered)
    }

    func recordRun(score: Int, level: Int) {
        if score > bestScore {
            bestScore = score
            defaults.set(bestScore, forKey: Keys.bestScore)
        }
        if level > bestLevel {
            bestLevel = level
            defaults.set(bestLevel, forKey: Keys.bestLevel)
        }
    }

    func recordDaily(key: String, score: Int) {
        var updated = dailyScores
        if score > (updated[key] ?? 0) {
            updated[key] = score
            dailyScores = updated
            defaults.set(updated, forKey: Keys.daily)
        }
    }

    func dailyBest(for key: String) -> Int {
        dailyScores[key] ?? 0
    }
}

final class GameSession: ObservableObject {
    @Published var puzzle: Puzzle
    @Published var level: Int = 1
    @Published var score: Int = 0
    @Published var streak: Int = 0
    @Published var hearts: Int = 3
    @Published var timeRemaining: Double
    @Published var timeLimit: Double
    @Published var selected: Int?
    @Published var outcome: GameOutcome = .answering
    @Published var hintShown = false
    @Published var gained = 0

    let mode: GameMode
    private var generator: PuzzleGenerator
    private let store = ProgressStore.shared

    init(mode: GameMode) {
        self.mode = mode
        let seed = GameSession.seed(for: mode)
        var generator: PuzzleGenerator
        if case .practice(let tier) = mode {
            generator = PuzzleGenerator(seed: seed, tierOverride: tier)
        } else {
            generator = PuzzleGenerator(seed: seed)
        }
        let first = generator.nextPuzzle(level: 1)
        self.generator = generator
        self.puzzle = first
        self.timeLimit = first.timeLimit
        self.timeRemaining = first.timeLimit
    }

    private static func seed(for mode: GameMode) -> UInt64 {
        switch mode {
        case .endless:
            return UInt64.random(in: 1...UInt64.max)
        case .daily(let key):
            return UInt64(key) ?? 20260101
        case .practice:
            return UInt64.random(in: 1...UInt64.max)
        }
    }

    var isPractice: Bool {
        if case .practice = mode { return true }
        return false
    }

    var isTimed: Bool { !isPractice }

    var dailyKey: String? {
        if case .daily(let key) = mode { return key }
        return nil
    }

    var modeTitle: String {
        switch mode {
        case .endless: return "التحدي اللانهائي"
        case .daily: return "تحدي اليوم"
        case .practice: return "المختبر"
        }
    }

    func tick(_ delta: Double) {
        guard isTimed, outcome == .answering else { return }
        timeRemaining = max(0, timeRemaining - delta)
        if timeRemaining <= 0 {
            fail(timeout: true)
        }
    }

    func choose(_ index: Int) {
        guard outcome == .answering, index >= 0, index < puzzle.options.count else { return }
        selected = index
        if index == puzzle.answerIndex {
            succeed()
        } else {
            fail(timeout: false)
        }
    }

    func revealHint() {
        guard outcome == .answering, !hintShown else { return }
        hintShown = true
    }

    func advance() {
        guard outcome == .correct || outcome == .wrong || outcome == .timeout else { return }
        level += 1
        selected = nil
        hintShown = false
        gained = 0
        outcome = .answering
        let next = generator.nextPuzzle(level: level)
        puzzle = next
        timeLimit = next.timeLimit
        timeRemaining = next.timeLimit
    }

    func restart() {
        let seed = GameSession.seed(for: mode)
        if case .practice(let tier) = mode {
            generator = PuzzleGenerator(seed: seed, tierOverride: tier)
        } else {
            generator = PuzzleGenerator(seed: seed)
        }
        level = 1
        score = 0
        streak = 0
        hearts = 3
        selected = nil
        outcome = .answering
        hintShown = false
        gained = 0
        let first = generator.nextPuzzle(level: 1)
        puzzle = first
        timeLimit = first.timeLimit
        timeRemaining = first.timeLimit
    }

    private func succeed() {
        let base = 12 + puzzle.level * 2
        let timeBonus = isTimed ? Int((timeRemaining / max(1, timeLimit)) * 15) : 0
        let combo = 1.0 + Double(min(streak, 10)) * 0.1
        let accuracy = (isTimed && hintShown) ? 0.5 : 1.0
        gained = max(1, Int(Double(base + timeBonus) * combo * accuracy))
        score += gained
        streak += 1
        outcome = .correct
        if isPractice {
            store.recordDiscovered(puzzle.rule.family)
        } else {
            store.recordSolved(rule: puzzle.rule, streak: streak)
            store.recordRun(score: score, level: puzzle.level)
        }
    }

    private func fail(timeout: Bool) {
        streak = 0
        if isTimed {
            hearts = max(0, hearts - 1)
            if hearts == 0 {
                outcome = .gameOver
                store.recordRun(score: score, level: puzzle.level)
                if let key = dailyKey {
                    store.recordDaily(key: key, score: score)
                }
            } else {
                outcome = timeout ? .timeout : .wrong
            }
        } else {
            outcome = timeout ? .timeout : .wrong
        }
    }
}
