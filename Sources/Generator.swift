import Foundation

struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

struct ExamplePair: Equatable {
    let before: Grid
    let after: Grid
}

struct Puzzle: Identifiable, Equatable {
    let id = UUID()
    let level: Int
    let rule: Rule
    let examples: [ExamplePair]
    let test: Grid
    let options: [Grid]
    let answerIndex: Int
    let timeLimit: Double
    let tier: Int

    static func == (lhs: Puzzle, rhs: Puzzle) -> Bool {
        lhs.id == rhs.id
    }
}

enum PracticeTier: Int, CaseIterable, Identifiable {
    case easy = 1
    case medium = 2
    case hard = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .easy: return "سهل"
        case .medium: return "متوسط"
        case .hard: return "خبير"
        }
    }

    var subtitle: String {
        switch self {
        case .easy: return "شبكة 4x4 وقوانين واضحة"
        case .medium: return "قوانين أعمق وشبكة أكبر"
        case .hard: return "كل القوانين + قوانين مركّبة"
        }
    }
}

struct PuzzleGenerator {
    private var rng: SeededRNG
    private var recentFamilies: [RuleFamily] = []
    private var seen: Set<String> = []
    private let tierOverride: Int?

    init(seed: UInt64, tierOverride: Int? = nil) {
        self.rng = SeededRNG(seed: seed)
        self.tierOverride = tierOverride
    }

    mutating func nextPuzzle(level: Int) -> Puzzle {
        let tier = tierOverride ?? tierFor(level: level)
        let size = gridSize(level: level, tier: tier)
        let time = timeLimit(level: level, tier: tier)

        for _ in 0..<90 {
            let shapePool = Array(Array(0..<8).shuffled(using: &rng).prefix(5))
            let colorPool = Array(Array(0..<10).shuffled(using: &rng).prefix(5))
            let rule = makeRule(tier: tier, shapePool: shapePool, colorPool: colorPool, size: size)

            guard let first = makeExample(size: size, shapePool: shapePool, colorPool: colorPool, rule: rule) else {
                continue
            }
            var second: ExamplePair?
            for _ in 0..<12 {
                if let candidate = makeExample(size: size, shapePool: shapePool, colorPool: colorPool, rule: rule),
                   candidate.before != first.before {
                    second = candidate
                    break
                }
            }
            guard let second = second else { continue }

            guard let test = makeTestGrid(size: size, shapePool: shapePool, colorPool: colorPool, rule: rule) else {
                continue
            }
            let correct = rule.apply(test)
            guard correct != test else { continue }

            let options = makeOptions(
                correct: correct,
                test: test,
                rule: rule,
                shapePool: shapePool,
                colorPool: colorPool,
                size: size
            )
            guard let answerIndex = options.firstIndex(of: correct), options.count == 4 else { continue }

            let signature = rule.code + "|" + test.signature() + "|" + options.map { $0.signature() }.sorted().joined(separator: "~")
            if seen.contains(signature) { continue }
            seen.insert(signature)

            recentFamilies.append(rule.family)
            if recentFamilies.count > 5 {
                recentFamilies.removeFirst()
            }

            return Puzzle(
                level: level,
                rule: rule,
                examples: [first, second],
                test: test,
                options: options,
                answerIndex: answerIndex,
                timeLimit: time,
                tier: tier
            )
        }

        let rotation = Rule.rotate(1)
        let base = randomGrid(size: size, fill: 0.55, shapePool: [0, 1, 2, 3], colorPool: [0, 1, 2, 3])
        let after = rotation.apply(base)
        let test = randomGrid(size: size, fill: 0.5, shapePool: [0, 1, 2, 3], colorPool: [0, 1, 2, 3])
        let answer = rotation.apply(test)
        let options = [answer, test, rotation.apply(base), base]
        return Puzzle(
            level: level,
            rule: rotation,
            examples: [ExamplePair(before: base, after: after), ExamplePair(before: test, after: answer)],
            test: test,
            options: options,
            answerIndex: 0,
            timeLimit: time,
            tier: tier
        )
    }

