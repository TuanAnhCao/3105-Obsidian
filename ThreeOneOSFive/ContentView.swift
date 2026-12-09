import SwiftUI
import UIKit

private enum PatchHackUtilitySheet: String, Identifiable {
    case files
    case fullHub
    case settings
    case logs

    var id: String { rawValue }
}

struct ContentView: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var patchDraftCoordinator: PatchDraftCoordinator
    @EnvironmentObject private var patchStore: PatchProjectStore
    @EnvironmentObject private var repositoryStore: PackageRepositoryStore
    @State private var activeUtility: PatchHackUtilitySheet?
    @State private var filesTabSession = FilesTabSession()

    var body: some View {
        PatchHackView(
            onOpenFiles: { activeUtility = .files },
            onOpenFullHub: { activeUtility = .fullHub },
            onOpenSettings: { activeUtility = .settings },
            onOpenLogs: { activeUtility = .logs }
        )
        .preferredColorScheme(.dark)
        .onChange(of: patchDraftCoordinator.request?.id) { requestID in
            if requestID != nil { activeUtility = .fullHub }
        }
        .onChange(of: patchDraftCoordinator.importRequest?.id) { requestID in
            if requestID != nil { activeUtility = .fullHub }
        }
        .sheet(item: $activeUtility) { sheet in
            switch sheet {
            case .files:
                AppDataBrowserView(
                    tabSession: $filesTabSession,
                    onOpenSettings: { activeUtility = .settings },
                    onOpenLogs: { activeUtility = .logs }
                )
            case .fullHub:
                ThreeOneOSFiveHubView()
            case .settings:
                SettingsView()
            case .logs:
                LogView()
            }
        }
        .patchStorePresentation(patchStore)
        .repositoryStorePresentation(repositoryStore, patchStore: patchStore)
    }
}

