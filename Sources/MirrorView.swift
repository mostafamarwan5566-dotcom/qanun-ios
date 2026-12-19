import Combine
import SwiftUI
import UIKit

func laserColor(_ index: Int) -> Color {
    switch ((index % 3) + 3) % 3 {
    case 0: return QTheme.accent
    case 1: return Color(red: 0.96, green: 0.42, blue: 0.70)
    default: return Color(red: 1.0, green: 0.72, blue: 0.25)
    }
}

enum MirrorMode: Equatable {
    case endless
    case daily(key: String)
    case campaign(chapter: Int, level: Int)
}

struct MirrorLaunch: Identifiable {
    let id = UUID()
    let mode: MirrorMode
}

final class MirrorSession: ObservableObject {
    @Published var puzzle: MirrorPuzzle
    @Published var cells: [LaserCell]
    @Published var level: Int
    @Published var chapter: Int?
    @Published var moves: Int = 0
    @Published var solved = false
    @Published var hintIndex: Int?
    @Published var usedHint = false
    @Published var earnedStars = 0

    let mode: MirrorMode
    private var generator: MirrorGenerator
    private var generatorLevel: Int

    init(mode: MirrorMode) {
        self.mode = mode
        var generator: MirrorGenerator
        var first: MirrorPuzzle
        var startLevel: Int
        var startChapter: Int?

        switch mode {
        case .endless:
            generator = MirrorGenerator(seed: UInt64.random(in: 1...UInt64.max))
            first = generator.next(level: 1)
            startLevel = 1
            startChapter = nil
        case .daily(let key):
            generator = MirrorGenerator(seed: UInt64(key) ?? 20260101)
            first = generator.next(level: 1)
            startLevel = 1
            startChapter = nil
        case .campaign(let chapter, let lvl):
            generator = MirrorGenerator(seed: MirrorCampaign.seed(chapter: chapter, level: lvl))
            first = generator.next(config: MirrorCampaign.config(chapter: chapter, level: lvl), level: lvl)
            startLevel = lvl
            startChapter = chapter
        }

        self.generator = generator
        self.generatorLevel = startLevel
        self.puzzle = first
        self.cells = first.cells
        self.level = startLevel
        self.chapter = startChapter
    }

    var isCampaign: Bool { chapter != nil }

    var title: String {
        if let chapter = chapter, MirrorCampaign.chapterTitles.indices.contains(chapter) {
            return MirrorCampaign.chapterTitles[chapter]
        }
        if case .daily = mode { return "تحدي اليوم" }
        return "مرايا"
    }

    var subtitle: String {
        if chapter != nil {
            return "الفصل \(((chapter ?? 0) + 1)) • المستوى \(level)/\(MirrorCampaign.levelsPerChapter) • \(moves) حركة"
        }
        return "المستوى \(level) • \(moves) حركة"
    }

    var canAdvanceCampaign: Bool {
        guard let chapter = chapter else { return false }
        if level < MirrorCampaign.levelsPerChapter { return true }
        return chapter < MirrorCampaign.chapterCount - 1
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
        guard case .mirror(let state) = cells[index], !puzzle.locked.contains(index) else { return }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        cells[index] = .mirror(1 - state)
        moves += 1
        hintIndex = nil

        let result = traceBeams(cells: cells, size: puzzle.size)
        if puzzle.targetIndices.allSatisfy({ result.hitTargets.contains($0) }) {
            solved = true
            earnedStars = computeStars()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            if let chapter = chapter {
                ProgressStore.shared.recordMirrorResult(
                    chapter: chapter,
                    level: level,
                    stars: earnedStars,
                    moves: moves
                )
            } else {
                let best = UserDefaults.standard.integer(forKey: "mirror.bestLevel")
                if level > best {
                    UserDefaults.standard.set(level, forKey: "mirror.bestLevel")
                }
            }
        }
    }