    // MARK: - Tier / pacing

    private func tierFor(level: Int) -> Int {
        if level <= 3 { return 1 }
        if level <= 7 { return 2 }
        if level <= 11 { return 3 }
        return 4
    }

    private func gridSize(level: Int, tier: Int) -> Int {
        switch tier {
        case 1: return 4
        case 2: return level <= 4 ? 4 : 5
        default: return 5
        }
    }

    private func timeLimit(level: Int, tier: Int) -> Double {
        if tierOverride != nil { return 9999 }
        let base = 62.0 - Double(level) * 1.4
        let tierPenalty = Double(max(0, tier - 1)) * 2.0
        return max(26.0, base - tierPenalty)
    }

    private func familiesFor(tier: Int) -> [RuleFamily] {
        let simple: [RuleFamily] = [.rotation, .mirror, .shift, .colorSwap, .shapeSwap]
        let medium: [RuleFamily] = [.recolorShape, .reshapeColor, .fillEmpty, .borderRecolor]
        let hard: [RuleFamily] = [.fillNeighbors, .neighborToggle, .invert, .majority, .symmetry]
        switch tier {
        case 1: return simple
        case 2: return simple + medium
        case 3: return simple + medium + hard
        default: return simple + medium + hard
        }
    }

    // MARK: - Rule construction

    private mutating func makeRule(tier: Int, shapePool: [Int], colorPool: [Int], size: Int) -> Rule {
        if tier >= 4 && Int.random(in: 0..<100, using: &rng) < 45 {
            let firstFamilies: [RuleFamily] = [.rotation, .mirror, .shift, .colorSwap, .shapeSwap]
            let secondFamilies: [RuleFamily] = [
                .recolorShape, .reshapeColor, .fillEmpty, .borderRecolor,
                .invert, .neighborToggle, .majority, .symmetry, .fillNeighbors,
                .colorSwap, .shapeSwap
            ]
            let firstFamily = firstFamilies.randomElement(using: &rng) ?? .rotation
            var secondFamily = secondFamilies.randomElement(using: &rng) ?? .recolorShape
            if secondFamily == firstFamily { secondFamily = .recolorShape }
            let first = makeAtomic(family: firstFamily, shapePool: shapePool, colorPool: colorPool, size: size)
            let second = makeAtomic(family: secondFamily, shapePool: shapePool, colorPool: colorPool, size: size)
            return .compose(first, second)
        }

        let all = familiesFor(tier: tier)
        var pool = all.filter { family in !recentFamilies.suffix(3).contains(family) }
        if pool.isEmpty { pool = all }
        let family = pool.randomElement(using: &rng) ?? .rotation
        return makeAtomic(family: family, shapePool: shapePool, colorPool: colorPool, size: size)
    }

    private mutating func makeAtomic(family: RuleFamily, shapePool: [Int], colorPool: [Int], size: Int) -> Rule {
        switch family {
        case .rotation:
            return .rotate(Int.random(in: 1...3, using: &rng))
        case .mirror:
            let axis = Axis.allCases.randomElement(using: &rng) ?? .horizontal
            return .mirror(axis)
        case .shift:
            var dr = 0
            var dc = 0
            while dr == 0 && dc == 0 {
                dr = Int.random(in: -2...2, using: &rng)
                dc = Int.random(in: -2...2, using: &rng)
            }
            return .shift(dr: dr, dc: dc)
        case .colorSwap:
            let pair = pickTwo(colorPool)
            return .swapColors(pair.0, pair.1)
        case .shapeSwap:
            let pair = pickTwo(shapePool)
            return .swapShapes(pair.0, pair.1)
        case .recolorShape:
            return .recolorShape(shape: pick(shapePool), color: pick(colorPool))
        case .reshapeColor:
            return .reshapeColor(color: pick(colorPool), shape: pick(shapePool))
        case .fillEmpty:
            return .fillEmpty(shape: pick(shapePool), color: pick(colorPool))
        case .fillNeighbors:
            return .fillNeighbors(
                shape: pick(shapePool),
                color: pick(colorPool),
                minNeighbors: Int.random(in: 1...2, using: &rng)
            )
        case .invert:
            return .invert(shape: pick(shapePool), color: pick(colorPool))
        case .borderRecolor:
            return .borderRecolor(color: pick(colorPool))
        case .neighborToggle:
            return .neighborToggle(
                color: pick(colorPool),
                minNeighbors: Int.random(in: 1...3, using: &rng)
            )
        case .majority:
            return .majorityRecolor(color: pick(colorPool))
        case .symmetry:
            return .symmetryFill
        case .compose:
            let inner = makeAtomic(family: .recolorShape, shapePool: shapePool, colorPool: colorPool, size: size)
            let outer = makeAtomic(family: .rotation, shapePool: shapePool, colorPool: colorPool, size: size)
            return .compose(inner, outer)
        }
    }

