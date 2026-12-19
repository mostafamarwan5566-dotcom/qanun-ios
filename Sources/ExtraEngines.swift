import Foundation

// MARK: - Shared helpers for the extra games

struct GridPoint: Equatable {
    let r: Int
    let c: Int
}

// MARK: - Mirrors (laser puzzle)

enum LaserCell: Equatable {
    case empty
    case wall
    case mirror(Bool) // true = "/", false = "\"
    case emitter(Int) // 0 up, 1 right, 2 down, 3 left
    case target
}

struct BeamResult: Equatable {
    let path: [GridPoint]
    let hitTarget: Bool
}

let laserDirs = [(-1, 0), (0, 1), (1, 0), (0, -1)]

func slashNext(_ dir: Int) -> Int {
    switch dir {
    case 0: return 1
    case 1: return 0
    case 2: return 3
    default: return 2
    }
}

func backslashNext(_ dir: Int) -> Int {
    switch dir {
    case 0: return 3
    case 3: return 0
    case 1: return 2
    default: return 1
    }
}

func traceBeam(cells: [LaserCell], size: Int, emitter: Int) -> BeamResult {
    guard emitter >= 0, emitter < cells.count, case .emitter(let startDir) = cells[emitter] else {
        return BeamResult(path: [], hitTarget: false)
    }

    var r = emitter / size
    var c = emitter % size
    var dir = startDir
    var path: [GridPoint] = [GridPoint(r: r, c: c)]
    var steps = 0

    while steps < 400 {
        steps += 1
        r += laserDirs[dir].0
        c += laserDirs[dir].1
        guard r >= 0, r < size, c >= 0, c < size else { break }
        path.append(GridPoint(r: r, c: c))

        switch cells[r * size + c] {
        case .wall:
            return BeamResult(path: path, hitTarget: false)
        case .target:
            return BeamResult(path: path, hitTarget: true)
        case .mirror(let slash):
            dir = slash ? slashNext(dir) : backslashNext(dir)
        default:
            break
        }
    }

    return BeamResult(path: path, hitTarget: false)
}

struct MirrorPuzzle {
    let size: Int
    let cells: [LaserCell]
    let solution: [Int: Bool]
    let emitterIndex: Int
    let targetIndex: Int
    let level: Int
}

struct MirrorGenerator {
    private var rng: SeededRNG

    init(seed: UInt64) {
        rng = SeededRNG(seed: seed)
    }

    mutating func next(level: Int) -> MirrorPuzzle {
        let size = level <= 3 ? 6 : (level <= 8 ? 7 : 8)
        let turns = min(6, 2 + level / 3)

        for _ in 0..<100 {
            if let puzzle = build(size: size, turns: turns, level: level) {
                return puzzle
            }
        }

        return fallback(size: size, level: level)
    }