struct ThreeOneOSFiveHubView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var patchDraftCoordinator: PatchDraftCoordinator
    @EnvironmentObject private var patchStore: PatchProjectStore
    @EnvironmentObject private var repositoryStore: PackageRepositoryStore
    @AppStorage(FeatureVisibility.developerModeStorageKey)
    private var developerModeEnabled = false
    @State private var tabNavigation: AppTabNavigationState
    @State private var showSettings = false
    @State private var showLogs = false
    @State private var updateOffer: AppUpdateChecker.Offer?
    @State private var didCheckUpdate = false
    @Namespace private var tabHighlightNamespace

    init() {
#if targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        let initialTab: Int
        if arguments.contains("--simulate-new-tab") {
            initialTab = 1
        } else if arguments.contains("--simulate-sources-tab") {
            initialTab = 2
        } else if arguments.contains("--simulate-installed-tab")
                    || arguments.contains("--simulate-patch-tab")
                    || arguments.contains("--simulate-wallpaper-tab") {
            initialTab = 3
        } else if arguments.contains("--simulate-files-tab") {
            initialTab = 4
        } else if arguments.contains("--simulate-search-tab") {
            initialTab = 5
        } else {
            initialTab = 0
        }
        _tabNavigation = State(initialValue: AppTabNavigationState(selectedTab: initialTab))
        _showSettings = State(
            initialValue: arguments.contains("--simulate-settings")
        )
#else
        _tabNavigation = State(initialValue: AppTabNavigationState())
#endif
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularLayout
            } else {
                compactLayout
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
        .imageScale(.small)
        .onChange(of: patchDraftCoordinator.request?.id) { requestID in
            if requestID != nil { tabNavigation.select(AppSection.installed.rawValue) }
        }
        .onChange(of: patchDraftCoordinator.importRequest?.id) { requestID in
            if requestID != nil { tabNavigation.select(AppSection.installed.rawValue) }
        }
        .onChange(of: developerModeEnabled) { _ in
            tabNavigation.reconcileSelection(with: featureVisibility)
        }
        .onAppear {
            tabNavigation.reconcileSelection(with: featureVisibility)
            if !didCheckUpdate {
                didCheckUpdate = true
                checkForUpdate()
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showLogs) { LogView() }
        .alert(item: $updateOffer) { offer in
            Alert(
                title: Text(language.text("update.title")),
                message: Text(language.text("update.message", offer.version)),
                primaryButton: .default(Text(language.text("update.agree"))) {
                    UIApplication.shared.open(offer.url)
                },
                secondaryButton: .cancel(Text(language.text("update.dismiss"))) {
                    AppUpdateChecker.dismiss(version: offer.version)
                }
            )
        }
        .patchStorePresentation(patchStore)
        .repositoryStorePresentation(repositoryStore, patchStore: patchStore)
    }

    private func checkForUpdate() {
        Task {
            guard let offer = await AppUpdateChecker.check() else { return }
            await MainActor.run { updateOffer = offer }
        }
    }

    private var compactLayout: some View {
        TabView(selection: tabSelection) {
            ForEach(featureVisibility.visibleSections) { section in
                sectionContent(section)
                    .toolbar(.hidden, for: .tabBar)
                    .tag(section.rawValue)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ObsidianFloatingTabBar(
                sections: featureVisibility.visibleSections,
                selectedTab: tabNavigation.selectedTab,
                namespace: tabHighlightNamespace,
                language: language,
                reduceMotion: reduceMotion
            ) { section in
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.82)) {
                    tabNavigation.select(section.rawValue)
                }
            }
        }
    }

    private var regularLayout: some View {
        NavigationSplitView {
            List {
                Section {
                    HStack(spacing: 12) {
                        AppLogo(size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("3105")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("Obsidian Workspace")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(AppTheme.cardBackground)
                }

                Section {
                    ForEach(featureVisibility.visibleSections) { section in
                        let isSelected = section.rawValue == tabNavigation.selectedTab
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                                tabNavigation.select(section.rawValue)
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: section.systemImage)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textMuted)
                                    .frame(width: 24)
                                Text(language.text(section.titleKey))
                                    .font(.subheadline.weight(isSelected ? .bold : .medium))
                                    .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textMuted)
                                Spacer()
                                if isSelected {
                                    Circle()
                                        .fill(AppTheme.accent)
                                        .frame(width: 6, height: 6)
                                }
                            }
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? AppTheme.accentDim.opacity(0.65) : AppTheme.cardBackground.opacity(0.6))
                        )
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .obsidianGroupedList()
            .navigationTitle("3105")
            .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 300)
        } detail: {
            sectionContent(selectedVisibleSection)
                .id(selectedVisibleSection.rawValue)
        }
        .navigationSplitViewStyle(.balanced)
    }

    @ViewBuilder
    private func sectionContent(_ section: AppSection) -> some View {
        switch section {
        case .home:
            RepositoryHomeView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .new:
            RepositoryNewView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .sources:
            RepositorySourcesView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .installed:
            PatchProjectsView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .files:
            AppDataBrowserView(
                tabSession: filesTabSession,
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        case .search:
            RepositorySearchView(
                onOpenSettings: openSettings,
                onOpenLogs: openLogs
            )
        }
    }

    private var tabSelection: Binding<Int> {
        Binding(
            get: { tabNavigation.selectedTab },
            set: { tabNavigation.select($0) }
        )
    }

    private var filesTabSession: Binding<FilesTabSession> {
        Binding(
            get: { tabNavigation.filesTabs },
            set: { tabNavigation.setFilesTabs($0) }
        )
    }

    private var featureVisibility: FeatureVisibility {
        FeatureVisibility(developerModeEnabled: developerModeActive)
    }

    private var developerModeActive: Bool {
#if targetEnvironment(simulator)
        developerModeEnabled
            || ProcessInfo.processInfo.arguments.contains("--simulate-developer-mode")
            || ProcessInfo.processInfo.arguments.contains("--simulate-files-tab")
#else
        developerModeEnabled
#endif
    }

    private var selectedVisibleSection: AppSection {
        let selected = AppSection(rawValue: tabNavigation.selectedTab)
        return selected.flatMap {
            featureVisibility.isVisible($0) ? $0 : nil
        } ?? .home
    }

    private func openSettings() {
        showSettings = true
    }

    private func openLogs() {
        showLogs = true
    }
}

private struct ObsidianFloatingTabBar: View {
    let sections: [AppSection]
    let selectedTab: Int
    let namespace: Namespace.ID
    let language: AppLanguage
    let reduceMotion: Bool
    let onSelect: (AppSection) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(sections) { section in
                let isSelected = section.rawValue == selectedTab
                Button {
                    onSelect(section)
                } label: {
                    VStack(spacing: 4) {
                        ZStack {
                            if isSelected {
                                Capsule()
                                    .fill(AppTheme.accentDim)
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(AppTheme.accent.opacity(0.55), lineWidth: 1)
                                    )
                                    .matchedGeometryEffect(id: "obsidian_tab_pill", in: namespace)
                            }
                            Image(systemName: section.systemImage)
                                .font(.system(size: 16, weight: isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? AppTheme.accentBright : AppTheme.textMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)

                        Text(language.text(section.titleKey))
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? AppTheme.textPrimary : AppTheme.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(language.text(section.titleKey))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(AppTheme.cardBackground.opacity(0.86))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.14), AppTheme.cardBorder, AppTheme.accent.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.52), radius: 16, y: 6)
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }
}

private extension AppSection {
    var titleKey: String {
        switch self {
        case .home: return "tab.home"
        case .new: return "tab.new"
        case .sources: return "tab.sources"
        case .installed: return "tab.installed"
        case .files: return "tab.files"
        case .search: return "tab.search"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .new: return "clock.fill"
        case .sources: return "shippingbox.fill"
        case .installed: return "tray.full.fill"
        case .files: return "folder.fill"
        case .search: return "magnifyingglass"
        }
    }
}
