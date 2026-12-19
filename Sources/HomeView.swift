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
    @State private var showMirrorHome = false
    @State private var mirrorLaunch: MirrorLaunch?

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
                    journeyCard
                    quickRow
                    sectionTitle("ألعاب إضافية")
                    extraGames
                    qanunExtras
                    footerNote
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .fullScreenCover(isPresented: $showMirrorHome) {
            MirrorHomeView()
        }
        .fullScreenCover(item: $mirrorLaunch) { launch in
            MirrorGameView(mode: launch.mode)
        }
        .fullScreenCover(item: $activeConfig) { config in
            GameView(config: config)
        }
        .fullScreenCover(item: $extraMode) { mode in
            switch mode {
            case .mirror:
                MirrorGameView(mode: .endless)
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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("قانون")
                    .font(.caption.weight(.bold))
                    .foregroundColor(QTheme.accent2)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(QTheme.accent2.opacity(0.14), in: Capsule())
                Text("لعبة الذكاء الإبداعية")
                    .font(.caption)
                    .foregroundColor(QTheme.muted)
                Spacer()
            }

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
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("مرايا")
                        .font(.system(size: 38, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("رحلة الضوء")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(QTheme.accent)
                }
                Spacer()
            }

            Text("لعبة ألغاز إبداعية: لفّ المرايا، قسّم الشعاع بالماسات الذهبية، وصّل الألوان للأهداف، وتخطَّ المرايا المقفولة — 50 مرحلة في 5 فصول بتحديات جديدة، ولانهائي وتحدي يومي.")
                .font(.footnote)
                .foregroundColor(QTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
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

    // MARK: - Journey

    private var journeyCard: some View {
        Button {
            showMirrorHome = true
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 52, height: 52)
                        .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("ابدأ رحلة الضوء")
                            .font(.headline.weight(.heavy))
                            .foregroundColor(.white)
                        Text("٥ فصول • ٥٠ مرحلة • مقسّمات، ألوان، ومرايا مقفولة")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.85))
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "arrow.left")
                        .font(.headline.weight(.bold))
                        .foregroundColor(.white)
                }

                HStack(spacing: 10) {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption2)
                        Text("\(progress.completedMirrorLevels)/\(MirrorCampaign.totalLevels) مرحلة")
                            .font(.caption.weight(.bold))
                    }
                    HStack(spacing: 4) {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                        Text("\(progress.totalMirrorStars) نجمة")
                            .font(.caption.weight(.bold))
                    }
                    Spacer()
                }
                .foregroundColor(.white.opacity(0.9))

                GeometryReader { geometry in
                    let ratio = Double(progress.completedMirrorLevels) / Double(max(1, MirrorCampaign.totalLevels))
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.2))
                        Capsule()
                            .fill(Color.white)
                            .frame(width: max(5, geometry.size.width * CGFloat(min(1, ratio))))
                    }
                }
                .frame(height: 6)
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

    private var quickRow: some View {
        HStack(spacing: 12) {
            Button {
                mirrorLaunch = MirrorLaunch(mode: .endless)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "infinity")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(QTheme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("لانهائي")
                            .font(.footnote.weight(.bold))
                            .foregroundColor(.white)
                        Text(mirrorBest > 0 ? "أعلى مستوى: \(mirrorBest)" : "لغز جديد كل مرة")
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
                mirrorLaunch = MirrorLaunch(mode: .daily(key: todayKey))
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "calendar")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(QTheme.warn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("تحدي اليوم")
                            .font(.footnote.weight(.bold))
                            .foregroundColor(.white)
                        Text(DailyKey.display(todayKey))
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

    // MARK: - Extra games

    private var extraGames: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            extraCard(.weight, title: "وزن", subtitle: "موازين ومنطق", icon: "scalemass.fill", tint: QTheme.accent2, best: weightBest > 0 ? "أعلى مستوى: \(weightBest)" : "لسه ما لعبتش")
            extraCard(.pulse, title: "نبض", subtitle: "ذاكرة وتحويل", icon: "waveform.path.ecg", tint: QTheme.good, best: pulseBest > 0 ? "أعلى مستوى: \(pulseBest)" : "لسه ما لعبتش")
            extraCard(.trick, title: "خدعة", subtitle: "سرعة وتركيز", icon: "bolt.fill", tint: QTheme.warn, best: trickBest > 0 ? "أفضل نتيجة: \(trickBest)" : "لسه ما لعبتش")
            Button {
                activeConfig = GameConfig(mode: .endless, title: "قانون: التحدي اللانهائي")
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(QTheme.accent)
                    Text("قانون")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                    Text("اكتشاف قواعد")
                        .font(.caption2)
                        .foregroundColor(QTheme.muted)
                    Text("أفضل نتيجة: \(progress.bestScore)")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(QTheme.accent.opacity(0.9))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .cardStyle(radius: 18)
            }
            .buttonStyle(.plain)
        }
    }

    private func extraCard(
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
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(tint)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.white)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(QTheme.muted)
                Text(best)
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(tint.opacity(0.9))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .cardStyle(radius: 18)
        }
        .buttonStyle(.plain)
    }

    private var qanunExtras: some View {
        HStack(spacing: 8) {
            PillButton(title: "شرح قانون", icon: "book.fill", tint: QTheme.accent) {
                showTutorial = true
            }
            PillButton(title: "الموسوعة", icon: "books.vertical.fill", tint: QTheme.accent2) {
                showEncyclopedia = true
            }
            PillButton(title: "مختبر", icon: "graduationcap", tint: QTheme.good) {
                showPracticeChooser = true
            }
            Spacer(minLength: 0)
        }
    }

    private var footerNote: some View {
        Text("مرايا: كل مرحلة بتتولّد ببذرة ثابتة والحل مضمون — مفيش تكرار. باقي الألعاب متاحة كإضافات سريعة.")
            .font(.caption2)
            .foregroundColor(QTheme.muted)
            .multilineTextAlignment(.center)
            .padding(.top, 4)
    }
}