    private mutating func build(size: Int, turns: Int, level: Int) -> MirrorPuzzle? {
        var cells = [LaserCell](repeating: .empty, count: size * size)
        var pathCells = Set<Int>()

        let side = Int.random(in: 0..<4, using: &rng)
        var er = 0
        var ec = 0
        var dir = 0
        switch side {
        case 0:
            er = 0
            ec = Int.random(in: 1..<(size - 1), using: &rng)
            dir = 2
        case 1:
            er = size - 1
            ec = Int.random(in: 1..<(size - 1), using: &rng)
            dir = 0
        case 2:
            er = Int.random(in: 1..<(size - 1), using: &rng)
            ec = 0
            dir = 1
        default:
            er = Int.random(in: 1..<(size - 1), using: &rng)
            ec = size - 1
            dir = 3
        }

        let emitterIndex = er * size + ec
        cells[emitterIndex] = .emitter(dir)
        pathCells.insert(emitterIndex)

        var r = er
        var c = ec
        var solution: [Int: Bool] = [:]
        var targetIndex = -1

        for segment in 0...turns {
            let length = Int.random(in: 2...4, using: &rng)
            for step in 0..<length {
                r += laserDirs[dir].0
                c += laserDirs[dir].1
                guard r >= 0, r < size, c >= 0, c < size else { return nil }
                let index = r * size + c
                guard cells[index] == .empty, !pathCells.contains(index) else { return nil }

                if segment == turns && step == length - 1 {
                    cells[index] = .target
                    targetIndex = index
                }
                pathCells.insert(index)
            }

            if segment < turns {
                let index = r * size + c
                guard cells[index] == .empty else { return nil }

                // At the end of a segment we might be on a cell that we already
                // marked as part of the path; placing a mirror there is fine as
                // long as it is not the emitter and not the target.
                guard index != emitterIndex, index != targetIndex else { return nil }

                let newDir: Int
                if Bool.random(using: &rng) {
                    newDir = (dir + 1) % 4
                } else {
                    newDir = (dir + 3) % 4
                }
                let orientation = slashNext(dir) == newDir
                cells[index] = .mirror(orientation)
                solution[index] = orientation
                dir = newDir
            }
        }

        guard targetIndex >= 0 else { return nil }
        guard traceBeam(cells: cells, size: size, emitter: emitterIndex).hitTarget else { return nil }

        // Walls only on cells the solved beam never touches.
        let wallCount = min(7, 1 + size / 2)
        var attempts = 0
        var placedWalls = 0
        while placedWalls < wallCount && attempts < 80 {
            attempts += 1
            let index = Int.random(in: 0..<(size * size), using: &rng)
            if cells[index] == .empty && !pathCells.contains(index) && index != emitterIndex && index != targetIndex {
                cells[index] = .wall
                placedWalls += 1
            }
        }

        // Scramble the mirrors so the puzzle starts unsolved.
        var scrambled = cells
        for index in solution.keys {
            scrambled[index] = .mirror(Bool.random(using: &rng))
        }

        if traceBeam(cells: scrambled, size: size, emitter: emitterIndex).hitTarget {
            if let first = solution.keys.sorted().first, case .mirror(let value) = scrambled[first] {
                scrambled[first] = .mirror(!value)
            }
        }

        guard !traceBeam(cells: scrambled, size: size, emitter: emitterIndex).hitTarget else {
            return nil
        }

        return MirrorPuzzle(
            size: size,
            cells: scrambled,
            solution: solution,
            emitterIndex: emitterIndex,
            targetIndex: targetIndex,
            level: level
        )
    }

    private func fallback(size: Int, level: Int) -> MirrorPuzzle {
        let side = max(4, size)
        var cells = [LaserCell](repeating: .empty, count: side * side)
        let emitter = 0
        let mirror = 2 * side
        let target = 2 * side + 3
        cells[emitter] = .emitter(2)
        cells[mirror] = .mirror(true) // scrambled: should be false
        cells[target] = .target
        return MirrorPuzzle(
            size: side,
            cells: cells,
            solution: [mirror: false],
            emitterIndex: emitter,
            targetIndex: target,
            level: level
        )
    }
}

// MARK: - Weights (balance deduction)

struct WeightComparison: Equatable {
    let left: [Int]
    let right: [Int]
}

struct WeightPuzzle {
    let shapes: [Int]
    let colors: [Int]
    let comparisons: [WeightComparison]
    let weights: [Int]
    let answerIndex: Int
    let askHeaviest: Bool
    let level: Int
}

struct WeightGenerator {
    private var rng: SeededRNG

    init(seed: UInt64) {
        rng = SeededRNG(seed: seed)
    }

    mutating func next(level: Int) -> WeightPuzzle {
        let maxComparisons = min(5, 2 + level / 4)
        let minComparisons = min(2, maxComparisons)

        for _ in 0..<120 {
            if let puzzle = build(level: level, minComparisons: minComparisons, maxComparisons: maxComparisons) {
                return puzzle
            }
        }

        return fallback(level: level)
    }

