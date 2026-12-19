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
    case mirror(Int) // 0 = "/", 1 = "\"
    case splitter(Bool) // true = "/" orientation (reflected branch turns like "/"), straight branch passes
    case emitter(Int, Int) // direction (0 up, 1 right, 2 down, 3 left), color
    case target(Int) // color
}

struct BeamSegment: Equatable {
    let from: GridPoint
    let to: GridPoint
    let color: Int
}

struct BeamResult: Equatable {
    let segments: [BeamSegment]
    let hitTargets: Set<Int>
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

func mirrorNext(state: Int, incoming: Int) -> Int {
    state == 0 ? slashNext(incoming) : backslashNext(incoming)
}

func traceBeams(cells: [LaserCell], size: Int) -> BeamResult {
    var queue: [(r: Int, c: Int, dir: Int, color: Int)] = []
    var segments: [BeamSegment] = []
    var hit = Set<Int>()
    var visited = Set<Int>()

    for index in 0..<cells.count {
        if case .emitter(let dir, let color) = cells[index] {
            queue.append((index / size, index % size, dir, color))
        }
    }

    func push(_ r: Int, _ c: Int, _ dir: Int, _ color: Int) {
        let key = (((r * size + c) * 4 + dir) * 4) + (color % 4)
        if visited.contains(key) { return }
        visited.insert(key)
        queue.append((r, c, dir, color))
    }

    var steps = 0
    while !queue.isEmpty && steps < 6000 {
        steps += 1
        let ray = queue.removeFirst()
        let nr = ray.r + laserDirs[ray.dir].0
        let nc = ray.c + laserDirs[ray.dir].1
        guard nr >= 0, nr < size, nc >= 0, nc < size else { continue }

        segments.append(
            BeamSegment(
                from: GridPoint(r: ray.r, c: ray.c),
                to: GridPoint(r: nr, c: nc),
                color: ray.color
            )
        )

        let index = nr * size + nc
        switch cells[index] {
        case .wall:
            continue
        case .target(let color):
            if color == ray.color || color < 0 {
                hit.insert(index)
            }
            continue
        case .mirror(let state):
            push(nr, nc, mirrorNext(state: state, incoming: ray.dir), ray.color)
        case .splitter(let slash):
            push(nr, nc, ray.dir, ray.color)
            let reflected = slash ? slashNext(ray.dir) : backslashNext(ray.dir)
            push(nr, nc, reflected, ray.color)
        case .emitter:
            continue
        case .empty:
            push(nr, nc, ray.dir, ray.color)
        }
    }

    return BeamResult(segments: segments, hitTargets: hit)
}

struct MirrorConfig {
    let size: Int
    let turns: Int
    let splitters: Int
    let secondEmitter: Bool
    let secondTurns: Int
    let lockedCount: Int
    let wallCount: Int

    static func endless(level: Int) -> MirrorConfig {
        let size: Int
        if level <= 2 {
            size = 6
        } else if level <= 6 {
            size = 7
        } else if level <= 12 {
            size = 8
        } else {
            size = 9
        }
        let turns = min(9, 2 + level / 2 + (level >= 10 ? 1 : 0))
        let splitters = level >= 10 ? 2 : (level >= 4 ? 1 : 0)
        let second = level >= 7
        let secondTurns = second ? min(4, max(2, turns - 1)) : 0
        let locked = level >= 18 ? 2 : (level >= 13 ? 1 : 0)
        return MirrorConfig(
            size: size,
            turns: turns,
            splitters: splitters,
            secondEmitter: second,
            secondTurns: secondTurns,
            lockedCount: locked,
            wallCount: min(12, 2 + size / 2 + level / 4)
        )
    }
}

enum MirrorCampaign {
    static let chapterCount = 5
    static let levelsPerChapter = 10
    static let chapterTitles = ["أول ضوء", "الانقسام", "الألوان", "المتاهة", "الضوء المكسور"]
    static let chapterSubtitles = [
        "مرايا بسيطة وشعاع واحد",
        "مقسّم الشعاع وأهداف متعددة",
        "مصدرين إضاءة بألوان مختلفة",
        "مرايا ذهبية مقفولة ومتاهات",
        "كل القوى مع بعض — التحدي الأخير",
    ]
    static let chapterIcons = ["sun.max.fill", "diamond.fill", "paintpalette.fill", "square.grid.3x3.fill", "sparkles"]

