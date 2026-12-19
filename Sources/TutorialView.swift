import SwiftUI

struct TutorialView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var demo: Puzzle?
    @State private var demoPick: Int?
    @State private var demoRevealed = false

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    introCard
                    stepsCard
                    if let demo = demo {
                        DemoCard(demo: demo)
                    }
                    tipsCard
                    familiesNote
                }
                .padding(16)
                .padding(.bottom, 26)
            }
        }
        .onAppear {
            if demo == nil {
                var generator = PuzzleGenerator(seed: 42, tierOverride: 1)
                demo = generator.nextPuzzle(level: 1)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack {
            Text("إزاي تلعب؟")
                .font(.title2.weight(.heavy))
                .foregroundColor(.white)
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(QTheme.muted)
            }
        }
        .padding(.top, 6)
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("الفكرة", systemImage: "sparkles")
                .font(.subheadline.weight(.bold))
                .foregroundColor(QTheme.accent)
            Text("في كل لغز فيه قانون مخفي بيحوّل شبكة لشبكة. هتشوف مثالين: «قبل» و«بعد». مهمتك تكتشف القانون اللي ينطبق على المثالين، ثم تطبّقه على شبكة جديدة وتختار الشكل الناتج الصح من بين 4 اختيارات.\n\nالقانون مش حاجة ثابتة — كل لغز بيولّد قانون جديد وأشكال وألوان وأدوار مختلفة. مفيش تكرار.")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .cardStyle()
    }

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("خطوات الجولة", systemImage: "list.number")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)

            step(1, "بص على المثالين وقارن كل خانة باللي قصادها — إيه اللي اتغير؟ هل الشبكة كلها اتحركت، ولا ألوان معيّنة، ولا شكل معيّن؟")
            step(2, "استنتج القانون الوحيد اللي ينطبق على المثالين معًا.")
            step(3, "طبّقه على شبكة «جرّب» واختار الإجابة الصح من 4 اختيارات. فيه اختيارات فخّة ناتجة من قوانين قريبة أو خطوة ناقصة.")
            step(4, "الإجابة الصح بتزوّد النقاط والسلسلة (والسرعة بتزوّد أكتر). الغلط أو انتهاء الوقت بياخد قلب من 3. لو القلوب خلصت، الجولة تخلص — وكل مرة تبدأ من جديد بقوانين جديدة.")
            step(5, "زر «افتح القانون» متاح دايماً، بس في التحدي بيقلل نقاط الإجابة للنص. في المختبر مجاني.")
        }
        .padding(16)
        .cardStyle()
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(number)")
                .font(.caption.weight(.heavy))
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(QTheme.accent.opacity(0.35), in: Circle())
            Text(text)
                .font(.footnote)
                .foregroundColor(.white.opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var tipsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("نصايح تخليك أسرع", systemImage: "bolt.fill")
                .font(.subheadline.weight(.bold))
                .foregroundColor(QTheme.warn)
            tip("لو كل الخلايا اتغيّرت بنفس الشكل → القانون على الشبكة كلها (دوران/انعكاس/إزاحة/قلب).")
            tip("لو التغيير مرتبط بلون أو شكل معيّن → ركّز على خلايا النوع ده بس وقارنها في المثالين.")
            tip("لو فيه قانونين ورا بعض، لاحظ الترتيب: حاجة حركت المكان وحاجة غيّرت اللون أو الشكل بعدها.")
            tip("عدد الجيران، الحواف، والأغلبية قوانين خفية: عدّ الخلايا المجاورة وشوف مين اللي اتغيّر.")
            tip("الأشكال والألوان وأدوارها بتتغيّر من لغز للتاني — متفترضش إن شكل معيّن دايمًا بيتحوّل.")
        }
        .padding(16)
        .cardStyle()
    }

    private func tip(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(QTheme.warn)
                .frame(width: 5, height: 5)
                .padding(.top, 6)
            Text(text)
                .font(.caption)
                .foregroundColor(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var familiesNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("١٥ عائلة قوانين", systemImage: "square.grid.2x2.fill")
                .font(.subheadline.weight(.bold))
                .foregroundColor(QTheme.accent2)
            Text("الدوران، الانعكاس، الإزاحة، تبديل الألوان والأشكال، تلوين شكل، تحويل لون لشكل، ملء الفراغات، الحواف، الجيران، القلب، الأغلبية، المرآة الناقصة، والقوانين المركّبة. كل عائلة بتتفتح في موسوعة القوانين أول ما تحل لغز منها.\n\nالمستويات الأولى بقوانين سهلة، وبعدها بتدخل عائلات أعمق، ومن المستوى 12 بتبدأ القوانين المركّبة (قانونين ورا بعض).")
                .font(.footnote)
                .foregroundColor(QTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .cardStyle()
    }
}

struct DemoCard: View {
    let demo: Puzzle

    @State private var pick: Int?
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("جرّب بنفسك")
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)

            ForEach(Array(demo.examples.enumerated()), id: \.offset) { _, example in
                ExampleRowView(example: example, gridSide: 78)
                    .frame(maxWidth: .infinity)
            }

            HStack(alignment: .center, spacing: 14) {
                GridView(grid: demo.test)
                    .frame(width: 118, height: 118)
                VStack(alignment: .leading, spacing: 4) {
                    Text("طبّق القانون واختار الإجابة:")
                        .font(.caption)
                        .foregroundColor(QTheme.muted)
                    if let pick = pick {
                        if pick == demo.answerIndex {
                            Text("صح! ده القانون الصح.")
                                .font(.caption.weight(.bold))
                                .foregroundColor(QTheme.good)
                        } else {
                            Text("مش دي — بص على القانون.")
                                .font(.caption.weight(.bold))
                                .foregroundColor(QTheme.bad)
                        }
                    } else {
                        Text("اضغط على أحد الاختيارات تحت.")
                            .font(.caption)
                            .foregroundColor(QTheme.muted)
                    }
                }
                Spacer(minLength: 0)
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                ForEach(Array(demo.options.enumerated()), id: \.offset) { index, option in
                    Button {
                        pick = index
                        if index == demo.answerIndex {
                            revealed = true
                        }
                    } label: {
                        OptionCard(
                            grid: option,
                            borderColor: borderColor(index),
                            lineWidth: lineWidth(index),
                            badge: badge(index),
                            badgeColor: index == demo.answerIndex ? QTheme.good : QTheme.bad
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            if revealed {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(QTheme.warn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("القانون")
                            .font(.caption.weight(.bold))
                            .foregroundColor(QTheme.warn)
                        Text(demo.rule.text)
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QTheme.warn.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                Button {
                    revealed = true
                } label: {
                    Label("ورّيني القانون", systemImage: "lightbulb.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(QTheme.warn)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .cardStyle()
    }

    private func borderColor(_ index: Int) -> Color {
        if revealed {
            if index == demo.answerIndex { return QTheme.good }
            if index == pick { return QTheme.bad }
            return QTheme.stroke
        }
        return pick == index ? QTheme.accent : QTheme.stroke
    }

    private func lineWidth(_ index: Int) -> CGFloat {
        if revealed {
            if index == demo.answerIndex || index == pick { return 2.5 }
            return 1
        }
        return pick == index ? 2 : 1
    }

    private func badge(_ index: Int) -> String? {
        guard revealed else { return nil }
        if index == demo.answerIndex { return "checkmark.circle.fill" }
        if index == pick { return "xmark.circle.fill" }
        return nil
    }
}

struct EncyclopediaView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var progress = ProgressStore.shared

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("موسوعة القوانين")
                            .font(.title2.weight(.heavy))
                            .foregroundColor(.white)
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(QTheme.muted)
                        }
                    }
                    .padding(.top, 6)

                    Text("بتتفتح لما تحل لغز من العائلة دي. اكتشفت \(progress.discovered.count) من \(RuleFamily.allCases.count).")
                        .font(.footnote)
                        .foregroundColor(QTheme.muted)

                    ForEach(RuleFamily.allCases, id: \.rawValue) { family in
                        let unlocked = progress.discovered.contains(family.rawValue)
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: unlocked ? family.icon : "lock.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(unlocked ? QTheme.accent : QTheme.muted)
                                .frame(width: 34, height: 34)
                                .background(
                                    (unlocked ? QTheme.accent : QTheme.muted).opacity(0.12),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(family.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(unlocked ? .white : QTheme.muted)
                                Text(unlocked ? family.detail : "لسه مش مكتشف — حل لغز من النوع ده عشان يفتح.")
                                    .font(.caption)
                                    .foregroundColor(QTheme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(QTheme.row, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .preferredColorScheme(.dark)
    }
}