    private mutating func build(level: Int, minComparisons: Int, maxComparisons: Int) -> WeightPuzzle? {
        let shapePool = Array(Array(0..<8).shuffled(using: &rng).prefix(4))
        let colorPool = Array(Array(0..<10).shuffled(using: &rng).prefix(4))
        let weights = Array(Array(1...8).shuffled(using: &rng).prefix(4))
        let askHeaviest = Bool.random(using: &rng)

        // Enumerate all shape multisets of 1...4 items.
        struct Combo {
            let counts: [Int]
            let items: [Int]
            let sum: Int
        }

        var combos: [Combo] = []
        for a in 0...4 {
            for b in 0...4 {
                for c in 0...4 {
                    for d in 0...4 {
                        let total = a + b + c + d
                        if total < 1 || total > 4 { continue }
                        let counts = [a, b, c, d]
                        let sum = a * weights[0] + b * weights[1] + c * weights[2] + d * weights[3]
                        var items: [Int] = []
                        for shape in 0..<4 {
                            for _ in 0..<counts[shape] { items.append(shape) }
                        }
                        combos.append(Combo(counts: counts, items: items, sum: sum))
                    }
                }
            }
        }

        var bySum: [Int: [Combo]] = [:]
        for combo in combos { bySum[combo.sum, default: []].append(combo) }

        var candidates: [WeightComparison] = []
        let leftCandidates = combos.filter { $0.items.count >= 2 && $0.items.count <= 4 }.shuffled(using: &rng)
        for left in leftCandidates {
            let rightOptions = (bySum[left.sum] ?? []).filter { $0.counts != left.counts && $0.items.count >= 1 && $0.items.count <= 4 }
            if let right = rightOptions.randomElement(using: &rng) {
                let comparison = WeightComparison(left: left.items, right: right.items)
                if !candidates.contains(comparison) {
                    candidates.append(comparison)
                }
            }
            if candidates.count >= 30 { break }
        }

        guard !candidates.isEmpty else { return nil }
        candidates.shuffle(using: &rng)

        var chosen: [WeightComparison] = []
        for comparison in candidates {
            chosen.append(comparison)
            if chosen.count >= minComparisons, isUnique(chosen, askHeaviest: askHeaviest) {
                break
            }
            if chosen.count >= maxComparisons { break }
        }

        guard chosen.count >= minComparisons, isUnique(chosen, askHeaviest: askHeaviest) else {
            return nil
        }

        let answerIndex: Int
        if askHeaviest {
            answerIndex = weights.enumerated().max(by: { $0.element < $1.element })?.offset ?? 0
        } else {
            answerIndex = weights.enumerated().min(by: { $0.element < $1.element })?.offset ?? 0
        }

        return WeightPuzzle(
            shapes: shapePool,
            colors: colorPool,
            comparisons: chosen,
            weights: weights,
            answerIndex: answerIndex,
            askHeaviest: askHeaviest,
            level: level
        )
    }

    private func isUnique(_ comparisons: [WeightComparison], askHeaviest: Bool) -> Bool {
        var answer: Int?
        for w0 in 1...8 {
            for w1 in 1...8 where w1 != w0 {
                for w2 in 1...8 where w2 != w0 && w2 != w1 {
                    for w3 in 1...8 where w3 != w0 && w3 != w1 && w3 != w2 {
                        let weights = [w0, w1, w2, w3]
                        if !satisfies(comparisons, weights: weights) { continue }
                        let best: Int
                        if askHeaviest {
                            best = weights.enumerated().max(by: { $0.element < $1.element })?.offset ?? 0
                        } else {
                            best = weights.enumerated().min(by: { $0.element < $1.element })?.offset ?? 0
                        }
                        if let answer = answer {
                            if answer != best { return false }
                        } else {
                            answer = best
                        }
                    }
                }
            }
        }
        return answer != nil
    }

    private func satisfies(_ comparisons: [WeightComparison], weights: [Int]) -> Bool {
        for comparison in comparisons {
            let leftSum = comparison.left.reduce(0) { $0 + weights[$1] }
            let rightSum = comparison.right.reduce(0) { $0 + weights[$1] }
            if leftSum != rightSum { return false }
        }
        return true
    }

    private func fallback(level: Int) -> WeightPuzzle {
        let shapes = [0, 1, 2, 3]
        let colors = [0, 1, 2, 3]
        let weights = [4, 3, 2, 1]
        let comparisons = [
            WeightComparison(left: [0], right: [1, 3]),
            WeightComparison(left: [0], right: [2, 2])
        ]
        return WeightPuzzle(
            shapes: shapes,
            colors: colors,
            comparisons: comparisons,
            weights: weights,
            answerIndex: 0,
            askHeaviest: true,
            level: level
        )
    }
}

// MARK: - Pulse (memory + mental transformation)

