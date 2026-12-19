import Foundation

struct Cell: Equatable, Hashable, Codable {
    var shape: Int
    var color: Int
}

struct Grid: Equatable, Hashable, Codable {
    var size: Int
    var cells: [Cell?]

    init(size: Int) {
        self.size = size
        self.cells = Array(repeating: nil, count: size * size)
    }

    init(size: Int, cells: [Cell?]) {
        self.size = size
        self.cells = cells
    }

    subscript(r: Int, c: Int) -> Cell? {
        get { cells[r * size + c] }
        set { cells[r * size + c] = newValue }
    }

    var filledCount: Int {
        cells.reduce(0) { $0 + ($1 == nil ? 0 : 1) }
    }

    var emptyCount: Int {
        cells.count - filledCount
    }

    var isEmpty: Bool {
        filledCount == 0
    }

    func signature() -> String {
        var parts: [String] = ["\(size)"]
        for cell in cells {
            if let cell = cell {
                parts.append("\(cell.shape).\(cell.color)")
            } else {
                parts.append("-")
            }
        }
        return parts.joined(separator: ",")
    }
}

enum Axis: Int, CaseIterable, Codable {
    case horizontal
    case vertical
    case mainDiagonal
    case antiDiagonal
}

let shapeNames = ["دائرة", "مربع", "مثلث", "معيّن", "سداسي", "نجمة", "صليب", "خماسي"]
let colorNames = ["أحمر", "برتقالي", "أصفر", "أخضر", "نعناعي", "سماوي", "أزرق", "بنفسجي", "وردي", "فضي"]

func shapeName(_ index: Int) -> String {
    shapeNames.indices.contains(index) ? shapeNames[index] : "شكل"
}

func colorName(_ index: Int) -> String {
    colorNames.indices.contains(index) ? colorNames[index] : "لون"
}

enum RuleFamily: String, CaseIterable, Codable {
    case rotation, mirror, shift, colorSwap, shapeSwap
    case recolorShape, reshapeColor, fillEmpty, borderRecolor
    case fillNeighbors, neighborToggle, invert, majority, symmetry, compose

    var title: String {
        switch self {
        case .rotation: return "الدوران"
        case .mirror: return "الانعكاس"
        case .shift: return "الإزاحة"
        case .colorSwap: return "تبديل الألوان"
        case .shapeSwap: return "تبديل الأشكال"
        case .recolorShape: return "تلوين شكل"
        case .reshapeColor: return "اللون يتحوّل لشكل"
        case .fillEmpty: return "ملء الفراغات"
        case .borderRecolor: return "الحواف"
        case .fillNeighbors: return "ملء بالجيران"
        case .neighborToggle: return "قاعدة الجيران"
        case .invert: return "القلب"
        case .majority: return "الأغلبية"
        case .symmetry: return "المرآة الناقصة"
        case .compose: return "قانون مركّب"
        }
    }

    var icon: String {
        switch self {
        case .rotation: return "rotate.right"
        case .mirror: return "arrow.left.arrow.right"
        case .shift: return "arrow.right.square"
        case .colorSwap: return "paintpalette"
        case .shapeSwap: return "square.on.circle"
        case .recolorShape: return "pencil.and.outline"
        case .reshapeColor: return "wand.and.stars"
        case .fillEmpty: return "square.grid.3x3.fill"
        case .borderRecolor: return "square.dashed"
        case .fillNeighbors: return "square.grid.3x3.topleft.filled"
        case .neighborToggle: return "circle.grid.2x2"
        case .invert: return "arrow.triangle.2.circlepath"
        case .majority: return "chart.bar.fill"
        case .symmetry: return "mirror.side.left.and.right"
        case .compose: return "square.stack.3d.up"
        }
    }

