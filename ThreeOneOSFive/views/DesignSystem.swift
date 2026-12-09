import SwiftUI
import UIKit

enum AppTheme {
    // Obsidian Smoked-Glass + Coral-Rose Palette
    static let pageBackground = Color(red: 0.051, green: 0.055, blue: 0.086)       // #0D0E16
    static let consoleBackground = Color(red: 0.035, green: 0.039, blue: 0.063)    // #090A10
    static let cardBackground = Color(red: 0.082, green: 0.090, blue: 0.141)       // #151724
    static let cardElevated = Color(red: 0.106, green: 0.118, blue: 0.180)         // #1B1E2E
    static let cardBorder = Color(red: 0.157, green: 0.173, blue: 0.259)           // #282C42

    static let accent = Color(red: 1.000, green: 0.361, blue: 0.467)               // #FF5C77
    static let accentBright = Color(red: 1.000, green: 0.455, blue: 0.545)         // #FF748B
    static let accentDim = Color(red: 0.220, green: 0.106, blue: 0.161)            // #381B29

    static let textPrimary = Color(red: 0.957, green: 0.965, blue: 0.984)          // #F4F6FB
    static let textMuted = Color(red: 0.557, green: 0.592, blue: 0.682)            // #8E97AE

    static let okGreen = Color(red: 0.204, green: 0.827, blue: 0.600)              // #34D399
    static let okBackground = Color(red: 0.067, green: 0.169, blue: 0.137)         // #112B23
    static let warnAmber = Color(red: 0.984, green: 0.749, blue: 0.141)            // #FBBF24
    static let errRed = Color(red: 0.973, green: 0.443, blue: 0.443)               // #F87171
    static let errBackground = Color(red: 0.196, green: 0.086, blue: 0.110)        // #32161C

    static let uiBackground = UIColor(red: 0.051, green: 0.055, blue: 0.086, alpha: 1.0)
    static let uiCardBackground = UIColor(red: 0.082, green: 0.090, blue: 0.141, alpha: 1.0)
    static let uiCardElevated = UIColor(red: 0.106, green: 0.118, blue: 0.180, alpha: 1.0)
    static let uiAccent = UIColor(red: 1.000, green: 0.361, blue: 0.467, alpha: 1.0)
    static let uiTextPrimary = UIColor(red: 0.957, green: 0.965, blue: 0.984, alpha: 1.0)
    static let uiTextMuted = UIColor(red: 0.557, green: 0.592, blue: 0.682, alpha: 1.0)

    static let pageInset: CGFloat = 16
    static let rowIconSize: CGFloat = 17
    static let rowIconFrame: CGFloat = 32
    static let fileRowIconSize: CGFloat = 17
    static let fileRowIconFrame: CGFloat = 32
    static let fileRowHeight: CGFloat = 62
    static let appIconSize: CGFloat = 34
    static let emptyIconSize: CGFloat = 32
    static let selectionIconSize: CGFloat = 18
    static let contentCardCornerRadius: CGFloat = 18
    static let contentCardInset: CGFloat = 16
    static let contentCardPadding: CGFloat = 16
    static let floatingDockHeight: CGFloat = 82

    static let accentGradient = LinearGradient(
        colors: [accentBright, accent],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func configureGlobalAppearance() {
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = uiBackground
        navAppearance.shadowColor = UIColor(red: 0.157, green: 0.173, blue: 0.259, alpha: 0.45)
        navAppearance.titleTextAttributes = [
            .foregroundColor: uiTextPrimary,
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold),
        ]
        navAppearance.largeTitleTextAttributes = [
            .foregroundColor: uiTextPrimary,
            .font: UIFont.systemFont(ofSize: 32, weight: .bold),
        ]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
        UINavigationBar.appearance().tintColor = uiAccent

        UITableView.appearance().backgroundColor = uiBackground
        UITableView.appearance().separatorColor = UIColor(red: 0.157, green: 0.173, blue: 0.259, alpha: 0.6)
        UISwitch.appearance().onTintColor = uiAccent
    }
}