indirect enum PulseTransform: Equatable {
    case rotate(Int)
    case mirrorH
    case mirrorV
    case shift(dr: Int, dc: Int)
    case invert
    case compose(PulseTransform, PulseTransform)

    var text: String {
        switch self {
        case .rotate(let k):
            switch k {
            case 1: return "دوّر النمط 90° مع عقارب الساعة"
            case 2: return "دوّر النمط 180°"
            default: return "دوّر النمط 90° عكس عقارب الساعة"
            }
        case .mirrorH: return "اعكس النمط من فوق لتحت"
        case .mirrorV: return "اعكس النمط من الشمال لليمين"
        case .shift(let dr, let dc):
            var parts: [String] = []
            if dr > 0 { parts.append("\(dr) لتحت") }
            if dr < 0 { parts.append("\(-dr) لفوق") }
            if dc > 0 { parts.append("\(dc) لليمين") }
            if dc < 0 { parts.append("\(-dc) للشمال") }
            return "حرّك النمط \(parts.joined(separator: " و")) مع الالتفاف"
        case .invert: return "اقلب النمط: الممتلئ يفضى والفاضي يتملي"
        case .compose(let first, let second):
            return "\(first.text)، وبعدين \(second.text)"
        }
    }

    func apply(_ pattern: Set<Int>, size: Int) -> Set<Int> {
        switch self {
        case .compose(let first, let second):
            return second.apply(first.apply(pattern, size: size), size: size)

        case .invert:
            let all = Set(0..<(size * size))
            return all.subtracting(pattern)

        case .rotate(let k):
            var current = pattern
            let steps = ((k % 4) + 4) % 4
            for _ in 0..<steps {
                var next = Set<Int>()
                for index in current {
                    let r = index / size
                    let c = index % size
                    let nr = c
                    let nc = size - 1 - r
                    next.insert(nr * size + nc)
                }
                current = next
            }
            return current

        case .mirrorH:
            var next = Set<Int>()
            for index in pattern {
                let r = index / size
                let c = index % size
                next.insert((size - 1 - r) * size + c)
            }
            return next

        case .mirrorV:
            var next = Set<Int>()
            for index in pattern {
                let r = index / size
                let c = index % size
                next.insert(r * size + (size - 1 - c))
            }
            return next

        case .shift(let dr, let dc):
            var next = Set<Int>()
            for index in pattern {
                let r = index / size
                let c = index % size
                let nr = ((r + dr) % size + size) % size
                let nc = ((c + dc) % size + size) % size
                next.insert(nr * size + nc)
            }
            return next
        }
    }
}

struct PulsePuzzle {
    let size: Int
    let pattern: Set<Int>
    let transform: PulseTransform
    let answer: Set<Int>
    let previewSeconds: Double
    let level: Int
}

struct PulseGenerator {
    private var rng: SeededRNG
    private var lastTransformKey = ""

    init(seed: UInt64) {
        rng = SeededRNG(seed: seed)
    }

    mutating func next(level: Int) -> PulsePuzzle {
        let size = level < 6 ? 4 : 5
        let filled = min(size * size / 2 + 1, 5 + level / 2)
        let preview = max(1.9, 4.2 - Double(level) * 0.12)

        for _ in 0..<80 {
            let transform = makeTransform(level: level, size: size)
            let key = "\(transform)"
            if key == lastTransformKey { continue }

            var pattern = Set<Int>()
            while pattern.count < filled {
                pattern.insert(Int.random(in: 0..<(size * size), using: &rng))
            }

            let answer = transform.apply(pattern, size: size)
            if answer == pattern { continue }
            if answer.isEmpty { continue }

            lastTransformKey = key
            return PulsePuzzle(
                size: size,
                pattern: pattern,
                transform: transform,
                answer: answer,
                previewSeconds: preview,
                level: level
            )
        }

        let fallbackPattern: Set<Int> = [0, 1, 5, 6, 10]
        let transform = PulseTransform.rotate(1)
        return PulsePuzzle(
            size: 4,
            pattern: fallbackPattern,
            transform: transform,
            answer: transform.apply(fallbackPattern, size: 4),
            previewSeconds: preview,
            level: level
        )
    }

    private mutating func makeTransform(level: Int, size: Int) -> PulseTransform {
        let simple: [PulseTransform] = [
            .rotate(1), .rotate(2), .rotate(3), .mirrorH, .mirrorV,
            .shift(dr: 0, dc: 1), .shift(dr: 1, dc: 0), .shift(dr: 0, dc: -1), .shift(dr: -1, dc: 0),
            .invert
        ]

        if level >= 7 && Bool.random(using: &rng) {
            let firstOptions: [PulseTransform] = [.rotate(1), .rotate(3), .mirrorH, .mirrorV]
            let secondOptions: [PulseTransform] = [
                .mirrorH, .mirrorV, .invert,
                .shift(dr: 0, dc: 1), .shift(dr: 1, dc: 0),
                .rotate(1), .rotate(2), .rotate(3)
            ]
            let first = firstOptions.randomElement(using: &rng) ?? .rotate(1)
            let second = secondOptions.randomElement(using: &rng) ?? .mirrorH
            return .compose(first, second)
        }

        return simple.randomElement(using: &rng) ?? .rotate(1)
    }
}