    func reset() {
        cells = puzzle.cells
        moves = 0
        solved = false
        hintIndex = nil
        usedHint = false
        earnedStars = 0
    }

    func hint() {
        guard !solved else { return }
        usedHint = true
        let wrong = puzzle.solution.keys.filter { index in
            if case .mirror(let current) = cells[index] {
                return current != puzzle.solution[index]
            }
            return false
        }.sorted()
        hintIndex = wrong.first
    }

    func next() {
        if chapter != nil {
            _ = advanceCampaign()
        } else {
            nextEndless()
        }
    }

    private func computeStars() -> Int {
        var stars: Int
        if moves <= puzzle.parMoves {
            stars = 3
        } else if moves <= puzzle.parMoves + 2 {
            stars = 2
        } else {
            stars = 1
        }
        if usedHint && stars == 3 { stars = 2 }
        return stars
    }

    private func clearRunState() {
        moves = 0
        solved = false
        hintIndex = nil
        usedHint = false
        earnedStars = 0
    }

    private func nextEndless() {
        generatorLevel += 1
        level += 1
        let nextPuzzle = generator.next(level: generatorLevel)
        puzzle = nextPuzzle
        cells = nextPuzzle.cells
        clearRunState()
    }

    private func advanceCampaign() -> Bool {
        guard let chapter = chapter else { return false }
        if level < MirrorCampaign.levelsPerChapter {
            loadCampaign(chapter: chapter, level: level + 1)
            return true
        }
        if chapter < MirrorCampaign.chapterCount - 1 {
            loadCampaign(chapter: chapter + 1, level: 1)
            return true
        }
        return false
    }

    private func loadCampaign(chapter: Int, level: Int) {
        self.chapter = chapter
        self.level = level
        generator = MirrorGenerator(seed: MirrorCampaign.seed(chapter: chapter, level: level))
        let nextPuzzle = generator.next(config: MirrorCampaign.config(chapter: chapter, level: level), level: level)
        puzzle = nextPuzzle
        cells = nextPuzzle.cells
        clearRunState()
    }
}

struct MirrorGameView: View {
    @StateObject private var session: MirrorSession
    @Environment(\.dismiss) private var dismiss
    @AppStorage("mirror.bestLevel") private var bestLevel = 0
    @ObservedObject private var progress = ProgressStore.shared