    static var totalLevels: Int { chapterCount * levelsPerChapter }

    static func key(chapter: Int, level: Int) -> String {
        "\(chapter)-\(level)"
    }

    static func seed(chapter: Int, level: Int) -> UInt64 {
        UInt64(700000 + chapter * 1000 + level * 53 + chapter * level * 7)
    }

    static func config(chapter: Int, level: Int) -> MirrorConfig {
        let lvl = max(1, min(levelsPerChapter, level))
        switch chapter {
        case 0:
            let size = lvl <= 5 ? 6 : 7
            let turns = lvl <= 3 ? 2 : (lvl <= 7 ? 3 : 4)
            return MirrorConfig(
                size: size,
                turns: turns,
                splitters: 0,
                secondEmitter: false,
                secondTurns: 0,
                lockedCount: 0,
                wallCount: 2 + lvl / 3
            )
        case 1:
            let turns = 3 + (lvl >= 5 ? 1 : 0) + (lvl >= 9 ? 1 : 0)
            return MirrorConfig(
                size: 7,
                turns: turns,
                splitters: lvl >= 8 ? 2 : 1,
                secondEmitter: false,
                secondTurns: 0,
                lockedCount: 0,
                wallCount: 3 + lvl / 2
            )
        case 2:
            let size = lvl <= 5 ? 7 : 8
            let turns = 4 + (lvl >= 6 ? 1 : 0) + (lvl >= 9 ? 1 : 0)
            return MirrorConfig(
                size: size,
                turns: turns,
                splitters: 1,
                secondEmitter: lvl >= 2,
                secondTurns: min(4, 2 + lvl / 4),
                lockedCount: 0,
                wallCount: 4 + lvl / 2
            )
        case 3:
            let turns = 5 + (lvl >= 5 ? 1 : 0) + (lvl >= 8 ? 1 : 0)
            return MirrorConfig(
                size: 8,
                turns: turns,
                splitters: lvl >= 6 ? 2 : 1,
                secondEmitter: true,
                secondTurns: 3,
                lockedCount: lvl >= 6 ? 2 : 1,
                wallCount: 5 + lvl / 2
            )
        default:
            let size = lvl <= 5 ? 8 : 9
            let turns = 6 + (lvl >= 4 ? 1 : 0) + (lvl >= 8 ? 1 : 0)
            return MirrorConfig(
                size: size,
                turns: turns,
                splitters: 2,
                secondEmitter: true,
                secondTurns: 4,
                lockedCount: lvl >= 5 ? 2 : 1,
                wallCount: 6 + lvl / 2
            )
        }
    }
}

struct MirrorPuzzle {
    let size: Int
    let cells: [LaserCell]
    let solution: [Int: Int]
    let locked: Set<Int>
    let emitterIndices: [Int]
    let targetIndices: [Int]
    let parMoves: Int
    let level: Int
}

struct MirrorGenerator {
    private var rng: SeededRNG

    init(seed: UInt64) {
        rng = SeededRNG(seed: seed)
    }

    mutating func next(level: Int) -> MirrorPuzzle {
        next(config: MirrorConfig.endless(level: level), level: level)
    }

    mutating func next(config: MirrorConfig, level: Int) -> MirrorPuzzle {
        for _ in 0..<240 {
            if let puzzle = build(config: config, level: level) {
                return puzzle
            }
        }
        return fallback(size: max(5, config.size), level: level)
    }

    private mutating func randomBorderStart(
        size: Int,
        cells: [LaserCell],
        forbidden: Set<Int>
    ) -> (Int, Int, Int)? {
        var options: [(Int, Int, Int)] = []
        for c in 1..<(size - 1) {
            if cells[c] == .empty && !forbidden.contains(c) {
                options.append((0, c, 2))
            }
            let bottom = (size - 1) * size + c
            if cells[bottom] == .empty && !forbidden.contains(bottom) {
                options.append((size - 1, c, 0))
            }
        }
        for r in 1..<(size - 1) {
            let left = r * size
            if cells[left] == .empty && !forbidden.contains(left) {
                options.append((r, 0, 1))
            }
            let right = r * size + (size - 1)
            if cells[right] == .empty && !forbidden.contains(right) {
                options.append((r, size - 1, 3))
            }
        }
        return options.randomElement(using: &rng)
    }

