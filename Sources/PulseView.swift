import Combine
import SwiftUI

enum PulsePhase {
    case preview
    case recall
    case result
}

final class PulseSession: ObservableObject {
    @Published var puzzle: PulsePuzzle
    @Published var phase: PulsePhase = .preview
    @Published var selected: Set<Int> = []
    @Published var previewRemaining: Double
    @Published var level: Int = 1
    @Published var score: Int = 0
    @Published var streak: Int = 0
    @Published var lastCorrect = false
    @Published var gained: Int = 0

    private var generator: PulseGenerator

    init() {
        var generator = PulseGenerator(seed: UInt64.random(in: 1...UInt64.max))
        let first = generator.next(level: 1)
        self.generator = generator
        self.puzzle = first
        self.previewRemaining = first.previewSeconds
    }

    func tick(_ delta: Double) {
        guard phase == .preview else { return }
        previewRemaining = max(0, previewRemaining - delta)
        if previewRemaining <= 0 {
            phase = .recall
        }
    }

    func toggle(_ index: Int) {
        guard phase == .recall else { return }
        if selected.contains(index) {
            selected.remove(index)
        } else {
            selected.insert(index)
        }
    }

    func clearSelection() {
        guard phase == .recall else { return }
        selected = []
    }

    func submit() {
        guard phase == .recall else { return }
        lastCorrect = selected == puzzle.answer
        if lastCorrect {
            gained = 10 + level * 3 + min(streak, 10) * 2
            score += gained
            streak += 1
            let best = UserDefaults.standard.integer(forKey: "pulse.bestLevel")
            if level > best {
                UserDefaults.standard.set(level, forKey: "pulse.bestLevel")
            }
        } else {
            streak = 0
            gained = 0
        }
        phase = .result
    }

    func next() {
        level += 1
        let nextPuzzle = generator.next(level: level)
        puzzle = nextPuzzle
        previewRemaining = nextPuzzle.previewSeconds
        phase = .preview
        selected = []
        lastCorrect = false
        gained = 0
    }
}

struct PulseBoard: View {
    let size: Int
    let filled: Set<Int>
    let color: Color
    var onTap: ((Int) -> Void)? = nil

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let originX = (geometry.size.width - side) / 2
            let originY = (geometry.size.height - side) / 2
            let cellSide = side / CGFloat(max(1, size))

            Canvas { context, _ in
                let boardRect = CGRect(x: originX, y: originY, width: side, height: side)
                context.fill(Path(roundedRect: boardRect, cornerRadius: 24), with: .color(QTheme.card))
                context.stroke(
                    Path(roundedRect: boardRect, cornerRadius: 24),
                    with: .color(QTheme.stroke),
                    lineWidth: 1
                )

                for r in 0..<size {
                    for c in 0..<size {
                        let rect = CGRect(
                            x: originX + CGFloat(c) * cellSide + 3,
                            y: originY + CGFloat(r) * cellSide + 3,
                            width: cellSide - 6,
                            height: cellSide - 6
                        )
                        if filled.contains(r * size + c) {
                            context.fill(Path(roundedRect: rect, cornerRadius: 9), with: .color(color))
                        } else {
                            context.fill(
                                Path(roundedRect: rect, cornerRadius: 9),
                                with: .color(Color.white.opacity(0.05))
                            )
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { value in
                    guard let onTap = onTap else { return }
                    let x = value.location.x - originX
                    let y = value.location.y - originY
                    guard x >= 0, y >= 0, x < side, y < side else { return }
                    let col = Int(x / cellSide)
                    let row = Int(y / cellSide)
                    onTap(row * size + col)
                }
            )
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 320)
    }
}

struct PulseGameView: View {
    @StateObject private var session = PulseSession()
    @Environment(\.dismiss) private var dismiss
    @AppStorage("pulse.bestLevel") private var bestLevel = 0

    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 8) {
                header

                ScrollView {
                    VStack(spacing: 14) {
                        switch session.phase {
                        case .preview:
                            previewContent
                        case .recall:
                            recallContent
                        case .result:
                            resultContent
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 26)
                }
            }
        }
        .onReceive(timer) { _ in
            session.tick(0.1)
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
                Text("نبض")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text("المستوى \(session.level)")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)
            }

            Spacer()

            Label("\(session.score)", systemImage: "star.fill")
                .font(.caption.weight(.bold))
                .foregroundColor(QTheme.warn)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(QTheme.warn.opacity(0.12), in: Capsule())
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var previewContent: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Text("احفظ النمط!")
                    .font(.title3.weight(.heavy))
                    .foregroundColor(.white)
                Text("هتشوف النمط لثواني، وبعدها هيتخفي وهيبانلك التحويل المطلوب تطبّقه من دماغك.")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 4) {
                Image(systemName: "eye.fill")
                    .font(.caption)
                    .foregroundColor(QTheme.accent)
                Text(String(format: "%.1f ث", session.previewRemaining))
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.accent)
                Spacer()
            }

            GeometryReader { geometry in
                let ratio = session.puzzle.previewSeconds > 0
                    ? max(0, min(1, session.previewRemaining / session.puzzle.previewSeconds))
                    : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.07))
                    Capsule()
                        .fill(QTheme.accent)
                        .frame(width: max(4, geometry.size.width * CGFloat(ratio)))
                }
            }
            .frame(height: 6)

            PulseBoard(
                size: session.puzzle.size,
                filled: session.puzzle.pattern,
                color: QTheme.accent
            )

            ProgressView()
                .tint(QTheme.accent)
        }
        .padding(16)
        .cardStyle()
    }

    private var recallContent: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Label("طبّق التحويل",
                      systemImage: "brain.head.profile")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(QTheme.accent2)
                Text(session.puzzle.transform.text)
                    .font(.headline.weight(.heavy))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("دوس على الخلايا عشان ترسم الناتج اللي فاكره")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)
            }

            PulseBoard(
                size: session.puzzle.size,
                filled: session.selected,
                color: QTheme.accent2,
                onTap: { index in session.toggle(index) }
            )

            HStack(spacing: 10) {
                PillButton(title: "مسح", icon: "xmark.circle", tint: QTheme.muted) {
                    session.clearSelection()
                }
                Spacer()
                Button {
                    session.submit()
                } label: {
                    Label("تحقق", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(QTheme.good)
            }
        }
        .padding(16)
        .cardStyle()
    }

    private var resultContent: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: session.lastCorrect ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .font(.title3)
                    .foregroundColor(session.lastCorrect ? QTheme.good : QTheme.bad)
                Text(session.lastCorrect ? "صح! +\(session.gained)" : "مش مطابق")
                    .font(.headline.weight(.heavy))
                    .foregroundColor(.white)
                Spacer()
                if !session.lastCorrect {
                    Text("السلسلة رجعت صفر")
                        .font(.caption)
                        .foregroundColor(QTheme.muted)
                }
            }

            Text(session.puzzle.transform.text)
                .font(.footnote.weight(.semibold))
                .foregroundColor(QTheme.warn)
                .multilineTextAlignment(.center)

            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 4) {
                    Text("إجابتك")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                    PulseBoard(
                        size: session.puzzle.size,
                        filled: session.selected,
                        color: session.lastCorrect ? QTheme.good : QTheme.bad
                    )
                    .frame(maxWidth: 140)
                }
                VStack(spacing: 4) {
                    Text("الناتج الصح")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                    PulseBoard(
                        size: session.puzzle.size,
                        filled: session.puzzle.answer,
                        color: QTheme.good
                    )
                    .frame(maxWidth: 140)
                }
            }

            Button {
                session.next()
            } label: {
                Text("التالي")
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
