import Combine
import SwiftUI
import UIKit

enum TrickOutcome: Equatable {
    case answering
    case correct
    case wrong
    case timeout
    case gameOver
}

final class TrickSession: ObservableObject {
    @Published var round: TrickRound
    @Published var level: Int = 1
    @Published var score: Int = 0
    @Published var streak: Int = 0
    @Published var hearts: Int = 3
    @Published var timeRemaining: Double
    @Published var timeLimit: Double
    @Published var outcome: TrickOutcome = .answering
    @Published var selected: Int?
    @Published var gained: Int = 0

    private var generator: TrickGenerator

    init() {
        var generator = TrickGenerator(seed: UInt64.random(in: 1...UInt64.max))
        let first = generator.next(level: 1)
        self.generator = generator
        self.round = first
        let limit = TrickSession.limit(for: 1)
        self.timeLimit = limit
        self.timeRemaining = limit
    }

    static func limit(for level: Int) -> Double {
        max(2.0, 5.2 - Double(level) * 0.14)
    }

    func tick(_ delta: Double) {
        guard outcome == .answering else { return }
        timeRemaining = max(0, timeRemaining - delta)
        if timeRemaining <= 0 {
            fail(timeout: true)
        }
    }

    func choose(_ index: Int) {
        guard outcome == .answering, index >= 0, index < round.cards.count else { return }
        selected = index
        if index == round.answer {
            succeed()
        } else {
            fail(timeout: false)
        }
    }

    func advance() {
        guard outcome == .correct || outcome == .wrong || outcome == .timeout else { return }
        level += 1
        round = generator.next(level: level)
        let limit = TrickSession.limit(for: level)
        timeLimit = limit
        timeRemaining = limit
        selected = nil
        gained = 0
        outcome = .answering
    }

    func restart() {
        generator = TrickGenerator(seed: UInt64.random(in: 1...UInt64.max))
        level = 1
        score = 0
        streak = 0
        hearts = 3
        selected = nil
        gained = 0
        outcome = .answering
        round = generator.next(level: 1)
        let limit = TrickSession.limit(for: 1)
        timeLimit = limit
        timeRemaining = limit
    }

    private func succeed() {
        let timeBonus = Int((timeRemaining / max(1, timeLimit)) * 12)
        gained = 10 + level + timeBonus + min(streak, 10) * 2
        score += gained
        streak += 1
        outcome = .correct
        let best = UserDefaults.standard.integer(forKey: "trick.bestScore")
        if score > best {
            UserDefaults.standard.set(score, forKey: "trick.bestScore")
        }
    }

    private func fail(timeout: Bool) {
        streak = 0
        hearts = max(0, hearts - 1)
        if hearts == 0 {
            outcome = .gameOver
        } else {
            outcome = timeout ? .timeout : .wrong
        }
    }
}