    private mutating func buildPath(
        cells: inout [LaserCell],
        size: Int,
        start: (Int, Int, Int),
        color: Int,
        turns: Int,
        splitterTurns: Set<Int>,
        lockedTurns: Set<Int>,
        forbiddenForObjects: Set<Int>
    ) -> (path: Set<Int>, solution: [Int: Int], locked: Set<Int>, targets: [Int], emitters: [Int])? {
        var path = Set<Int>()
        var solution: [Int: Int] = [:]
        var locked = Set<Int>()
        var targets: [Int] = []
        let emitterIndex = start.0 * size + start.1
        guard cells[emitterIndex] == .empty, !forbiddenForObjects.contains(emitterIndex) else { return nil }

        cells[emitterIndex] = .emitter(start.2, color)
        path.insert(emitterIndex)

        var r = start.0
        var c = start.1
        var dir = start.2

        for segment in 0...turns {
            var maxSteps = 0
            var tr = r
            var tc = c
            while maxSteps < 4 {
                let nr = tr + laserDirs[dir].0
                let nc = tc + laserDirs[dir].1
                guard nr >= 0, nr < size, nc >= 0, nc < size else { break }
                let nindex = nr * size + nc
                guard cells[nindex] == .empty, !path.contains(nindex) else { break }
                tr = nr
                tc = nc
                maxSteps += 1
            }
            guard maxSteps >= 1 else { return nil }

            let length = maxSteps == 1 ? 1 : Int.random(in: 1...maxSteps, using: &rng)

            for _ in 0..<length {
                r += laserDirs[dir].0
                c += laserDirs[dir].1
                path.insert(r * size + c)
            }

            if segment == turns {
                let index = r * size + c
                guard !forbiddenForObjects.contains(index) else { return nil }
                cells[index] = .target(color)
                targets.append(index)
                break
            }

            let index = r * size + c
            guard !forbiddenForObjects.contains(index), index != emitterIndex else { return nil }

            var options: [Int] = []
            for candidate in [(dir + 1) % 4, (dir + 3) % 4] {
                let nr = r + laserDirs[candidate].0
                let nc = c + laserDirs[candidate].1
                guard nr >= 0, nr < size, nc >= 0, nc < size else { continue }
                let nindex = nr * size + nc
                if cells[nindex] == .empty && !path.contains(nindex) {
                    options.append(candidate)
                }
            }
            guard let newDir = options.randomElement(using: &rng) else { return nil }

            if splitterTurns.contains(segment) {
                let orientation = slashNext(dir) == newDir

                var branchCells: [Int] = []
                var br = r
                var bc = c
                while branchCells.count < 4 {
                    let nr = br + laserDirs[dir].0
                    let nc = bc + laserDirs[dir].1
                    guard nr >= 0, nr < size, nc >= 0, nc < size else { break }
                    let bindex = nr * size + nc
                    guard cells[bindex] == .empty, !path.contains(bindex) else { break }
                    br = nr
                    bc = nc
                    branchCells.append(bindex)
                }
                guard !branchCells.isEmpty else { return nil }
                let branchLength = Int.random(in: 1...branchCells.count, using: &rng)
                let branchTarget = branchCells[branchLength - 1]
                guard !forbiddenForObjects.contains(branchTarget) else { return nil }

                cells[index] = .splitter(orientation)
                for step in 0..<branchLength {
                    path.insert(branchCells[step])
                }
                cells[branchTarget] = .target(color)
                targets.append(branchTarget)
            } else {
                let state = slashNext(dir) == newDir ? 0 : 1
                cells[index] = .mirror(state)
                if lockedTurns.contains(segment) {
                    locked.insert(index)
                } else {
                    solution[index] = state
                }
            }
            dir = newDir
        }

        guard !targets.isEmpty else { return nil }
        return (path, solution, locked, targets, [emitterIndex])
    }