    init(mode: MirrorMode) {
        _session = StateObject(wrappedValue: MirrorSession(mode: mode))
    }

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
        .onChange(of: session.solved) { solved in
            if solved {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        }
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
                Text(session.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text(session.subtitle)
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

                if let chapter = session.chapter {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                        Text("\(progress.mirrorStars(chapter: chapter, level: session.level))/3")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundColor(QTheme.warn)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(QTheme.warn.opacity(0.12), in: Capsule())
                } else {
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
                    let locked = session.puzzle.locked.contains(index)
                    let highlighted = !locked && session.hintIndex == index
                    if highlighted {
                        context.fill(
                            Path(roundedRect: rect, cornerRadius: 8),
                            with: .color(QTheme.warn.opacity(0.25))
                        )
                    }
                    var line = Path()
                    let inset = cellSide * 0.2
                    if state == 0 {
                        line.move(to: CGPoint(x: rect.minX + inset, y: rect.maxY - inset))
                        line.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY + inset))
                    } else {
                        line.move(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset))
                        line.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY - inset))
                    }
                    context.stroke(
                        line,
                        with: .color(locked ? QTheme.warn : (highlighted ? QTheme.warn : Color.white)),
                        style: StrokeStyle(lineWidth: max(3, cellSide * 0.1), lineCap: .round)
                    )
                    if locked {
                        let lw = cellSide * 0.2
                        let lx = rect.maxX - lw - 3
                        let ly = rect.maxY - lw - 2
                        let body = Path(roundedRect: CGRect(x: lx, y: ly + lw * 0.42, width: lw, height: lw * 0.62), cornerRadius: 1.5)
                        context.fill(body, with: .color(QTheme.warn))
                        let shackle = Path(ellipseIn: CGRect(x: lx + lw * 0.2, y: ly, width: lw * 0.6, height: lw * 0.85))
                        context.stroke(shackle, with: .color(QTheme.warn), lineWidth: 1.4)
                    }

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
            if session.isCampaign {
                Text("الأقل: \(session.puzzle.parMoves) حركة")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(QTheme.muted)
            }
        }
    }

    private var helpCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("إزاي المرايا بتلف؟")
                .font(.caption.weight(.bold))
                .foregroundColor(.white)
            Text("كل ضغطة تلف المرآة 90° بين «/» و«\\». المرايا الذهبية مقفولة ومش بتتلف. الماسة الذهبية تقسّم الشعاع لاتجاهين — وصّل كل هدف بلون شعاعه. النجوم: 3 لو خلصت بأقل حركات ومن غير تلميح.")
                .font(.caption2)
                .foregroundColor(QTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cardStyle(radius: 16)
    }

    private var solvedCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(QTheme.good)
                Text(session.isCampaign ? "كل الأهداف اتوصلت!" : "كل الأهداف اتوصلت!")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Spacer()
                if session.isCampaign {
                    Text("\(session.moves) حركة")
                        .font(.caption.weight(.bold))
                        .foregroundColor(QTheme.muted)
                } else {
                    Text("+\(10 + session.level * 2)")
                        .font(.caption.weight(.bold))
                        .foregroundColor(QTheme.good)
                }
            }

            if session.isCampaign {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: index < session.earnedStars ? "star.fill" : "star")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(index < session.earnedStars ? QTheme.warn : QTheme.muted.opacity(0.4))
                    }
                }
                .padding(.vertical, 4)

                Text("الأقل الممكن: \(session.puzzle.parMoves) حركة\(session.usedHint ? " • استخدمت تلميح" : "")")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)

                if session.canAdvanceCampaign {
                    Button {
                        session.next()
                    } label: {
                        Text("المرحلة التالية")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(QTheme.accent)
                } else {
                    Text("مبروك! خلصت رحلة الضوء كاملة.")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(QTheme.good)
                }

                Button {
                    dismiss()
                } label: {
                    Text("الخريطة")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(.white)
            } else {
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
        }
        .padding(16)
        .cardStyle()
    }
}

