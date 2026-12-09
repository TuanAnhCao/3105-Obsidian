import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.english.rawValue
    @AppStorage(FeatureVisibility.cleanerStorageKey) private var cleanerEnabled = true
    @AppStorage(FeatureVisibility.developerModeStorageKey)
    private var developerModeEnabled = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        AppLogo(size: 54)

                        VStack(alignment: .leading, spacing: 5) {
                            Text("3105")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            ObsidianBadge(
                                text: language.text("common.version", appVersion),
                                foreground: AppTheme.accent,
                                background: AppTheme.accentDim
                            )
                        }
                        Spacer()
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                Section {
                    Picker(language.text("settings.language"), selection: $languageCode) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(option.displayName).tag(option.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(.vertical, 2)
                } header: {
                    Text(language.text("settings.language"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                Section {
                    Toggle(isOn: $cleanerEnabled) {
                        Label {
                            Text(language.text("tab.cleaner"))
                                .foregroundStyle(AppTheme.textPrimary)
                        } icon: {
                            Image(systemName: "sparkles")
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    Toggle(isOn: $developerModeEnabled) {
                        Label {
                            Text(language.text("settings.developer_mode"))
                                .foregroundStyle(AppTheme.textPrimary)
                        } icon: {
                            Image(systemName: "hammer.fill")
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                } header: {
                    Text(language.text("dashboard.features"))
                        .foregroundStyle(AppTheme.textMuted)
                } footer: {
                    Text(language.text("settings.developer_mode_footer"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                if WallpaperFeatureSupportPolicy.isSupported(
                    major: AppInfo.versionTuple.major
                ) {
                    Section {
                        NavigationLink {
                            WallpaperResetSettingsView()
                        } label: {
                            Label {
                                Text(language.text("wallpaper.reset"))
                                    .foregroundStyle(AppTheme.textPrimary)
                            } icon: {
                                Image(systemName: "arrow.counterclockwise")
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                    } header: {
                        Text(language.text("tab.wallpapers"))
                            .foregroundStyle(AppTheme.textMuted)
                    } footer: {
                        Text(language.text("wallpaper.reset_settings_footer"))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    .listRowBackground(AppTheme.cardBackground)
                    .listRowSeparatorTint(AppTheme.cardBorder)
                }

                Section {
                    LabeledContent {
                        Text(AppInfo.displayMachineName)
                            .foregroundStyle(AppTheme.textMuted)
                    } label: {
                        Text(language.text("dashboard.hardware_model"))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                    LabeledContent {
                        Text("\(AppInfo.osVersion) (\(AppInfo.osBuild))")
                            .font(.subheadline.monospaced())
                            .foregroundStyle(AppTheme.textMuted)
                    } label: {
                        Text(language.text("settings.ios_version"))
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                } header: {
                    Text(language.text("common.device"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                Section {
                    HStack {
                        Text(language.text("settings.current_version"))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        ObsidianBadge(
                            text: language.text(appState.isSupported ? "settings.supported" : "settings.unsupported"),
                            systemImage: appState.isSupported ? "checkmark.seal.fill" : "exclamationmark.triangle.fill",
                            foreground: appState.isSupported ? AppTheme.okGreen : AppTheme.errRed,
                            background: appState.isSupported ? AppTheme.okBackground : AppTheme.errBackground
                        )
                    }
                    LabeledContent {
                        Text(ExploitSupportPolicy.verifiedIOS17Range)
                            .font(.subheadline.monospaced())
                            .foregroundStyle(AppTheme.textMuted)
                    } label: {
                        Text("iOS 17").foregroundStyle(AppTheme.textPrimary)
                    }
                    LabeledContent {
                        Text(ExploitSupportPolicy.verifiedIOS18Range)
                            .font(.subheadline.monospaced())
                            .foregroundStyle(AppTheme.textMuted)
                    } label: {
                        Text("iOS 18").foregroundStyle(AppTheme.textPrimary)
                    }
                    LabeledContent {
                        Text(ExploitSupportPolicy.verifiedIOS26Range)
                            .font(.subheadline.monospaced())
                            .foregroundStyle(AppTheme.textMuted)
                    } label: {
                        Text("iOS 26").foregroundStyle(AppTheme.textPrimary)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("iOS 27.0")
                            .font(.body.weight(.medium))
                            .foregroundStyle(AppTheme.textPrimary)
                        ForEach(ExploitSupportPolicy.verifiedIOS27Builds, id: \.build) { version in
                            Text(versionLabel(version))
                                .font(.caption.monospaced())
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }
                    .padding(.vertical, 2)
                } header: {
                    Text(language.text("settings.verified_versions"))
                        .foregroundStyle(AppTheme.textMuted)
                } footer: {
                    Text(language.text("settings.supported_versions_footer"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                Section {
                    creditsRow(
                        name: "GitHub",
                        role: language.text("social.github_role"),
                        url: "https://github.com/YangJiiii/3105"
                    )
                    creditsRow(
                        name: "Cộng Đồng IOSVN",
                        role: language.text("social.iosvn_role"),
                        url: "https://t.me/ioscrackvn"
                    )
                } header: {
                    Text(language.text("settings.social_media"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                Section {
                    creditsRow(
                        name: "YangJiii",
                        role: language.text("credit.yangjiii"),
                        url: "https://x.com/duongduong0908"
                    )
                    creditsRow(
                        name: "0xjohnnydev",
                        role: language.text("credit.filzaslop"),
                        url: "https://github.com/0xjohnnydev/FilzaSlop"
                    )
                    creditsRow(
                        name: "LeminLimez",
                        role: language.text("credit.pocket_poster"),
                        url: "https://github.com/leminlimez/Pocket-Poster"
                    )
                    creditsRow(
                        name: "CrazyMind90",
                        role: language.text("credit.sandbox_escape"),
                        url: "https://github.com/CrazyMind90"
                    )
                    creditsRow(
                        name: "forcequitOS",
                        role: language.text("credit.forcequit"),
                        url: "https://github.com/forcequitOS"
                    )
                } header: {
                    Text(language.text("settings.credits"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)
            }
            .obsidianGroupedList()
            .tint(AppTheme.accent)
            .navigationTitle(language.text("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(language.text("common.done")) { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.accent)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "AppReleaseDisplayVersion") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "1.0"
    }

    private func versionLabel(
        _ version: (beta: Int, publicBeta: Int?, build: String)
    ) -> String {
        if let publicBeta = version.publicBeta {
            return language.text(
                "settings.developer_public_beta_build",
                Int64(version.beta),
                Int64(publicBeta),
                version.build
            )
        }
        return language.text(
            "settings.developer_beta_build",
            Int64(version.beta),
            version.build
        )
    }

    @ViewBuilder
    private func creditsRow(name: String, role: String, url: String) -> some View {
        if let destination = URL(string: url) {
            Link(destination: destination) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(name)
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(role)
                            .font(.caption)
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppTheme.accentDim.opacity(0.65))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(AppTheme.accent.opacity(0.32), lineWidth: 1)
                                )
                        )
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel(language.text("accessibility.open_profile", name))
        }
    }
}
