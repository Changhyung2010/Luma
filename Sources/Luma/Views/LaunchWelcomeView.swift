import SwiftUI

struct LaunchWelcomeView: View {
    private enum Page: Int, CaseIterable {
        case intro
        case finish

        var heading: LocalizedStringKey {
            switch self {
            case .intro: return "Welcome to\nLuma"
            case .finish: return "Ready to Begin"
            }
        }

        var subheading: LocalizedStringKey {
            switch self {
            case .intro:
                return "A gentle daily cognitive wellness app. Short exercises support memory, focus, and language."
            case .finish:
                return "You can adjust voice, language, and accessibility settings anytime from Settings."
            }
        }
    }

    @EnvironmentObject var audio: AudioManager
    @EnvironmentObject var haptics: HapticsManager
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppSettingsKeys.reduceMotionEnabled) private var userReduceMotion = false

    let finishWelcome: () -> Void

    @State private var page: Page = .intro
    @State private var isScienceSheetOpen = false

    private var shouldAnimateLess: Bool { systemReduceMotion || userReduceMotion }

    var body: some View {
        ZStack {
            theme.groupedBackground
                .ignoresSafeArea()

            VStack(spacing: 16) {
                headerBlock
                    .padding(.top, 30)

                ScrollView(showsIndicators: false) {
                    pageBody
                        .padding(24)
                        .frame(maxWidth: 600)
                        .background(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .fill(Color(.systemBackground).opacity(shouldAnimateLess ? 0.96 : 0.92))
                                .shadow(color: Color.black.opacity(0.08), radius: 15, y: 10)
                        )
                        .padding(.horizontal, 12)
                        .padding(.top, 14)
                }
            }
            .padding(.horizontal, 20)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                footerButtons
                    .padding(.horizontal, 24)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
                    .background(Color.clear)
            }
            .animation(shouldAnimateLess ? nil : .easeOut(duration: 0.3), value: page)
        }
        .sheet(isPresented: $isScienceSheetOpen) {
            ScienceLearnMoreView()
        }
        .onAppear {
            let introSpeech = AppLocalizer.text("Welcome to Luma. This app provides science-backed daily exercises for memory, focus, and language.")
            audio.speak(introSpeech)
        }
    }

    private var headerBlock: some View {
        VStack(alignment: .center, spacing: 6) {
            Text(page.heading)
                .font(.largeTitle.bold())
                .lineSpacing(2)
                .multilineTextAlignment(.center)
            Text(page.subheading)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    @ViewBuilder
    private var pageBody: some View {
        switch page {
        case .intro:
            VStack(spacing: 18) {
                LaunchInfoCard(
                    heading: "Submission by Changhyung Lee",
                    bodyText: "This app is my Swift Student Challenge 2026 submission."
                )
                LaunchInfoCard(
                    symbol: "sparkles",
                    heading: "What This App Is",
                    bodyText: "Luma offers gentle daily exercises. They support memory, focus, and language."
                )
                ResearchHighlightCard()
                LaunchInfoCard(
                    symbol: "checkmark.seal.fill",
                    heading: "Science-Backed Design",
                    bodyText: "Sessions follow cognitive principles for memory, attention, and language engagement.",
                    buttonLabel: "Learn More"
                ) {
                    haptics.lightTap()
                    isScienceSheetOpen = true
                }
            }
        case .finish:
            VStack(spacing: 18) {
                Text("Ready to begin using Luma? We'll guide you through daily sessions with gentle pacing.")
                    .font(.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                Label("Get Started", systemImage: "arrow.right.circle.fill")
                    .font(.title2.bold())
                    .foregroundStyle(theme.accentColor)
            }
        }
    }

    private var footerButtons: some View {
        HStack {
            Button("Back") {
                withAnimation {
                    page = Page(rawValue: max(0, page.rawValue - 1)) ?? .intro
                }
            }
            .font(.headline)
            .buttonStyle(.plain)
            .disabled(page == .intro)

            Spacer()

            Button(page == .finish ? LocalizedStringKey("Finish Setup") : LocalizedStringKey("Next")) {
                withAnimation {
                    if page == .finish {
                        haptics.lightTap()
                        finishWelcome()
                    } else {
                        page = Page(rawValue: page.rawValue + 1) ?? .finish
                    }
                }
            }
            .font(.headline)
            .frame(minWidth: 90)
            .padding(.vertical, 14)
            .padding(.horizontal, 24)
            .background(theme.accentColor)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .frame(maxWidth: .infinity)
    }
}

private struct LaunchInfoCard: View {
    @Environment(\.appTheme) private var theme
    let symbol: String?
    let heading: String
    let bodyText: String
    let buttonLabel: String?
    let onTap: (() -> Void)?

    init(
        symbol: String? = nil,
        heading: String,
        bodyText: String,
        buttonLabel: String? = nil,
        onTap: (() -> Void)? = nil
    ) {
        self.symbol = symbol
        self.heading = heading
        self.bodyText = bodyText
        self.buttonLabel = buttonLabel
        self.onTap = onTap
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(theme.accentColor)
                        .frame(width: 34, height: 34)
                        .background(theme.accentColor.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(LocalizedStringKey(heading))
                        .font(.headline)
                    Text(LocalizedStringKey(bodyText))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }

            if let buttonLabel, let onTap {
                Button(action: onTap) {
                    Text(LocalizedStringKey(buttonLabel))
                }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.accentColor)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.secondaryGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(theme.separatorColor, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ResearchHighlightCard: View {
    @Environment(\.appTheme) private var theme
    private let keyFact: LocalizedStringKey = "Short daily exercises help maintain mental engagement across memory, focus, and language."

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "brain.head.profile")
                    .font(.title3.bold())
                    .foregroundStyle(theme.accentColor)
                Text("Research Highlight")
                    .font(.headline)
            }
            Text(keyFact)
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.groupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(theme.separatorColor, lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.05), radius: 6, y: 3)
    }
}

private struct ScienceLearnMoreView: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.dismiss) private var closeSheet

    private let storyKey = "Science narrative body"

    private let judgeNotes: [String] = [
        "Science stat 1",
        "Science stat 2",
        "Science stat 3",
        "Science stat 4",
        "Science stat 5"
    ]

    private let researchFoundations: [String] = [
        "Baddeley & Hitch working-memory model (multi-component memory system).",
        "Stroop effect (1935): selective attention and interference control.",
        "Go/No-Go inhibitory paradigms: response inhibition under time pressure.",
        "Neuroplasticity literature: repeated cognitive engagement can preserve function."
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Why Luma")
                        .font(.title2.bold())

                    Text(LocalizedStringKey(storyKey))
                        .font(.body)
                        .foregroundStyle(.primary)

                    Text("Quick Reference Stats for Judges")
                        .font(.headline)

                    ForEach(judgeNotes, id: \.self) { note in
                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                                .font(.body.bold())
                            Text(LocalizedStringKey(note))
                                .font(.body)
                                .foregroundStyle(.primary)
                        }
                    }

                    Text("Research Foundations")
                        .font(.headline)

                    ForEach(researchFoundations, id: \.self) { reference in
                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                                .font(.body.bold())
                            Text(reference)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Privacy-First Research Position")
                            .font(.headline)
                        Text("All cognitive data is processed on-device. No cloud analytics. No tracking.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(theme.secondaryGroupedBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(theme.groupedBackground)
            .navigationTitle("Science-Backed Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        closeSheet()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