struct ObsidianBackdrop: View {
    var body: some View {
        ZStack {
            AppTheme.pageBackground

            RadialGradient(
                colors: [
                    AppTheme.accent.opacity(0.11),
                    AppTheme.accent.opacity(0.02),
                    .clear,
                ],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 360
            )

            RadialGradient(
                colors: [
                    Color(red: 0.24, green: 0.29, blue: 0.56).opacity(0.12),
                    .clear,
                ],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

struct AppCardBorder: View {
    var cornerRadius: CGFloat = AppTheme.contentCardCornerRadius
    var strokeColor: Color = AppTheme.cardBorder

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.10),
                        strokeColor.opacity(0.92),
                        strokeColor.opacity(0.55),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.0
            )
            .accessibilityHidden(true)
    }
}

struct ObsidianCardModifier: ViewModifier {
    var cornerRadius: CGFloat = AppTheme.contentCardCornerRadius
    var elevated: Bool = false
    var topAccent: Bool = false
    var accentColor: Color = AppTheme.accent

    func body(content: Content) -> some View {
        content
            .background(
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(elevated ? AppTheme.cardElevated : AppTheme.cardBackground.opacity(0.94))

                    if topAccent {
                        LinearGradient(
                            colors: [accentColor.opacity(0.95), accentColor, accentColor.opacity(0.35)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(height: 2.5)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
            .overlay {
                AppCardBorder(cornerRadius: cornerRadius)
            }
    }
}

struct ObsidianGroupedListModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(ObsidianBackdrop())
    }
}

extension View {
    func obsidianCard(
        cornerRadius: CGFloat = AppTheme.contentCardCornerRadius,
        elevated: Bool = false,
        topAccent: Bool = false,
        accentColor: Color = AppTheme.accent
    ) -> some View {
        modifier(
            ObsidianCardModifier(
                cornerRadius: cornerRadius,
                elevated: elevated,
                topAccent: topAccent,
                accentColor: accentColor
            )
        )
    }

    func obsidianGroupedList() -> some View {
        modifier(ObsidianGroupedListModifier())
    }
}

struct ObsidianBadge: View {
    let text: String
    var systemImage: String? = nil
    var foreground: Color = AppTheme.accent
    var background: Color = AppTheme.accentDim.opacity(0.85)

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.caption2.weight(.bold))
                .lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(background, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(foreground.opacity(0.28), lineWidth: 0.75)
        )
    }
}

struct ObsidianPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    colors: isEnabled
                        ? [AppTheme.accentBright, AppTheme.accent, AppTheme.accent.opacity(0.88)]
                        : [AppTheme.cardElevated, AppTheme.cardElevated],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isEnabled ? Color.white.opacity(0.18) : AppTheme.cardBorder,
                        lineWidth: 0.8
                    )
            )
            .shadow(
                color: isEnabled ? AppTheme.accent.opacity(configuration.isPressed ? 0.15 : 0.30) : .clear,
                radius: 10,
                y: 4
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.86 : 1.0) : 0.55)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct ObsidianSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppTheme.textPrimary)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                AppTheme.cardElevated,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(AppTheme.cardBorder, lineWidth: 1.0)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1.0) : 0.5)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct AppRowIcon: View {
    let systemName: String
    var tint: Color = AppTheme.accent
    var symbolSize: CGFloat = AppTheme.rowIconSize
    var frameSize: CGFloat = AppTheme.rowIconFrame

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(tint.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(tint.opacity(0.28), lineWidth: 0.75)
                )
            Image(systemName: systemName)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: frameSize, height: frameSize)
        .accessibilityHidden(true)
    }
}

struct AppSearchField: View {
    @Binding var text: String
    let prompt: String
    let clearLabel: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppTheme.accent)
                .accessibilityHidden(true)

            TextField(prompt, text: $text)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(clearLabel)
            }
        }
        .padding(.horizontal, 13)
        .frame(minHeight: 40)
        .background(
            AppTheme.cardElevated,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(AppTheme.cardBorder, lineWidth: 1.0)
        )
        .padding(.horizontal, AppTheme.pageInset)
        .padding(.vertical, 10)
        .background(AppTheme.pageBackground.opacity(0.95))
    }
}

struct AppLogo: View {
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let icon = UIImage(named: "AppIcon60x60")
                ?? Bundle.main.path(forResource: "AppIcon60x60@2x", ofType: "png").flatMap(UIImage.init(contentsOfFile:))
                ?? UIImage(named: "AppIcon") {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "slider.horizontal.3")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AppTheme.accentGradient)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .strokeBorder(AppTheme.accent.opacity(0.42), lineWidth: 1.0)
        )
        .shadow(color: AppTheme.accent.opacity(0.24), radius: 8, y: 3)
        .accessibilityHidden(true)
    }
}
