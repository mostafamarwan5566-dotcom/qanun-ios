import SwiftUI

enum ExtraMode: String, Identifiable {
    case mirror
    case weight
    case pulse
    case trick

    var id: String { rawValue }
}

struct HomeView: View {
    @EnvironmentObject private var progress: ProgressStore

    @State private var activeConfig: GameConfig?
    @State private var extraMode: ExtraMode?
    @State private var showTutorial = false
    @State private var showEncyclopedia = false
    @State private var showPracticeChooser = false

    @AppStorage("mirror.bestLevel") private var mirrorBest = 0
    @AppStorage("weight.bestLevel") private var weightBest = 0
    @AppStorage("pulse.bestLevel") private var pulseBest = 0
    @AppStorage("trick.bestScore") private var trickBest = 0

    private var todayKey: String { DailyKey.today() }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView {
                VStack(spacing: 14) {
                    hero
                    sectionTitle("قانون — لعبة اكتشاف القواعد")
                    statsRow
                    endlessCard

                    HStack(spacing: 12) {
                        dailyCard
                        practiceCard
                    }

                    HStack(spacing: 12) {
                        tutorialButton
                        encyclopediaButton
                    }

                    sectionTitle("ألعاب تانية — كلها لانهائية")
                    modeCard(
                        .mirror,
                        title: "مرايا",
                        subtitle: "لف المرايات ووصّل شعاع الليزر للمرمى الأخضر",
                        icon: "arrow.triangle.turn.up.right.diamond.fill",
                        tint: QTheme.accent,
                        best: mirrorBest > 0 ? "أعلى مستوى: \(mirrorBest)" : "لسه ما لعبتش"
                    )
                    modeCard(
                        .weight,
                        title: "وزن",
                        subtitle: "موازين متوازنة: استنتج مين الأثقل ومين الأخف بالمنطق",
                        icon: "scalemass.fill",
                        tint: QTheme.accent2,
                        best: weightBest > 0 ? "أعلى مستوى: \(weightBest)" : "لسه ما لعبتش"
                    )
                    modeCard(
                        .pulse,
                        title: "نبض",
                        subtitle: "احفظ النمط وطبّق التحويل المطلوب من دماغك",
                        icon: "waveform.path.ecg",
                        tint: QTheme.good,
                        best: pulseBest > 0 ? "أعلى مستوى: \(pulseBest)" : "لسه ما لعبتش"
                    )
                    modeCard(
                        .trick,
                        title: "خدعة",
                        subtitle: "قاعدة بتتغير كل ثانية — اختار بسرعة وغلّب دماغك",
                        icon: "bolt.fill",
                        tint: QTheme.warn,
                        best: trickBest > 0 ? "أفضل نتيجة: \(trickBest)" : "لسه ما لعبتش"
                    )

                    footerNote
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .fullScreenCover(item: $activeConfig) { config in
            GameView(config: config)
        }
        .fullScreenCover(item: $extraMode) { mode in
            switch mode {
            case .mirror:
                MirrorGameView()
            case .weight:
                WeightGameView()
            case .pulse:
                PulseGameView()
            case .trick:
                TrickGameView()
            }
        }
        .sheet(isPresented: $showTutorial) {
            TutorialView()
        }
        .sheet(isPresented: $showEncyclopedia) {
            EncyclopediaView()
        }
        .confirmationDialog(
            "اختار مستوى المختبر",
            isPresented: $showPracticeChooser,
            titleVisibility: .visible
        ) {
            ForEach(PracticeTier.allCases) { tier in
                Button("\(tier.title) — \(tier.subtitle)") {
                    activeConfig = GameConfig(
                        mode: .practice(tier: tier.rawValue),
                        title: "المختبر: \(tier.title)"
                    )
                }
            }
            Button("إلغاء", role: .cancel) {}
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [QTheme.accent, QTheme.accent2],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 62, height: 62)
                    Text("ق")
                        .font(.system(size: 38, weight: .black))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("قانون")
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("خمس ألعاب ذكاء في تطبيق واحد")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(QTheme.accent)
                }
                Spacer()
            }

