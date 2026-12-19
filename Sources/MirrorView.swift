import Combine
import SwiftUI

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
        traceBeam(cells: cells, size: puzzle.size, emitter: puzzle.emitterIndex)
    }

    func tap(_ row: Int, _ col: Int) {
        guard !solved, row >= 0, col >= 0, row < puzzle.size, col < puzzle.size else { return }
        let index = row * puzzle.size + col
        guard case .mirror(let orientation) = cells[index] else { return }
        cells[index] = .mirror(!orientation)
        moves += 1
        hintIndex = nil
        if traceBeam(cells: cells, size: puzzle.size, emitter: puzzle.emitterIndex).hitTarget {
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
                            Text("دوس على أي مرآة عشان تلفّها 90° — وصّل الشعاع السماوي للمرمى الأخضر.")
                                .font(.caption)
                                .foregroundColor(QTheme.muted)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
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

            HStack(spacing: 4) {
                Image(systemName: "trophy.fill")
                    .font(.caption2)
                Text("\(bestLevel)")
                    .font(.caption.weight(.bold))
            }
            .foregroundColor(QTheme.warn)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(QTheme.warn.opacity(0.12), in: Capsule())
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

        context.fill(
            Path(roundedRect: boardRect, cornerRadius: 24),
            with: .color(QTheme.card)
        )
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
                    context.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(Color.white.opacity(0.035)))

                case .wall:
                    context.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(Color.white.opacity(0.15)))

                case .target:
                    context.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(QTheme.good.opacity(0.16)))
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    let radius = cellSide * 0.26
                    context.stroke(
                        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                        with: .color(QTheme.good),
                        lineWidth: 3
                    )
                    let inner = radius * 0.45
                    context.fill(
                        Path(ellipseIn: CGRect(x: center.x - inner, y: center.y - inner, width: inner * 2, height: inner * 2)),
                        with: .color(QTheme.good)
                    )

                case .emitter(let dir):
                    context.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(QTheme.accent.opacity(0.16)))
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
                    context.fill(triangle, with: .color(QTheme.accent))

                case .mirror(let slash):
                    let highlighted = session.hintIndex == index
                    if highlighted {
                        context.fill(Path(roundedRect: rect, cornerRadius: 8), with: .color(QTheme.warn.opacity(0.25)))
                    }
                    var line = Path()
                    let inset = cellSide * 0.2
                    if slash {
                        line.move(to: CGPoint(x: rect.minX + inset, y: rect.maxY - inset))
                        line.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY + inset))
                    } else {
                        line.move(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset))
                        line.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY - inset))
                    }
                    context.stroke(
                        line,
                        with: .color(highlighted ? QTheme.warn : Color.white),
                        style: StrokeStyle(lineWidth: max(3, cellSide * 0.11), lineCap: .round)
                    )
                }
            }
        }

        let beam = session.beam
        if beam.path.count > 1 {
            var beamPath = Path()
            for (index, point) in beam.path.enumerated() {
                let position = CGPoint(
                    x: originX + (CGFloat(point.c) + 0.5) * cellSide,
                    y: originY + (CGFloat(point.r) + 0.5) * cellSide
                )
                if index == 0 {
                    beamPath.move(to: position)
                } else {
                    beamPath.addLine(to: position)
                }
            }
            context.stroke(
                beamPath,
                with: .color(QTheme.accent.opacity(0.35)),
                style: StrokeStyle(lineWidth: max(7, cellSide * 0.22), lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                beamPath,
                with: .color(QTheme.accent),
                style: StrokeStyle(lineWidth: max(2.5, cellSide * 0.09), lineCap: .round, lineJoin: .round)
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

    private var solvedCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(QTheme.good)
                Text("وصل الشعاع للمرمى!")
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