    var detail: String {
        switch self {
        case .rotation: return "الشبكة كلها بتلف حول مركزها بزاوية معيّنة."
        case .mirror: return "الشبكة بتتنعكس أفقيًا أو رأسيًا أو حول أحد الأقطار."
        case .shift: return "كل الخلايا بتتحرك صفوفًا أو أعمدة، وبتلفّ حول الحواف."
        case .colorSwap: return "لونين بيتبدّلوا أماكنهم في كل الشبكة."
        case .shapeSwap: return "شكلين بيتبدّلوا أماكنهم في كل الشبكة."
        case .recolorShape: return "كل خلايا شكل معيّن بتاخد لون واحد."
        case .reshapeColor: return "كل خلايا لون معيّن بتتحوّل لشكل واحد."
        case .fillEmpty: return "الخانات الفاضية بتتملي بشكل ولون ثابتين."
        case .borderRecolor: return "الخلايا اللي على الحواف بس بتتلوّن."
        case .fillNeighbors: return "الفراغ بيتملي حسب عدد الجيران الممتلئين حواليه."
        case .neighborToggle: return "الخلايا اللي حواليها جيران كتير بتغيّر لونها."
        case .invert: return "الممتلئ يفضى، والفاضي يتملي بشكل ولون."
        case .majority: return "الشكل الأكتر انتشارًا هو اللي بيتغيّر لونه."
        case .symmetry: return "الفراغات بتتنسخ من المرآة المقابلة ليها."
        case .compose: return "قانونين ورا بعض — لازم تكتشف الاتنين."
        }
    }
}