            Text("اكتشف القانون المخفي من المثالين، وجّه شعاع الليزر بالمرايا، وازن الأوزان بالمنطق، احفظ النمط وطبّق التحويل، وغلّب الخدعة السريعة — كل الألعاب بتتولّد لحظيًا وملهاش نهاية ومفيش فيها تكرار.")
                .font(.footnote)
                .foregroundColor(QTheme.muted)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
    }

    private func sectionTitle(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.footnote.weight(.bold))
                .foregroundColor(QTheme.muted)
            Spacer()
        }
        .padding(.top, 4)
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: 8) {
            statTile(title: "قانون", value: "\(progress.bestScore)", tint: QTheme.warn)
            statTile(title: "مرايا", value: "\(mirrorBest)", tint: QTheme.accent)
            statTile(title: "وزن", value: "\(weightBest)", tint: QTheme.accent2)
            statTile(title: "نبض", value: "\(pulseBest)", tint: QTheme.good)
        }
    }

    private func statTile(title: String, value: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.footnote.weight(.heavy))
                .foregroundColor(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(QTheme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(QTheme.row, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Qanun actions

    private var endlessCard: some View {
        Button {
            activeConfig = GameConfig(mode: .endless, title: "التحدي اللانهائي")
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "infinity")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 54, height: 54)
                    .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("ابدأ التحدي اللانهائي")
                        .font(.headline.weight(.heavy))
                        .foregroundColor(.white)
                    Text("لغز جديد كل مرة — 3 قلوب ومؤقّت وقوانين مش بتتكرر")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.82))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.left")
                    .font(.headline.weight(.bold))
                    .foregroundColor(.white)
            }
            .padding(18)
            .background(
                LinearGradient(
                    colors: [QTheme.accent2, QTheme.accent],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .shadow(color: QTheme.accent.opacity(0.35), radius: 16, y: 8)
        }
        .buttonStyle(.plain)
    }

    private var dailyCard: some View {
        Button {
            activeConfig = GameConfig(mode: .daily(key: todayKey), title: "تحدي اليوم")
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(QTheme.warn)
                Text("تحدي اليوم")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text(DailyKey.display(todayKey))
                    .font(.caption2)
                    .foregroundColor(QTheme.muted)
                Text("أفضل نتيجة: \(progress.dailyBest(for: todayKey))")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(QTheme.warn)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cardStyle(radius: 20)
        }
        .buttonStyle(.plain)
    }

    private var practiceCard: some View {
        Button {
            showPracticeChooser = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "graduationcap")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(QTheme.good)
                Text("المختبر")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text("اختار مستوى")
                    .font(.caption2)
                    .foregroundColor(QTheme.muted)
                Text("بدون مؤقّت ولا قلوب")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(QTheme.good)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cardStyle(radius: 20)
        }
        .buttonStyle(.plain)
    }

    private var tutorialButton: some View {
        Button {
            showTutorial = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "book.fill")
                    .foregroundColor(QTheme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("إزاي تلعب؟")
                        .font(.footnote.weight(.bold))
                        .foregroundColor(.white)
                    Text("شرح + مثال تفاعلي")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .cardStyle(radius: 18)
        }
        .buttonStyle(.plain)
    }

    private var encyclopediaButton: some View {
        Button {
            showEncyclopedia = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "books.vertical.fill")
                    .foregroundColor(QTheme.accent2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("موسوعة القوانين")
                        .font(.footnote.weight(.bold))
                        .foregroundColor(.white)
                    Text("\(progress.discovered.count) من \(RuleFamily.allCases.count) مكتشف")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .cardStyle(radius: 18)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Extra modes

    private func modeCard(
        _ mode: ExtraMode,
        title: String,
        subtitle: String,
        icon: String,
        tint: Color,
        best: String
    ) -> some View {
        Button {
            extraMode = mode
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(tint)
                    .frame(width: 48, height: 48)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline.weight(.heavy))
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(QTheme.muted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(best)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(tint.opacity(0.9))
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.left")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(QTheme.muted)
            }
            .padding(14)
            .cardStyle(radius: 20)
        }
        .buttonStyle(.plain)
    }

    private var footerNote: some View {
        Text("كل جولة بتتولّد من محرّك عشوائي: الأشكال والألوان والقوانين والخرائط كلها جديدة — مفيش تكرار.")
            .font(.caption2)
            .foregroundColor(QTheme.muted)
            .multilineTextAlignment(.center)
            .padding(.top, 4)
    }
}
