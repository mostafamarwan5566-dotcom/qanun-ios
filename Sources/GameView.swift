import Combine
import SwiftUI
import UIKit

struct GameView: View {
    @StateObject private var session: GameSession
    @Environment(\.dismiss) private var dismiss

    private let title: String
    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    init(config: GameConfig) {
        _session = StateObject(wrappedValue: GameSession(mode: config.mode))
        self.title = config.title
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(spacing: 14) {
                        examplesCard
                        testCard
                        if session.hintShown {
                            hintBanner
                        }
                        if session.outcome == .wrong || session.outcome == .timeout {
                            feedbackCard
                        }
                        if session.outcome == .answering && !session.hintShown {
                            controls
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 28)
                }
            }

            if session.outcome == .correct {
                correctToast
            }

            if session.outcome == .gameOver {
                GameOverOverlay(session: session, title: title, onHome: { dismiss() })
            }
        }
        .onReceive(timer) { _ in
            session.tick(0.1)
        }
        .onChange(of: session.outcome) { newValue in
            switch newValue {
            case .correct:
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    if session.outcome == .correct {
                        session.advance()
                    }
                }
            case .wrong, .timeout:
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            case .gameOver:
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            default:
                break
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Top bar

    private var topBar: some View {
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
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                    Text("المستوى \(session.level)")
                        .font(.caption)
                        .foregroundColor(QTheme.muted)
                }

                Spacer()

                if session.isTimed {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { index in
                            Image(systemName: index < session.hearts ? "heart.fill" : "heart")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(index < session.hearts ? QTheme.bad : QTheme.muted.opacity(0.5))
                        }
                    }
                } else {
                    Text("بدون ضغط")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(QTheme.accent2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(QTheme.accent2.opacity(0.14), in: Capsule())
                }
            }

            HStack(spacing: 8) {
                chip(icon: "star.fill", text: "\(session.score)", tint: QTheme.warn)
                chip(icon: "flame.fill", text: "×\(session.streak)", tint: QTheme.accent)
                Spacer()
            }

            if session.isTimed {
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
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private func chip(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2.weight(.bold))
            Text(text)
                .font(.caption.weight(.bold))
        }
        .foregroundColor(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint.opacity(0.12), in: Capsule())
    }

    // MARK: - Puzzle

    private var examplesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("اكتشف القانون من المثالين", systemImage: "sparkles")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)

            ForEach(Array(session.puzzle.examples.enumerated()), id: \.offset) { _, example in
                ExampleRowView(example: example, gridSide: 92)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .cardStyle()
    }

    private var testCard: some View {
        VStack(spacing: 12) {
            Text("طبّق القانون على الشكل ده")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)

            GridView(grid: session.puzzle.test)
                .frame(width: 168, height: 168)

            Text("اختار الإجابة الصح")
                .font(.caption)
                .foregroundColor(QTheme.muted)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ],
                spacing: 10
            ) {
                ForEach(Array(session.puzzle.options.enumerated()), id: \.offset) { index, option in
                    Button {
                        session.choose(index)
                    } label: {
                        OptionCard(
                            grid: option,
                            borderColor: borderColor(for: index),
                            lineWidth: lineWidth(for: index),
                            badge: badge(for: index),
                            badgeColor: badgeColor(for: index)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(session.outcome != .answering)
                }
            }
        }
        .padding(16)
        .cardStyle()
    }

    private func borderColor(for index: Int) -> Color {
        let answer = session.puzzle.answerIndex
        switch session.outcome {
        case .answering:
            return QTheme.stroke
        case .correct:
            return index == answer ? QTheme.good : QTheme.stroke
        case .wrong, .timeout, .gameOver:
            if index == answer { return QTheme.good }
            if index == session.selected { return QTheme.bad }
            return QTheme.stroke
        }
    }

    private func lineWidth(for index: Int) -> CGFloat {
        let answer = session.puzzle.answerIndex
        if session.outcome == .answering { return 1 }
        if index == answer { return 2.5 }
        if index == session.selected { return 2.5 }
        return 1
    }

    private func badge(for index: Int) -> String? {
        let answer = session.puzzle.answerIndex
        if session.outcome == .answering { return nil }
        if index == answer { return "checkmark.circle.fill" }
        if index == session.selected { return "xmark.circle.fill" }
        return nil
    }

    private func badgeColor(for index: Int) -> Color {
        index == session.puzzle.answerIndex ? QTheme.good : QTheme.bad
    }

    private var hintBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .foregroundColor(QTheme.warn)
            VStack(alignment: .leading, spacing: 3) {
                Text("القانون")
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.warn)
                Text(session.puzzle.rule.text)
                    .font(.footnote)
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(QTheme.warn.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(QTheme.warn.opacity(0.3), lineWidth: 1)
        )
    }

    private var controls: some View {
        HStack {
            PillButton(
                title: session.isTimed ? "افتح القانون (نص النقاط)" : "اعرض القانون",
                icon: "lightbulb",
                tint: QTheme.warn
            ) {
                session.revealHint()
            }
            Spacer()
        }
    }

    private var feedbackCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "xmark.octagon.fill")
                    .foregroundColor(QTheme.bad)
                Text(session.outcome == .timeout ? "الوقت خلص!" : "مش دي الإجابة")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Spacer()
                if session.isTimed {
                    Text("قلوب: \(session.hearts)")
                        .font(.caption)
                        .foregroundColor(QTheme.muted)
                }
            }
            Text(session.puzzle.rule.text)
                .font(.footnote)
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                session.advance()
            } label: {
                Text("فهمت — كمّل")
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

    private var correctToast: some View {
        VStack {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                Text("صح! +\(session.gained)")
            }
            .font(.subheadline.weight(.bold))
            .foregroundColor(Color(red: 0.02, green: 0.14, blue: 0.08))
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(QTheme.good, in: Capsule())
            .shadow(color: .black.opacity(0.35), radius: 12, y: 5)
            .padding(.top, 10)
            Spacer()
        }
        .transition(.move(edge: .top).combined(with: .opacity))
        .allowsHitTesting(false)
    }
}