indirect enum Rule: Equatable, Hashable {
    case rotate(Int)
    case mirror(Axis)
    case shift(dr: Int, dc: Int)
    case swapColors(Int, Int)
    case swapShapes(Int, Int)
    case recolorShape(shape: Int, color: Int)
    case reshapeColor(color: Int, shape: Int)
    case fillEmpty(shape: Int, color: Int)
    case fillNeighbors(shape: Int, color: Int, minNeighbors: Int)
    case invert(shape: Int, color: Int)
    case borderRecolor(color: Int)
    case neighborToggle(color: Int, minNeighbors: Int)
    case majorityRecolor(color: Int)
    case symmetryFill
    case compose(Rule, Rule)

    var family: RuleFamily {
        switch self {
        case .rotate: return .rotation
        case .mirror: return .mirror
        case .shift: return .shift
        case .swapColors: return .colorSwap
        case .swapShapes: return .shapeSwap
        case .recolorShape: return .recolorShape
        case .reshapeColor: return .reshapeColor
        case .fillEmpty: return .fillEmpty
        case .fillNeighbors: return .fillNeighbors
        case .invert: return .invert
        case .borderRecolor: return .borderRecolor
        case .neighborToggle: return .neighborToggle
        case .majorityRecolor: return .majority
        case .symmetryFill: return .symmetry
        case .compose: return .compose
        }
    }

    var code: String {
        switch self {
        case .rotate(let k): return "rot\(k)"
        case .mirror(let axis): return "mir\(axis.rawValue)"
        case .shift(let dr, let dc): return "sh\(dr),\(dc)"
        case .swapColors(let a, let b): return "sc\(a),\(b)"
        case .swapShapes(let a, let b): return "ss\(a),\(b)"
        case .recolorShape(let shape, let color): return "rs\(shape),\(color)"
        case .reshapeColor(let color, let shape): return "rc\(color),\(shape)"
        case .fillEmpty(let shape, let color): return "fe\(shape),\(color)"
        case .fillNeighbors(let shape, let color, let n): return "fn\(shape),\(color),\(n)"
        case .invert(let shape, let color): return "iv\(shape),\(color)"
        case .borderRecolor(let color): return "bd\(color)"
        case .neighborToggle(let color, let n): return "nt\(color),\(n)"
        case .majorityRecolor(let color): return "mj\(color)"
        case .symmetryFill: return "sym"
        case .compose(let a, let b): return "cmp(\(a.code),\(b.code))"
        }
    }

    var text: String {
        switch self {
        case .rotate(let k):
            switch k {
            case 1: return "دوّر الشبكة 90° مع عقارب الساعة."
            case 2: return "دوّر الشبكة 180°."
            default: return "دوّر الشبكة 90° عكس عقارب الساعة."
            }
        case .mirror(let axis):
            switch axis {
            case .horizontal: return "اعكس الشبكة من فوق لتحت."
            case .vertical: return "اعكس الشبكة من الشمال لليمين."
            case .mainDiagonal: return "اعكس الشبكة حول القطر الرئيسي (الصفوف تبقى أعمدة)."
            case .antiDiagonal: return "اعكس الشبكة حول القطر الثانوي."
            }
        case .shift(let dr, let dc):
            var parts: [String] = []
            if dr > 0 { parts.append("\(dr) لتحت") }
            if dr < 0 { parts.append("\(-dr) لفوق") }
            if dc > 0 { parts.append("\(dc) لليمين") }
            if dc < 0 { parts.append("\(-dc) للشمال") }
            return "حرّك كل الخلايا \(parts.joined(separator: " و")) مع الالتفاف حول الحواف."
        case .swapColors(let a, let b):
            return "بدّل اللون \(colorName(a)) مع \(colorName(b))."
        case .swapShapes(let a, let b):
            return "بدّل الشكل \(shapeName(a)) مع \(shapeName(b))."
        case .recolorShape(let shape, let color):
            return "كل \(shapeName(shape)) يبقى لونه \(colorName(color))."
        case .reshapeColor(let color, let shape):
            return "كل اللي لونه \(colorName(color)) يتحوّل لـ\(shapeName(shape))."
        case .fillEmpty(let shape, let color):
            return "املأ كل خانة فاضية بـ\(shapeName(shape)) \(colorName(color))."
        case .fillNeighbors(let shape, let color, let n):
            return "الخانة الفاضية تتملي بـ\(shapeName(shape)) \(colorName(color)) لو ليها \(n) جيران أو أكتر."
        case .invert(let shape, let color):
            return "اقلب الوجود: الممتلئ يفضى، والفاضي يبقى \(shapeName(shape)) \(colorName(color))."
        case .borderRecolor(let color):
            return "الخلايا اللي على الحواف يبقى لونها \(colorName(color))."
        case .neighborToggle(let color, let n):
            return "الخلية اللي ليها \(n) جيران أو أكتر يبقى لونها \(colorName(color))."
        case .majorityRecolor(let color):
            return "الشكل الأكتر تكرارًا يبقى لونه \(colorName(color))."
        case .symmetryFill:
            return "الخانة الفاضية تاخد اللي قصادها من المرآة."
        case .compose(let a, let b):
            return "أولًا: \(a.text) وبعدها: \(b.text)"
        }
    }

    func apply(_ grid: Grid) -> Grid {
        let n = grid.size

        switch self {
        case .rotate(let k):
            var result = grid
            let steps = ((k % 4) + 4) % 4
            for _ in 0..<steps {
                let source = result
                for r in 0..<n {
                    for c in 0..<n {
                        result[c, n - 1 - r] = source[r, c]
                    }
                }
            }
            return result

        case .mirror(let axis):
            var result = Grid(size: n)
            for r in 0..<n {
                for c in 0..<n {
                    switch axis {
                    case .horizontal: result[r, c] = grid[n - 1 - r, c]
                    case .vertical: result[r, c] = grid[r, n - 1 - c]
                    case .mainDiagonal: result[r, c] = grid[c, r]
                    case .antiDiagonal: result[r, c] = grid[n - 1 - c, n - 1 - r]
                    }
                }
            }
            return result

        case .shift(let dr, let dc):
            var result = Grid(size: n)
            for r in 0..<n {
                for c in 0..<n {
                    let nr = ((r + dr) % n + n) % n
                    let nc = ((c + dc) % n + n) % n
                    result[nr, nc] = grid[r, c]
                }
            }
            return result

        case .swapColors(let a, let b):
            var result = grid
            for i in result.cells.indices {
                guard var cell = result.cells[i] else { continue }
                if cell.color == a { cell.color = b }
                else if cell.color == b { cell.color = a }
                result.cells[i] = cell
            }
            return result

        case .swapShapes(let a, let b):
            var result = grid
            for i in result.cells.indices {
                guard var cell = result.cells[i] else { continue }
                if cell.shape == a { cell.shape = b }
                else if cell.shape == b { cell.shape = a }
                result.cells[i] = cell
            }
            return result

        case .recolorShape(let shape, let color):
            var result = grid
            for i in result.cells.indices {
                guard var cell = result.cells[i] else { continue }
                if cell.shape == shape {
                    cell.color = color
                    result.cells[i] = cell
                }
            }
            return result

        case .reshapeColor(let color, let shape):
            var result = grid
            for i in result.cells.indices {
                guard var cell = result.cells[i] else { continue }
                if cell.color == color {
                    cell.shape = shape
                    result.cells[i] = cell
                }
            }
            return result

        case .fillEmpty(let shape, let color):
            var result = grid
            for i in result.cells.indices where result.cells[i] == nil {
                result.cells[i] = Cell(shape: shape, color: color)
            }
            return result

        case .fillNeighbors(let shape, let color, let minNeighbors):
            var result = grid
            for r in 0..<n {
                for c in 0..<n where grid[r, c] == nil {
                    if neighborCount(grid, r, c) >= minNeighbors {
                        result[r, c] = Cell(shape: shape, color: color)
                    }
                }
            }
            return result

        case .invert(let shape, let color):
            var result = grid
            for i in result.cells.indices {
                if result.cells[i] == nil {
                    result.cells[i] = Cell(shape: shape, color: color)
                } else {
                    result.cells[i] = nil
                }
            }
            return result

        case .borderRecolor(let color):
            var result = grid
            for r in 0..<n {
                for c in 0..<n {
                    let isBorder = r == 0 || r == n - 1 || c == 0 || c == n - 1
                    guard isBorder, var cell = result[r, c] else { continue }
                    cell.color = color
                    result[r, c] = cell
                }
            }
            return result

        case .neighborToggle(let color, let minNeighbors):
            var result = grid
            for r in 0..<n {
                for c in 0..<n {
                    guard var cell = grid[r, c] else { continue }
                    if neighborCount(grid, r, c) >= minNeighbors {
                        cell.color = color
                        result[r, c] = cell
                    }
                }
            }
            return result

        case .majorityRecolor(let color):
            var counts: [Int: Int] = [:]
            for cell in grid.cells.compactMap({ $0 }) {
                counts[cell.shape, default: 0] += 1
            }
            guard let majorityShape = counts.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) })?.key else {
                return grid
            }
            var result = grid
            for i in result.cells.indices {
                guard var cell = result.cells[i] else { continue }
                if cell.shape == majorityShape {
                    cell.color = color
                    result.cells[i] = cell
                }
            }
            return result

        case .symmetryFill:
            var result = grid
            for r in 0..<n {
                for c in 0..<n {
                    if result[r, c] == nil, let mirrored = grid[r, n - 1 - c] {
                        result[r, c] = mirrored
                    }
                }
            }
            return result

        case .compose(let first, let second):
            return second.apply(first.apply(grid))
        }
    }
}

func neighborCount(_ grid: Grid, _ r: Int, _ c: Int) -> Int {
    let directions = [(-1, 0), (1, 0), (0, -1), (0, 1)]
    var count = 0
    for (dr, dc) in directions {
        let nr = r + dr
        let nc = c + dc
        if nr >= 0, nr < grid.size, nc >= 0, nc < grid.size, grid[nr, nc] != nil {
            count += 1
        }
    }
    return count
}