    private mutating func pick(_ pool: [Int]) -> Int {
        pool.randomElement(using: &rng) ?? 0
    }

    private mutating func pickTwo(_ pool: [Int]) -> (Int, Int) {
        let shuffled = pool.shuffled(using: &rng)
        guard shuffled.count >= 2 else {
            return (shuffled.first ?? 0, shuffled.first ?? 0)
        }
        return (shuffled[0], shuffled[1])
    }

    // MARK: - Grid construction

    private mutating func randomGrid(size: Int, fill: Double, shapePool: [Int], colorPool: [Int]) -> Grid {
        var grid = Grid(size: size)
        for r in 0..<size {
            for c in 0..<size {
                if Double.random(in: 0...1, using: &rng) < fill {
                    grid[r, c] = Cell(shape: pick(shapePool), color: pick(colorPool))
                }
            }
        }
        if grid.isEmpty {
            grid[Int.random(in: 0..<size, using: &rng), Int.random(in: 0..<size, using: &rng)] =
                Cell(shape: pick(shapePool), color: pick(colorPool))
        }
        return grid
    }

    private mutating func randomCell(shapePool: [Int], colorPool: [Int]) -> Cell {
        Cell(shape: pick(shapePool), color: pick(colorPool))
    }

    private mutating func injectCell(
        _ grid: inout Grid,
        shape: Int?,
        color: Int?,
        onlyEmpty: Bool = false
    ) {
        let size = grid.size
        for _ in 0..<12 {
            let r = Int.random(in: 0..<size, using: &rng)
            let c = Int.random(in: 0..<size, using: &rng)
            if onlyEmpty, grid[r, c] != nil { continue }
            if let shape = shape, let color = color {
                grid[r, c] = Cell(shape: shape, color: color)
            } else {
                grid[r, c] = nil
            }
            return
        }
        let index = Int.random(in: 0..<grid.cells.count, using: &rng)
        if let shape = shape, let color = color {
            grid.cells[index] = Cell(shape: shape, color: color)
        } else {
            grid.cells[index] = nil
        }
    }

    private func containsColor(_ grid: Grid, _ color: Int) -> Bool {
        grid.cells.contains { $0?.color == color }
    }

    private func containsShape(_ grid: Grid, _ shape: Int) -> Bool {
        grid.cells.contains { $0?.shape == shape }
    }

