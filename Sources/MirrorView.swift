import Combine
import SwiftUI

func laserColor(_ index: Int) -> Color {
    switch ((index % 3) + 3) % 3 {
    case 0: return QTheme.accent
    case 1: return Color(red: 0.96, green: 0.42, blue: 0.70)
    default: return Color(red: 1.0, green: 0.72, blue: 0.25)
    }
}

final class MirrorSession: ObservableObject {
    @Published var puzzle: MirrorPuzzle
    @Published var cells: [LaserCell]
    @Published var level: Int = 1
    @Published var moves: Int = 0
    @Published var solved = false
    @Published var hintIndex: Int?

    private var generator: MirrorGenerator

    init() {
        var generator = MirrorGenerator(seed: UInt64.random(in: 1...UInt64.max))
        let first = generator.next(level: 1)
        self.generator = generator
        self.puzzle = first
        self.cells = first.cells
    }

    var beam: BeamResult {
        traceBeams(cells: cells, size: puzzle.size)
    }

    var hitCount: Int {
        let result = beam
        return puzzle.targetIndices.filter { result.hitTargets.contains($0) }.count
    }

    func tap(_ row: Int, _ col: Int) {
        guard !solved, row >= 0, col >= 0, row < puzzle.size, col < puzzle.size else { return }
        let index = row * puzzle.size + col
        guard case .mirror(let state) = cells[index] else { return }

        cells[index] = .mirror((state + 1) % 4)
        moves += 1
        hintIndex = nil

        let result = traceBeams(cells: cells, size: puzzle.size)
        if puzzle.targetIndices.allSatisfy({ result.hitTargets.contains($0) }) {
            solved = true
            let best = UserDefaults.standard.integer(forKey: "mirror.bestLevel")
            if level > best {
                UserDefaults.standard.set(level, forKey: "mirror.bestLevel")
            }
        }
    }

    func reset() {
        cells = puzzle.cells
        moves = 0
        solved = false
        hintIndex = nil
    }

    func hint() {
        guard !solved else { return }
        let wrong = puzzle.solution.keys.filter { index in
            if case .mirror(let current) = cells[index] {
                return current != puzzle.solution[index]
            }
            return false
        }.sorted()
        hintIndex = wrong.first
    }

    func next() {
        level += 1
        let nextPuzzle = generator.next(level: level)
        puzzle = nextPuzzle
        cells = nextPuzzle.cells
        moves = 0
        solved = false
        hintIndex = nil
    }
}