struct MirrorHomeView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var progress = ProgressStore.shared
    @State private var launch: MirrorLaunch?

    private let chapterTints: [Color] = [
        QTheme.warn,
        QTheme.accent,
        Color(red: 0.96, green: 0.42, blue: 0.70),
        QTheme.accent2,
        QTheme.good
    ]

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    journeyCard
                    quickRow
                    ForEach(0..<MirrorCampaign.chapterCount, id: \.self) { chapter in
                        chapterCard(chapter)
                    }
                    Text("كل مرحلة بتتولّد ببذرة ثابتة والحل مضمون. اجمع النجوم التلاتة في كل مرحلة.")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .padding(16)
                .padding(.bottom, 26)
            }
        }
        .fullScreenCover(item: $launch) { item in
            MirrorGameView(mode: item.mode)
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
                Text("رحلة الضوء")
                    .font(.title3.weight(.heavy))
                    .foregroundColor(.white)
                Text("مرايا • \(MirrorCampaign.chapterCount) فصول • \(MirrorCampaign.totalLevels) مرحلة")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)
            }

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: "star.fill")
                    .font(.caption2)
                Text("\(progress.totalMirrorStars)/\(MirrorCampaign.totalLevels * 3)")
                    .font(.caption.weight(.bold))
            }
            .foregroundColor(QTheme.warn)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(QTheme.warn.opacity(0.12), in: Capsule())
        }
        .padding(.top, 8)
    }

    private var journeyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("تقدمك في الرحلة")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(progress.completedMirrorLevels) من \(MirrorCampaign.totalLevels) مرحلة")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(QTheme.accent)
            }
            GeometryReader { geometry in
                let ratio = Double(progress.completedMirrorLevels) / Double(max(1, MirrorCampaign.totalLevels))
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [QTheme.accent, QTheme.accent2],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(6, geometry.size.width * CGFloat(min(1, ratio))))
                }
            }
            .frame(height: 8)
        }
        .padding(16)
        .cardStyle(radius: 20)
    }

    private var quickRow: some View {
        HStack(spacing: 12) {
            Button {
                launch = MirrorLaunch(mode: .endless)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "infinity")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(QTheme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("لعب لانهائي")
                            .font(.footnote.weight(.bold))
                            .foregroundColor(.white)
                        Text("لغز جديد كل مرة")
                            .font(.caption2)
                            .foregroundColor(QTheme.muted)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .cardStyle(radius: 16)
            }
            .buttonStyle(.plain)

            Button {
                launch = MirrorLaunch(mode: .daily(key: DailyKey.today()))
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "calendar")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(QTheme.warn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("تحدي اليوم")
                            .font(.footnote.weight(.bold))
                            .foregroundColor(.white)
                        Text(DailyKey.display(DailyKey.today()))
                            .font(.caption2)
                            .foregroundColor(QTheme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .frame(maxWidth: .infinity)
                .cardStyle(radius: 16)
            }
            .buttonStyle(.plain)
        }
    }

    private func chapterCard(_ chapter: Int) -> some View {
        let tint = chapterTints[chapter % chapterTints.count]
        let earned = (1...MirrorCampaign.levelsPerChapter).reduce(0) {
            $0 + progress.mirrorStars(chapter: chapter, level: $1)
        }
        let unlockedChapter = chapter == 0
            || progress.mirrorStars(chapter: chapter - 1, level: MirrorCampaign.levelsPerChapter) > 0

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: MirrorCampaign.chapterIcons[chapter % MirrorCampaign.chapterIcons.count])
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(tint)
                    .frame(width: 42, height: 42)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("الفصل \(chapter + 1): \(MirrorCampaign.chapterTitles[chapter])")
                        .font(.subheadline.weight(.heavy))
                        .foregroundColor(.white)
                    Text(MirrorCampaign.chapterSubtitles[chapter])
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                HStack(spacing: 3) {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                    Text("\(earned)/\(MirrorCampaign.levelsPerChapter * 3)")
                        .font(.caption2.weight(.bold))
                }
                .foregroundColor(tint)
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5),
                spacing: 8
            ) {
                ForEach(1...MirrorCampaign.levelsPerChapter, id: \.self) { lvl in
                    levelButton(chapter: chapter, level: lvl, tint: tint, unlocked: unlockedChapter && progress.isMirrorLevelUnlocked(chapter: chapter, level: lvl))
                }
            }
        }
        .padding(14)
        .cardStyle(radius: 20)
    }

    private func levelButton(chapter: Int, level: Int, tint: Color, unlocked: Bool) -> some View {
        let stars = progress.mirrorStars(chapter: chapter, level: level)
        return Button {
            launch = MirrorLaunch(mode: .campaign(chapter: chapter, level: level))
        } label: {
            VStack(spacing: 3) {
                if unlocked {
                    Text("\(level)")
                        .font(.footnote.weight(.heavy))
                        .foregroundColor(.white)
                    HStack(spacing: 1) {
                        ForEach(0..<3, id: \.self) { index in
                            Image(systemName: index < stars ? "star.fill" : "star")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundColor(index < stars ? tint : QTheme.muted.opacity(0.35))
                        }
                    }
                } else {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted.opacity(0.5))
                    Color.clear.frame(height: 8)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(QTheme.row, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(stars > 0 ? tint.opacity(0.5) : QTheme.stroke, lineWidth: 1)
            )
            .opacity(unlocked ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
    }
}