    private mutating func ensureFeatures(_ grid: inout Grid, rule: Rule, shapePool: [Int], colorPool: [Int]) {
        switch rule {
        case .compose(let first, let second):
            ensureFeatures(&grid, rule: first, shapePool: shapePool, colorPool: colorPool)
            ensureFeatures(&grid, rule: second, shapePool: shapePool, colorPool: colorPool)

        case .swapColors(let a, let b):
            if !containsColor(grid, a) { injectCell(&grid, shape: pick(shapePool), color: a) }
            if !containsColor(grid, b) { injectCell(&grid, shape: pick(shapePool), color: b) }

        case .swapShapes(let a, let b):
            if !containsShape(grid, a) { injectCell(&grid, shape: a, color: pick(colorPool)) }
            if !containsShape(grid, b) { injectCell(&grid, shape: b, color: pick(colorPool)) }

        case .recolorShape(let shape, let color):
            var count = 0
            for cell in grid.cells {
                if let cell = cell, cell.shape == shape, cell.color != color { count += 1 }
            }
            while count < 2 {
                let other = colorPool.filter { $0 != color }.randomElement(using: &rng) ?? color
                injectCell(&grid, shape: shape, color: other)
                count += 1
            }

        case .reshapeColor(let color, let shape):
            var count = 0
            for cell in grid.cells {
                if let cell = cell, cell.color == color, cell.shape != shape { count += 1 }
            }
            while count < 2 {
                let other = shapePool.filter { $0 != shape }.randomElement(using: &rng) ?? shape
                injectCell(&grid, shape: other, color: color)
                count += 1
            }

        case .fillEmpty:
            while grid.emptyCount < 2 {
                injectCell(&grid, shape: nil, color: nil)
            }

        case .fillNeighbors(_, _, let minNeighbors):
            while grid.emptyCount < 2 {
                injectCell(&grid, shape: nil, color: nil)
            }
            var hasCandidate = false
            for r in 0..<grid.size {
                for c in 0..<grid.size where grid[r, c] == nil {
                    if neighborCount(grid, r, c) >= minNeighbors { hasCandidate = true }
                }
            }
            if !hasCandidate {
                if let spot = randomEmpty(maxAttempts: 30, in: grid) {
                    let (r, c) = spot
                    let dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
                    var filled = neighborCount(grid, r, c)
                    for (dr, dc) in dirs where filled < minNeighbors {
                        let nr = r + dr
                        let nc = c + dc
                        if nr >= 0, nr < grid.size, nc >= 0, nc < grid.size, grid[nr, nc] == nil {
                            grid[nr, nc] = randomCell(shapePool: shapePool, colorPool: colorPool)
                            filled += 1
                        }
                    }
                }
            }
            _ = minNeighbors

        case .invert:
            if grid.filledCount == 0 {
                injectCell(&grid, shape: pick(shapePool), color: pick(colorPool))
            }
            if grid.emptyCount == 0 {
                injectCell(&grid, shape: nil, color: nil)
            }

        case .borderRecolor(let color):
            var hasBorderChange = false
            for r in 0..<grid.size {
                for c in 0..<grid.size {
                    let isBorder = r == 0 || r == grid.size - 1 || c == 0 || c == grid.size - 1
                    if isBorder, let cell = grid[r, c], cell.color != color {
                        hasBorderChange = true
                    }
                }
            }
            if !hasBorderChange {
                let other = colorPool.filter { $0 != color }.randomElement(using: &rng) ?? color
                let r = Bool.random(using: &rng) ? 0 : grid.size - 1
                let c = Int.random(in: 0..<grid.size, using: &rng)
                grid[r, c] = Cell(shape: pick(shapePool), color: other)
            }

        case .majorityRecolor(let color):
            if Set(grid.cells.compactMap { $0?.shape }).count < 2 {
                let other = shapePool.filter { !containsShape(grid, $0) }.randomElement(using: &rng)
                if let other = other {
                    injectCell(&grid, shape: other, color: colorPool.filter { $0 != color }.randomElement(using: &rng) ?? color)
                }
            }
            if let majority = majorityShape(grid) {
                let hasOther = grid.cells.contains { $0?.shape == majority && $0?.color != color }
                if !hasOther {
                    let other = colorPool.filter { $0 != color }.randomElement(using: &rng) ?? color
                    injectCell(&grid, shape: majority, color: other)
                }
            }

        case .symmetryFill:
            for _ in 0..<12 {
                let size = grid.size
                let r = Int.random(in: 0..<size, using: &rng)
                let c = Int.random(in: 0..<size, using: &rng)
                let mirrorC = size - 1 - c
                if c == mirrorC { continue }
                if grid[r, c] == nil && grid[r, mirrorC] == nil {
                    grid[r, mirrorC] = randomCell(shapePool: shapePool, colorPool: colorPool)
                    break
                }
            }

        case .rotate, .mirror, .shift, .neighborToggle:
            break
        }
    }