struct GameOverOverlay: View {
    @ObservedObject var session: GameSession
    let title: String
    let onHome: () -> Void

    private var progress: ProgressStore { ProgressStore.shared }

    init(session: GameSession, title: String, onHome: @escaping () -> Void) {
        self.session = session
        self.title = title
        self.onHome = onHome
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundColor(QTheme.accent2)

                Text("انتهت المحاولات")
                    .font(.title3.weight(.heavy))
                    .foregroundColor(.white)

                Text("وصلت للمستوى \(session.puzzle.level)")
                    .font(.subheadline)
                    .foregroundColor(QTheme.muted)

                HStack(spacing: 10) {
                    resultTile(title: "نقاطك", value: "\(session.score)", tint: QTheme.warn)
                    resultTile(title: "أفضل نتيجة", value: "\(progress.bestScore)", tint: QTheme.accent)
                    resultTile(title: "أطول سلسلة", value: "\(progress.bestStreak)", tint: QTheme.good)
                }

                if let key = session.dailyKey {
                    Text("أفضل نتيجة في تحدي اليوم: \(progress.dailyBest(for: key))")
                        .font(.caption)
                        .foregroundColor(QTheme.muted)
                }

                VStack(spacing: 10) {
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
                        onHome()
                    } label: {
                        Text("الرئيسية")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                }
                .padding(.top, 4)
            }
            .padding(22)
            .frame(maxWidth: 360)
            .background(QTheme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(QTheme.stroke, lineWidth: 1)
            )
            .padding(.horizontal, 22)
        }
    }

    private func resultTile(title: String, value: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline.weight(.heavy))
                .foregroundColor(tint)
            Text(title)
                .font(.caption2)
                .foregroundColor(QTheme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(QTheme.row, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
