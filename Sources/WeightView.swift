import SwiftUI

final class WeightSession: ObservableObject {
    @Published var puzzle: WeightPuzzle
    @Published var level: Int = 1
    @Published var score: Int = 0
    @Published var streak: Int = 0
    @Published var selected: Int?
    @Published var gained: Int = 0

    private var generator: WeightGenerator

    init() {
        var generator = WeightGenerator(seed: UInt64.random(in: 1...UInt64.max))
        let first = generator.next(level: 1)
        self.generator = generator
        self.puzzle = first
    }

    var revealed: Bool { selected != nil }
    var wasCorrect: Bool { selected == puzzle.answerIndex }

    func choose(_ index: Int) {
        guard selected == nil else { return }
        selected = index
        if index == puzzle.answerIndex {
            gained = 10 + level * 2 + min(streak, 10) * 2
            score += gained
            streak += 1
            let best = UserDefaults.standard.integer(forKey: "weight.bestLevel")
            if level > best {
                UserDefaults.standard.set(level, forKey: "weight.bestLevel")
            }
        } else {
            streak = 0
            gained = 0
        }
    }

    func next() {
        level += 1
        let nextPuzzle = generator.next(level: level)
        puzzle = nextPuzzle
        selected = nil
        gained = 0
    }
}

struct WeightGameView: View {
    @StateObject private var session = WeightSession()
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weight.bestLevel") private var bestLevel = 0

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 8) {
                header

                ScrollView {
                    VStack(spacing: 14) {
                        promptCard
                        comparisonsCard
                        optionsCard
                        if session.revealed && !session.wasCorrect {
                            wrongCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 26)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: session.selected) { newValue in
            guard newValue != nil, session.wasCorrect else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
                if session.selected != nil, session.wasCorrect {
                    session.next()
                }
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
                Text("وزن")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text("المستوى \(session.level)")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)
            }

            Spacer()

            HStack(spacing: 6) {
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
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var promptCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "scalemass.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundColor(QTheme.accent2)
            Text(session.puzzle.askHeaviest ? "أنهي شكل هو الأثقل؟" : "أنهي شكل هو الأخف؟")
                .font(.title3.weight(.heavy))
                .foregroundColor(.white)
            Text("الموازين تحت متوازنة بالظبط. استنتج الأوزان من المقارنات — الأوزان كلها مختلفة.")
                .font(.caption)
                .foregroundColor(QTheme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .cardStyle()
    }

    private var comparisonsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("الموازين")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)

            ForEach(Array(session.puzzle.comparisons.enumerated()), id: \.offset) { _, comparison in
                HStack(spacing: 6) {
                    ForEach(Array(comparison.left.enumerated()), id: \.offset) { _, shape in
                        glyph(shape)
                    }
                    Text("=")
                        .font(.headline.weight(.heavy))
                        .foregroundColor(QTheme.accent)
                        .padding(.horizontal, 4)
                    ForEach(Array(comparison.right.enumerated()), id: \.offset) { _, shape in
                        glyph(shape)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .padding(.horizontal, 10)
                .background(QTheme.row, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(16)
        .cardStyle()
    }

    private func glyph(_ localShape: Int) -> some View {
        let globalShape = session.puzzle.shapes.indices.contains(localShape) ? session.puzzle.shapes[localShape] : 0
        let colorIndex = session.puzzle.colors.indices.contains(localShape) ? session.puzzle.colors[localShape] : 0
        return ShapeGlyph(kind: globalShape)
            .fill(Palette.color(colorIndex))
            .frame(width: 24, height: 24)
            .padding(4)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private var optionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("اختار الإجابة")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ],
                spacing: 10
            ) {
                ForEach(0..<4, id: \.self) { index in
                    Button {
                        session.choose(index)
                    } label: {
                        optionTile(index)
                    }
                    .buttonStyle(.plain)
                    .disabled(session.selected != nil)
                }
            }
        }
        .padding(16)
        .cardStyle()
    }

    private func optionTile(_ index: Int) -> some View {
        let globalShape = session.puzzle.shapes[index]
        let colorIndex = session.puzzle.colors[index]
        let isAnswer = index == session.puzzle.answerIndex
        let isSelected = session.selected == index

        var border = QTheme.stroke
        var line: CGFloat = 1
        var badge: String?

        if session.revealed {
            if isAnswer {
                border = QTheme.good
                line = 2.5
                badge = "checkmark.circle.fill"
            } else if isSelected {
                border = QTheme.bad
                line = 2.5
                badge = "xmark.circle.fill"
            }
        }

        return VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                ShapeGlyph(kind: globalShape)
                    .fill(Palette.color(colorIndex))
                    .frame(width: 46, height: 46)
                    .padding(14)
                if let badge = badge {
                    Image(systemName: badge)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(isAnswer ? QTheme.good : QTheme.bad)
                }
            }
            Text(shapeName(globalShape))
                .font(.footnote.weight(.bold))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(QTheme.row, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(border, lineWidth: line)
        )
    }

    private var wrongCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "xmark.octagon.fill")
                    .foregroundColor(QTheme.bad)
                Text("مش دي الإجابة")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Spacer()
            }
            let answer = session.puzzle.answerIndex
            let globalShape = session.puzzle.shapes[answer]
            Text("الإجابة الصح: \(shapeName(globalShape))")
                .font(.footnote.weight(.semibold))
                .foregroundColor(QTheme.good)

            Button {
                session.next()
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
}