    private func majorityShape(_ grid: Grid) -> Int? {
        var counts: [Int: Int] = [:]
        for cell in grid.cells.compactMap({ $0 }) {
            counts[cell.shape, default: 0] += 1
        }
        return counts.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) })?.key
    }

    private mutating func randomEmpty(maxAttempts: Int, in grid: Grid) -> (Int, Int)? {
        let size = grid.size
        for _ in 0..<maxAttempts {
            let r = Int.random(in: 0..<size, using: &rng)
            let c = Int.random(in: 0..<size, using: &rng)
            if grid[r, c] == nil { return (r, c) }
        }
        return nil
    }

    private mutating func makeExample(
        size: Int,
        shapePool: [Int],
        colorPool: [Int],
        rule: Rule
    ) -> ExamplePair? {
        for _ in 0..<45 {
            var grid = randomGrid(size: size, fill: 0.58, shapePool: shapePool, colorPool: colorPool)
            ensureFeatures(&grid, rule: rule, shapePool: shapePool, colorPool: colorPool)
            let after = rule.apply(grid)
            if after != grid {
                return ExamplePair(before: grid, after: after)
            }
        }
        return nil
    }

    private mutating func makeTestGrid(
        size: Int,
        shapePool: [Int],
        colorPool: [Int],
        rule: Rule
    ) -> Grid? {
        for _ in 0..<45 {
            var grid = randomGrid(size: size, fill: 0.55, shapePool: shapePool, colorPool: colorPool)
            ensureFeatures(&grid, rule: rule, shapePool: shapePool, colorPool: colorPool)
            if rule.apply(grid) != grid {
                return grid
            }
        }
        return nil
    }

    // MARK: - Options

    private mutating func makeOptions(
        correct: Grid,
        test: Grid,
        rule: Rule,
        shapePool: [Int],
        colorPool: [Int],
        size: Int
    ) -> [Grid] {
        var wrong: [Grid] = []

        func add(_ grid: Grid) {
            guard grid != correct, !grid.isEmpty else { return }
            if !wrong.contains(grid) { wrong.append(grid) }
        }

        add(test)

        for variant in variantRules(for: rule, shapePool: shapePool, colorPool: colorPool, size: size) {
            if wrong.count >= 4 { break }
            add(variant.apply(test))
        }

        var attempts = 0
        while wrong.count < 3 && attempts < 120 {
            attempts += 1
            var grid = correct
            let index = Int.random(in: 0..<grid.cells.count, using: &rng)
            if let cell = grid.cells[index] {
                if Bool.random(using: &rng) {
                    if let color = colorPool.filter({ $0 != cell.color }).randomElement(using: &rng) {
                        var next = cell
                        next.color = color
                        grid.cells[index] = next
                    }
                } else if let shape = shapePool.filter({ $0 != cell.shape }).randomElement(using: &rng) {
                    var next = cell
                    next.shape = shape
                    grid.cells[index] = next
                }
            } else {
                grid.cells[index] = randomCell(shapePool: shapePool, colorPool: colorPool)
            }
            add(grid)
        }

        var fallback = 0
        while wrong.count < 3 && fallback < 60 {
            fallback += 1
            add(randomGrid(size: size, fill: 0.45, shapePool: shapePool, colorPool: colorPool))
        }

        var fillTries = 0
        while wrong.count < 3 && fillTries < 20 {
            fillTries += 1
            var grid = correct
            let index = fillTries % max(1, grid.cells.count)
            if let cell = grid.cells[index] {
                var next = cell
                next.color = (cell.color + 1) % 10
                next.shape = (cell.shape + 1) % 8
                grid.cells[index] = next
            } else {
                grid.cells[index] = Cell(shape: fillTries % 8, color: fillTries % 10)
            }
            add(grid)
        }

        var options = Array(wrong.prefix(3))
        while options.count < 3 {
            options.append(randomGrid(size: size, fill: 0.3, shapePool: shapePool, colorPool: colorPool))
        }
        options.append(correct)
        options.shuffle(using: &rng)
        return options
    }

    private mutating func variantRules(
        for rule: Rule,
        shapePool: [Int],
        colorPool: [Int],
        size: Int
    ) -> [Rule] {
        var output: [Rule] = []

        switch rule {
        case .rotate(let k):
            for other in 1...3 where other != k {
                output.append(.rotate(other))
            }

        case .mirror(let axis):
            for other in Axis.allCases where other != axis {
                output.append(.mirror(other))
            }

        case .shift(let dr, let dc):
            var candidates: [(Int, Int)] = []
            for r in -2...2 {
                for c in -2...2 where !(r == 0 && c == 0) && !(r == dr && c == dc) {
                    candidates.append((r, c))
                }
            }
            for pair in candidates.shuffled(using: &rng).prefix(3) {
                output.append(.shift(dr: pair.0, dc: pair.1))
            }

        case .swapColors(let a, let b):
            let others = colorPool.filter { $0 != a && $0 != b }
            if let x = others.randomElement(using: &rng) {
                output.append(.swapColors(a, x))
                output.append(.swapColors(b, x))
            }

        case .swapShapes(let a, let b):
            let others = shapePool.filter { $0 != a && $0 != b }
            if let x = others.randomElement(using: &rng) {
                output.append(.swapShapes(a, x))
                output.append(.swapShapes(b, x))
            }

        case .recolorShape(let shape, let color):
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.recolorShape(shape: shape, color: otherColor))
            }
            if let otherShape = shapePool.filter({ $0 != shape }).randomElement(using: &rng) {
                output.append(.recolorShape(shape: otherShape, color: color))
            }

        case .reshapeColor(let color, let shape):
            if let otherShape = shapePool.filter({ $0 != shape }).randomElement(using: &rng) {
                output.append(.reshapeColor(color: color, shape: otherShape))
            }
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.reshapeColor(color: otherColor, shape: shape))
            }

        case .fillEmpty(let shape, let color):
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.fillEmpty(shape: shape, color: otherColor))
            }
            if let otherShape = shapePool.filter({ $0 != shape }).randomElement(using: &rng) {
                output.append(.fillEmpty(shape: otherShape, color: color))
            }

        case .fillNeighbors(let shape, let color, let n):
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.fillNeighbors(shape: shape, color: otherColor, minNeighbors: n))
            }
            output.append(.fillNeighbors(shape: shape, color: color, minNeighbors: n + 1))

        case .invert(let shape, let color):
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.invert(shape: shape, color: otherColor))
            }
            if let otherShape = shapePool.filter({ $0 != shape }).randomElement(using: &rng) {
                output.append(.invert(shape: otherShape, color: color))
            }

        case .borderRecolor(let color):
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.borderRecolor(color: otherColor))
            }
            if let sh = shapePool.randomElement(using: &rng), let col = colorPool.randomElement(using: &rng) {
                output.append(.fillEmpty(shape: sh, color: col))
            }

        case .neighborToggle(let color, let n):
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.neighborToggle(color: otherColor, minNeighbors: n))
            }
            if n > 1 {
                output.append(.neighborToggle(color: color, minNeighbors: n - 1))
            }
            output.append(.neighborToggle(color: color, minNeighbors: n + 1))

        case .majorityRecolor(let color):
            if let otherColor = colorPool.filter({ $0 != color }).randomElement(using: &rng) {
                output.append(.majorityRecolor(color: otherColor))
            }

        case .symmetryFill:
            if let sh = shapePool.randomElement(using: &rng), let col = colorPool.randomElement(using: &rng) {
                output.append(.fillEmpty(shape: sh, color: col))
            }
            output.append(.mirror(.vertical))

        case .compose(let first, let second):
            output.append(first)
            output.append(second)
            output.append(.compose(second, first))
            if let variantFirst = variantRules(for: first, shapePool: shapePool, colorPool: colorPool, size: size)
                .randomElement(using: &rng) {
                output.append(.compose(variantFirst, second))
            }
            if let variantSecond = variantRules(for: second, shapePool: shapePool, colorPool: colorPool, size: size)
                .randomElement(using: &rng) {
                output.append(.compose(first, variantSecond))
            }
        }

        return output
    }
}