    private mutating func build(config: MirrorConfig, level: Int) -> MirrorPuzzle? {
        let size = config.size
        let turns = max(1, config.turns)
        var cells = [LaserCell](repeating: .empty, count: size * size)
        var allPath = Set<Int>()
        var solution: [Int: Int] = [:]
        var allLocked = Set<Int>()
        var allTargets: [Int] = []
        var allEmitters: [Int] = []

        guard let startA = randomBorderStart(size: size, cells: cells, forbidden: []) else { return nil }

        let turnIndices = Array(0..<turns)
        var splitterTurns = Set<Int>()
        if config.splitters > 0 {
            for index in turnIndices.shuffled(using: &rng).prefix(min(config.splitters, turns)) {
                splitterTurns.insert(index)
            }
        }

        var lockedTurns = Set<Int>()
        if config.lockedCount > 0 {
            let available = turnIndices.filter { !splitterTurns.contains($0) }
            if !available.isEmpty {
                for index in available.shuffled(using: &rng).prefix(min(config.lockedCount, available.count)) {
                    lockedTurns.insert(index)
                }
            }
        }

        guard let pathA = buildPath(
            cells: &cells,
            size: size,
            start: startA,
            color: 0,
            turns: turns,
            splitterTurns: splitterTurns,
            lockedTurns: lockedTurns,
            forbiddenForObjects: []
        ) else { return nil }

        allPath.formUnion(pathA.path)
        solution.merge(pathA.solution) { _, new in new }
        allLocked.formUnion(pathA.locked)
        allTargets.append(contentsOf: pathA.targets)
        allEmitters.append(contentsOf: pathA.emitters)

        if config.secondEmitter {
            var builtSecond = false
            for _ in 0..<40 {
                guard let startB = randomBorderStart(size: size, cells: cells, forbidden: allPath) else { break }
                var cellsCopy = cells
                if let pathB = buildPath(
                    cells: &cellsCopy,
                    size: size,
                    start: startB,
                    color: 1,
                    turns: config.secondTurns,
                    splitterTurns: [],
                    lockedTurns: [],
                    forbiddenForObjects: allPath
                ) {
                    cells = cellsCopy
                    allPath.formUnion(pathB.path)
                    solution.merge(pathB.solution) { _, new in new }
                    allTargets.append(contentsOf: pathB.targets)
                    allEmitters.append(contentsOf: pathB.emitters)
                    builtSecond = true
                    break
                }
            }
            if !builtSecond { return nil }
        }

        var placedWalls = 0
        var attempts = 0
        while placedWalls < config.wallCount && attempts < 120 {
            attempts += 1
            let index = Int.random(in: 0..<(size * size), using: &rng)
            if cells[index] == .empty && !allPath.contains(index) {
                cells[index] = .wall
                placedWalls += 1
            }
        }

        let result = traceBeams(cells: cells, size: size)
        guard allTargets.allSatisfy({ result.hitTargets.contains($0) }) else { return nil }

        var scrambled = cells
        for index in solution.keys {
            scrambled[index] = .mirror(Int.random(in: 0...1, using: &rng))
        }

        var par = solution.keys.filter { index in
            if case .mirror(let state) = scrambled[index] {
                return state != solution[index]
            }
            return false
        }.count
        if par == 0, let firstIndex = solution.keys.sorted().first, case .mirror(let state) = scrambled[firstIndex] {
            scrambled[firstIndex] = .mirror(1 - state)
            par = 1
        }

        let scrambledResult = traceBeams(cells: scrambled, size: size)
        if allTargets.allSatisfy({ scrambledResult.hitTargets.contains($0) }) {
            return nil
        }

        return MirrorPuzzle(
            size: size,
            cells: scrambled,
            solution: solution,
            locked: allLocked,
            emitterIndices: allEmitters,
            targetIndices: allTargets,
            parMoves: max(1, par),
            level: level
        )
    }

    private func fallback(size: Int, level: Int) -> MirrorPuzzle {
        let side = max(5, size)
        var cells = [LaserCell](repeating: .empty, count: side * side)
        let emitter = 0
        let mirrorIndex = 2 * side
        let target = 2 * side + 3
        cells[emitter] = .emitter(2, 0)
        cells[mirrorIndex] = .mirror(0)
        cells[target] = .target(0)
        return MirrorPuzzle(
            size: side,
            cells: cells,
            solution: [mirrorIndex: 1],
            locked: [],
            emitterIndices: [emitter],
            targetIndices: [target],
            parMoves: 1,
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
