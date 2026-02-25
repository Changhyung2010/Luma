import SwiftUI

enum AppLayoutMetrics {
    static let maxContentWidth: CGFloat = .infinity
    static let horizontalPadding: CGFloat = 20
    static let topPadding: CGFloat = 24
    static let bottomPadding: CGFloat = 36
}

enum ActivityCardSizing {
    static func columnWidth(contentWidth: CGFloat, columns: Int, spacing: CGFloat) -> CGFloat {
        guard columns > 0 else { return contentWidth }
        let totalSpacing = spacing * CGFloat(max(columns - 1, 0))
        return max((contentWidth - totalSpacing) / CGFloat(columns), 44)
    }

    static func clamp(_ value: CGFloat, lowerBound: CGFloat, upperBound: CGFloat) -> CGFloat {
        min(max(value, lowerBound), upperBound)
    }
}

struct LiquidGlassCard: ViewModifier {
    @Environment(\.appTheme) private var appTheme

    func body(content: Content) -> some View {
        content
            .background(appTheme.secondaryGroupedBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(appTheme.separatorColor, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
    }
}

struct SeniorFriendlyCard: ViewModifier {
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    let cornerRadius: CGFloat
    let contentPadding: CGFloat

    private var fillColor: Color {
        highContrastEnabled ? Color(.systemBackground) : appTheme.secondaryGroupedBackground
    }

    private var strokeColor: Color {
        highContrastEnabled ? Color.primary.opacity(0.7) : appTheme.separatorColor
    }

    private var strokeWidth: CGFloat {
        highContrastEnabled ? 1.8 : 1
    }

    func body(content: Content) -> some View {
        content
            .padding(contentPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fillColor)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: strokeWidth)
            }
    }
}

struct SeniorPrimaryActionButton: ViewModifier {
    @Environment(\.appTheme) private var appTheme
    @AppStorage(AppSettingsKeys.highContrastEnabled) private var highContrastEnabled = false

    let backgroundColor: Color?
    let minimumHeight: CGFloat
    let cornerRadius: CGFloat

    private var resolvedBackground: Color {
        backgroundColor ?? (highContrastEnabled ? .primary : appTheme.accentColor)
    }

    private var resolvedForeground: Color {
        highContrastEnabled ? Color(.systemBackground) : .white
    }

    func body(content: Content) -> some View {
        content
            .font(.title3.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: minimumHeight)
            .background(resolvedBackground)
            .foregroundStyle(resolvedForeground)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: .black.opacity(highContrastEnabled ? 0 : 0.08), radius: 5, y: 2)
    }
}

struct CenteredContentWidth: ViewModifier {
    let maxWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}

struct AdaptiveScreenScroll<Content: View>: View {
    let maxContentWidth: CGFloat
    let horizontalPadding: CGFloat
    let topPadding: CGFloat
    let bottomPadding: CGFloat
    let contentAlignment: Alignment
    let showsIndicators: Bool
    @ViewBuilder let content: () -> Content

    init(
        maxContentWidth: CGFloat = AppLayoutMetrics.maxContentWidth,
        horizontalPadding: CGFloat = AppLayoutMetrics.horizontalPadding,
        topPadding: CGFloat = AppLayoutMetrics.topPadding,
        bottomPadding: CGFloat = AppLayoutMetrics.bottomPadding,
        contentAlignment: Alignment = .top,
        showsIndicators: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.maxContentWidth = maxContentWidth
        self.horizontalPadding = horizontalPadding
        self.topPadding = topPadding
        self.bottomPadding = bottomPadding
        self.contentAlignment = contentAlignment
        self.showsIndicators = showsIndicators
        self.content = content
    }

    var body: some View {
        GeometryReader { proxy in
            let availableWidth = max(0, proxy.size.width - (horizontalPadding * 2))
            let targetMinWidth = maxContentWidth.isFinite
                ? min(maxContentWidth, availableWidth)
                : availableWidth

            let scroll = ScrollView(showsIndicators: showsIndicators) {
                content()
                    .frame(maxWidth: maxContentWidth, alignment: .topLeading)
                    .frame(
                        minWidth: targetMinWidth,
                        maxWidth: .infinity,
                        minHeight: max(0, proxy.size.height - topPadding - bottomPadding),
                        alignment: contentAlignment
                    )
                    .padding(.horizontal, horizontalPadding)
                    .padding(.top, topPadding)
                    .padding(.bottom, bottomPadding)
            }

            Group {
                if #available(iOS 16.4, *) {
                    scroll.scrollBounceBehavior(.basedOnSize)
                } else {
                    scroll
                }
            }
        }
    }
}