// MARK: - Trick (fast inhibition game)

enum TrickRule: String, CaseIterable {
    case sameColor
    case sameShape
    case diffColor
    case diffShape

    var prompt: String {
        switch self {
        case .sameColor: return "اضغط على الكارت اللي لونه نفس لون الهدف — متغلطش وتختار نفس الشكل!"
        case .sameShape: return "اضغط على الكارت اللي شكله نفس شكل الهدف — متغلطش وتختار نفس اللون!"
        case .diffColor: return "اضغط على الكارت الوحيد اللي لونه مختلف عن التلاتة التانية"
        case .diffShape: return "اضغط على الكارت الوحيد اللي شكله مختلف عن التلاتة التانية"
        }
    }

    var needsTarget: Bool {
        self == .sameColor || self == .sameShape
    }
}

struct TrickCard: Equatable {
    let shape: Int
    let color: Int
}

struct TrickRound {
    let rule: TrickRule
    let target: TrickCard?
    let cards: [TrickCard]
    let answer: Int
}

struct TrickGenerator {
    private var rng: SeededRNG
    private var lastRule: TrickRule?

    init(seed: UInt64) {
        rng = SeededRNG(seed: seed)
    }

    mutating func next(level: Int) -> TrickRound {
        var rules = TrickRule.allCases
        if let last = lastRule, rules.count > 1 {
            rules.removeAll { $0 == last }
        }
        let rule = rules.randomElement(using: &rng) ?? .sameColor
        lastRule = rule

        let shapePool = Array(Array(0..<8).shuffled(using: &rng).prefix(4))
        let colorPool = Array(Array(0..<10).shuffled(using: &rng).prefix(4))

        var cards: [TrickCard] = []
        var target: TrickCard?
        var answer = 0

        switch rule {
        case .sameColor:
            let targetShape = shapePool[0]
            let targetColor = colorPool[0]
            target = TrickCard(shape: targetShape, color: targetColor)
            let otherShapes = shapePool.filter { $0 != targetShape }
            let correctShape = otherShapes.randomElement(using: &rng) ?? shapePool[1]
            cards.append(TrickCard(shape: correctShape, color: targetColor))
            for index in 1..<4 {
                cards.append(TrickCard(shape: shapePool.randomElement(using: &rng) ?? 0, color: colorPool[index]))
            }
            cards.shuffle(using: &rng)
            answer = cards.firstIndex { $0.color == targetColor } ?? 0

        case .sameShape:
            let targetShape = shapePool[0]
            let targetColor = colorPool[0]
            target = TrickCard(shape: targetShape, color: targetColor)
            let otherColors = colorPool.filter { $0 != targetColor }
            let correctColor = otherColors.randomElement(using: &rng) ?? colorPool[1]
            cards.append(TrickCard(shape: targetShape, color: correctColor))
            for index in 1..<4 {
                cards.append(TrickCard(shape: shapePool[index], color: colorPool.randomElement(using: &rng) ?? 0))
            }
            cards.shuffle(using: &rng)
            answer = cards.firstIndex { $0.shape == targetShape } ?? 0

        case .diffColor:
            let mainColor = colorPool[0]
            let oddColor = colorPool[1]
            for _ in 0..<3 {
                cards.append(TrickCard(shape: shapePool.randomElement(using: &rng) ?? 0, color: mainColor))
            }
            cards.append(TrickCard(shape: shapePool.randomElement(using: &rng) ?? 0, color: oddColor))
            cards.shuffle(using: &rng)
            answer = cards.firstIndex { $0.color == oddColor } ?? 0

        case .diffShape:
            let mainShape = shapePool[0]
            let oddShape = shapePool[1]
            for _ in 0..<3 {
                cards.append(TrickCard(shape: mainShape, color: colorPool.randomElement(using: &rng) ?? 0))
            }
            cards.append(TrickCard(shape: oddShape, color: colorPool.randomElement(using: &rng) ?? 0))
            cards.shuffle(using: &rng)
            answer = cards.firstIndex { $0.shape == oddShape } ?? 0
        }

        return TrickRound(rule: rule, target: target, cards: cards, answer: answer)
    }
}