struct TrickGameView: View {
    @StateObject private var session = TrickSession()
    @Environment(\.dismiss) private var dismiss
    @AppStorage("trick.bestScore") private var bestScore = 0

    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 8) {
                header

                ScrollView {
                    VStack(spacing: 14) {
                        promptCard
                        cardsGrid
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 26)
                }
            }

            if session.outcome == .gameOver {
                trickGameOver
            }
        }
        .onReceive(timer) { _ in
            session.tick(0.1)
        }
        .onChange(of: session.outcome) { newValue in
            switch newValue {
            case .correct:
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                    if session.outcome == .correct {
                        session.advance()
                    }
                }
            case .wrong, .timeout:
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                    if session.outcome == .wrong || session.outcome == .timeout {
                        session.advance()
                    }
                }
            case .gameOver:
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            default:
                break
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(spacing: 8) {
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
                    Text("خدعة")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                    Text("المستوى \(session.level)")
                        .font(.caption)
                        .foregroundColor(QTheme.muted)
                }

                Spacer()

                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: index < session.hearts ? "heart.fill" : "heart")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(index < session.hearts ? QTheme.bad : QTheme.muted.opacity(0.5))
                    }
                }
            }

            HStack(spacing: 8) {
                Label("\(session.score)", systemImage: "star.fill")
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.warn)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(QTheme.warn.opacity(0.12), in: Capsule())
                Label("×\(session.streak)", systemImage: "flame.fill")
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(QTheme.accent.opacity(0.12), in: Capsule())
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "trophy.fill")
                        .font(.caption2)
                    Text("\(max(bestScore, session.score))")
                        .font(.caption.weight(.bold))
                }
                .foregroundColor(QTheme.muted)
            }

            GeometryReader { geometry in
                let ratio = session.timeLimit > 0
                    ? max(0, min(1, session.timeRemaining / session.timeLimit))
                    : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.07))
                    Capsule()
                        .fill(ratio > 0.5 ? QTheme.good : (ratio > 0.25 ? QTheme.warn : QTheme.bad))
                        .frame(width: max(4, geometry.size.width * CGFloat(ratio)))
                        .animation(.linear(duration: 0.1), value: ratio)
                }
            }
            .frame(height: 6)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var promptCard: some View {
        VStack(spacing: 10) {
            Text(session.round.rule.prompt)
                .font(.subheadline.weight(.heavy))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let target = session.round.target {
                VStack(spacing: 5) {
                    Text("الهدف")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                    ShapeGlyph(kind: target.shape)
                        .fill(Palette.color(target.color))
                        .frame(width: 52, height: 52)
                        .padding(12)
                        .background(QTheme.row, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }

            if session.outcome == .wrong || session.outcome == .timeout {
                Text(session.outcome == .timeout ? "الوقت خلص!" : "غلط! بص على الإجابة الصح")
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.bad)
            } else if session.outcome == .correct {
                Text("صح! +\(session.gained)")
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.good)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .cardStyle()
    }

    private var cardsGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            ForEach(0..<session.round.cards.count, id: \.self) { index in
                Button {
                    session.choose(index)
                } label: {
                    cardTile(index)
                }
                .buttonStyle(.plain)
                .disabled(session.outcome != .answering)
            }
        }
    }

    private func cardTile(_ index: Int) -> some View {
        let card = session.round.cards[index]
        let isAnswer = index == session.round.answer
        let isSelected = session.selected == index

        var border = QTheme.stroke
        var line: CGFloat = 1
        var badge: String?

        if session.outcome != .answering {
            if isAnswer {
                border = QTheme.good
                line = 3
                badge = "checkmark.circle.fill"
            } else if isSelected {
                border = QTheme.bad
                line = 3
                badge = "xmark.circle.fill"
            }
        }

        return ZStack(alignment: .topTrailing) {
            ShapeGlyph(kind: card.shape)
                .fill(Palette.color(card.color))
                .frame(width: 56, height: 56)
                .frame(maxWidth: .infinity, minHeight: 120)
            if let badge = badge {
                Image(systemName: badge)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(isAnswer ? QTheme.good : QTheme.bad)
                    .padding(8)
            }
        }
        .background(QTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(border, lineWidth: line)
        )
    }

    private var trickGameOver: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "bolt.slash.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundColor(QTheme.warn)
                Text("خلصت القلوب!")
                    .font(.title3.weight(.heavy))
                    .foregroundColor(.white)
                HStack(spacing: 10) {
                    VStack(spacing: 3) {
                        Text("\(session.score)")
                            .font(.headline.weight(.heavy))
                            .foregroundColor(QTheme.warn)
                        Text("نقاطك")
                            .font(.caption2)
                            .foregroundColor(QTheme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(QTheme.row, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(spacing: 3) {
                        Text("\(bestScore)")
                            .font(.headline.weight(.heavy))
                            .foregroundColor(QTheme.accent)
                        Text("أفضل نتيجة")
                            .font(.caption2)
                            .foregroundColor(QTheme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(QTheme.row, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button {
                    session.restart()
                } label: {
                    Label("العب تاني", systemImage: "arrow.clockwise")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(QTheme.accent)

                Button {
                    dismiss()
                } label: {
                    Text("الرئيسية")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .tint(.white)
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(QTheme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(QTheme.stroke, lineWidth: 1)
            )
            .padding(.horizontal, 22)
        }
    }
}