struct LiquidGlassPrimaryButton: ViewModifier {
    @Environment(\.appTheme) private var appTheme

    func body(content: Content) -> some View {
        content
            .font(.title3.bold())
            .padding()
            .frame(maxWidth: .infinity)
            .background(appTheme.accentColor)
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
    }
}

private struct SmoothColorSchemeTransition: ViewModifier {
    let isDarkMode: Bool
    let reduceMotion: Bool

    @State private var overlayOpacity: Double = 0
    @State private var overlayColor: Color = .black
    @State private var pendingFadeOut: DispatchWorkItem?

    func body(content: Content) -> some View {
        content
            .overlay {
                overlayColor
                    .ignoresSafeArea()
                    .opacity(overlayOpacity)
                    .allowsHitTesting(overlayOpacity > 0.05)
            }
            .onAppear {
                overlayColor = isDarkMode ? .black : .white
            }
            .onDisappear {
                pendingFadeOut?.cancel()
            }
            .onValueChange(of: isDarkMode) { nextIsDarkMode in
                animateTransition(toDarkMode: nextIsDarkMode)
            }
    }

    private func animateTransition(toDarkMode nextIsDarkMode: Bool) {
        pendingFadeOut?.cancel()
        overlayColor = nextIsDarkMode ? .black : .white

        guard !reduceMotion else {
            overlayOpacity = 0
            return
        }

        withAnimation(.easeOut(duration: 0.18)) {
            overlayOpacity = 0.55
        }

        let fadeOut = DispatchWorkItem {
            withAnimation(.easeInOut(duration: 0.45)) {
                overlayOpacity = 0
            }
        }
        pendingFadeOut = fadeOut
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: fadeOut)
    }
}

struct SettingsChangeOverlay: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .allowsHitTesting(true)

            VStack(spacing: 14) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .scaleEffect(1.5)

                Text("Applying…")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 26)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.14), radius: 24, y: 8)
        }
    }
}

extension View {
    func liquidGlassCard() -> some View {
        self.modifier(LiquidGlassCard())
    }
    
    func liquidGlassPrimaryButton() -> some View {
        self.modifier(LiquidGlassPrimaryButton())
    }

    func seniorFriendlyCard(cornerRadius: CGFloat = 16, contentPadding: CGFloat = 18) -> some View {
        self.modifier(
            SeniorFriendlyCard(
                cornerRadius: cornerRadius,
                contentPadding: contentPadding
            )
        )
    }

    func seniorPrimaryActionButton(
        background: Color? = nil,
        minimumHeight: CGFloat = 64,
        cornerRadius: CGFloat = 14
    ) -> some View {
        self.modifier(
            SeniorPrimaryActionButton(
                backgroundColor: background,
                minimumHeight: minimumHeight,
                cornerRadius: cornerRadius
            )
        )
    }

    func centeredContentWidth(maxWidth: CGFloat = AppLayoutMetrics.maxContentWidth) -> some View {
        self.modifier(CenteredContentWidth(maxWidth: maxWidth))
    }

    func smoothColorSchemeTransition(isDarkMode: Bool, reduceMotion: Bool) -> some View {
        self.modifier(
            SmoothColorSchemeTransition(
                isDarkMode: isDarkMode,
                reduceMotion: reduceMotion
            )
        )
    }
    
    func defaultBackground() -> some View {
        self.modifier(ThemedDefaultBackground())
    }

    @ViewBuilder
    func onValueChange<Value: Equatable>(
        of value: Value,
        perform action: @escaping (Value) -> Void
    ) -> some View {
        if #available(iOS 17.0, *) {
            self.onChange(of: value) { _, newValue in
                action(newValue)
            }
        } else {
            self.onChange(of: value, perform: action)
        }
    }
}

private struct ThemedDefaultBackground: ViewModifier {
    @Environment(\.appTheme) private var appTheme

    func body(content: Content) -> some View {
        ZStack {
            appTheme.groupedBackground
                .ignoresSafeArea()
            content
        }
    }
}

// Global typography extension
extension View {
    func titleFont() -> some View {
        self.font(.largeTitle.bold())
    }
    
    func bodyFont() -> some View {
        self.font(.title3)
    }
    
    func captionFont() -> some View {
        self.font(.body)
    }
}