struct MirrorGameView: View {
    @StateObject private var session = MirrorSession()
    @Environment(\.dismiss) private var dismiss
    @AppStorage("mirror.bestLevel") private var bestLevel = 0

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 8) {
                header

                ScrollView {
                    VStack(spacing: 14) {
                        board

                        if session.solved {
                            solvedCard
                        } else {
                            controls
                            helpCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 26)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .background(QTheme.row, in: Circle())
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("مرايا")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text("المستوى \(session.level) • \(session.moves) حركة")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)
            }

            Spacer()

            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "scope")
                        .font(.caption2)
                    Text("\(session.hitCount)/\(session.puzzle.targetIndices.count)")
                        .font(.caption.weight(.bold))
                }
                .foregroundColor(QTheme.good)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(QTheme.good.opacity(0.12), in: Capsule())

                HStack(spacing: 4) {
                    Image(systemName: "trophy.fill")
                        .font(.caption2)
                    Text("\(bestLevel)")
                        .font(.caption.weight(.bold))
                }
                .foregroundColor(QTheme.warn)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(QTheme.warn.opacity(0.12), in: Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var board: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let originX = (geometry.size.width - side) / 2
            let originY = (geometry.size.height - side) / 2
            let cellSide = side / CGFloat(max(1, session.puzzle.size))

            Canvas { context, size in
                drawBoard(context: &context, size: size)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { value in
                    let x = value.location.x - originX
                    let y = value.location.y - originY
                    guard x >= 0, y >= 0, x < side, y < side else { return }
                    let col = Int(x / cellSide)
                    let row = Int(y / cellSide)
                    session.tap(row, col)
                }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 420)
    }

    private func drawBoard(context: inout GraphicsContext, size: CGSize) {
        let n = session.puzzle.size
        let side = min(size.width, size.height)
        let cellSide = side / CGFloat(n)
        let originX = (size.width - side) / 2
        let originY = (size.height - side) / 2
        let boardRect = CGRect(x: originX, y: originY, width: side, height: side)

        let beam = session.beam
        let hitTargets = beam.hitTargets

        context.fill(Path(roundedRect: boardRect, cornerRadius: 24), with: .color(QTheme.card))
        context.stroke(
            Path(roundedRect: boardRect, cornerRadius: 24),
            with: .color(QTheme.stroke),
            lineWidth: 1
        )

        for r in 0..<n {
            for c in 0..<n {
                let rect = CGRect(
                    x: originX + CGFloat(c) * cellSide + 3,
                    y: originY + CGFloat(r) * cellSide + 3,
                    width: cellSide - 6,
                    height: cellSide - 6
                )
                let index = r * n + c
                let cell = session.cells[index]

                switch cell {
                case .empty:
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: 8),
                        with: .color(Color.white.opacity(0.035))
                    )

                case .wall:
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: 8),
                        with: .color(Color.white.opacity(0.16))
                    )

                case .target(let color):
                    let tint = laserColor(color)
                    let isHit = hitTargets.contains(index)
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: 8),
                        with: .color(tint.opacity(isHit ? 0.32 : 0.12))
                    )
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    let radius = cellSide * (isHit ? 0.28 : 0.25)
                    context.stroke(
                        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                        with: .color(tint),
                        lineWidth: isHit ? 3.5 : 2.5
                    )
                    if isHit {
                        let inner = radius * 0.5
                        context.fill(
                            Path(ellipseIn: CGRect(x: center.x - inner, y: center.y - inner, width: inner * 2, height: inner * 2)),
                            with: .color(tint)
                        )
                    }

                case .emitter(let dir, let color):
                    let tint = laserColor(color)
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: 8),
                        with: .color(tint.opacity(0.15))
                    )
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    let d = laserDirs[dir]
                    let step = cellSide * 0.26
                    let tip = CGPoint(x: center.x + CGFloat(d.1) * step, y: center.y + CGFloat(d.0) * step)
                    let baseCenter = CGPoint(x: center.x - CGFloat(d.1) * step * 0.55, y: center.y - CGFloat(d.0) * step * 0.55)
                    let perp = CGPoint(x: CGFloat(-d.0) * step * 0.6, y: CGFloat(d.1) * step * 0.6)
                    var triangle = Path()
                    triangle.move(to: tip)
                    triangle.addLine(to: CGPoint(x: baseCenter.x + perp.x, y: baseCenter.y + perp.y))
                    triangle.addLine(to: CGPoint(x: baseCenter.x - perp.x, y: baseCenter.y - perp.y))
                    triangle.closeSubpath()
                    context.fill(triangle, with: .color(tint))

                case .mirror(let state):
                    let highlighted = session.hintIndex == index
                    if highlighted {
                        context.fill(
                            Path(roundedRect: rect, cornerRadius: 8),
                            with: .color(QTheme.warn.opacity(0.25))
                        )
                    }
                    var line = Path()
                    let inset = cellSide * 0.2
                    switch state {
                    case 0:
                        line.move(to: CGPoint(x: rect.minX + inset, y: rect.midY))
                        line.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.midY))
                    case 1:
                        line.move(to: CGPoint(x: rect.minX + inset, y: rect.maxY - inset))
                        line.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY + inset))
                    case 2:
                        line.move(to: CGPoint(x: rect.midX, y: rect.minY + inset))
                        line.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - inset))
                    default:
                        line.move(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset))
                        line.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY - inset))
                    }
                    context.stroke(
                        line,
                        with: .color(highlighted ? QTheme.warn : Color.white),
                        style: StrokeStyle(lineWidth: max(3, cellSide * 0.1), lineCap: .round)
                    )

                case .splitter(let slash):
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    let radius = cellSide * 0.3
                    var diamond = Path()
                    diamond.move(to: CGPoint(x: center.x, y: center.y - radius))
                    diamond.addLine(to: CGPoint(x: center.x + radius, y: center.y))
                    diamond.addLine(to: CGPoint(x: center.x, y: center.y + radius))
                    diamond.addLine(to: CGPoint(x: center.x - radius, y: center.y))
                    diamond.closeSubpath()
                    context.fill(diamond, with: .color(QTheme.warn.opacity(0.18)))
                    context.stroke(diamond, with: .color(QTheme.warn), lineWidth: max(2, cellSide * 0.07))
                    var slashLine = Path()
                    let inner = radius * 0.55
                    if slash {
                        slashLine.move(to: CGPoint(x: center.x - inner, y: center.y + inner))
                        slashLine.addLine(to: CGPoint(x: center.x + inner, y: center.y - inner))
                    } else {
                        slashLine.move(to: CGPoint(x: center.x - inner, y: center.y - inner))
                        slashLine.addLine(to: CGPoint(x: center.x + inner, y: center.y + inner))
                    }
                    context.stroke(slashLine, with: .color(QTheme.warn), lineWidth: max(2, cellSide * 0.06))
                }
            }
        }

        // Beams
        for segment in beam.segments {
            let from = CGPoint(
                x: originX + (CGFloat(segment.from.c) + 0.5) * cellSide,
                y: originY + (CGFloat(segment.from.r) + 0.5) * cellSide
            )
            let to = CGPoint(
                x: originX + (CGFloat(segment.to.c) + 0.5) * cellSide,
                y: originY + (CGFloat(segment.to.r) + 0.5) * cellSide
            )
            var line = Path()
            line.move(to: from)
            line.addLine(to: to)
            let tint = laserColor(segment.color)
            context.stroke(
                line,
                with: .color(tint.opacity(0.32)),
                style: StrokeStyle(lineWidth: max(7, cellSide * 0.22), lineCap: .round)
            )
            context.stroke(
                line,
                with: .color(tint),
                style: StrokeStyle(lineWidth: max(2.5, cellSide * 0.085), lineCap: .round)
            )
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            PillButton(title: "إعادة", icon: "arrow.counterclockwise", tint: QTheme.muted) {
                session.reset()
            }
            PillButton(title: "تلميح", icon: "lightbulb.fill", tint: QTheme.warn) {
                session.hint()
            }
            Spacer()
        }
    }

    private var helpCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("إزاي المرايا بتلف؟")
                .font(.caption.weight(.bold))
                .foregroundColor(.white)
            Text("كل ضغطة بتلف المرآة 45°: «—» تعكس الشعاع العمودي وتعدّي الأفقي، «/» و«\\» بيحوّلوا الشعاع 90°، «|» تعكس الأفقي وتعدّي العمودي. الماسة الذهبية بتقسّم الشعاع لاتجاهين — وصّل كل الأهداف.")
                .font(.caption2)
                .foregroundColor(QTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cardStyle(radius: 16)
    }

    private var solvedCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(QTheme.good)
                Text("كل الأهداف اتوصلت!")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Spacer()
                Text("+\(10 + session.level * 2)")
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.good)
            }
            Button {
                session.next()
            } label: {
                Text("المستوى التالي")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(QTheme.accent)
        }
        .padding(16)
        .cardStyle()
    }
}
