import SwiftUI
import UIKit

private enum PatchHackPalette {
    static let background = Color(red: 0.027, green: 0.043, blue: 0.035)          // #070B09
    static let card = Color(red: 0.055, green: 0.086, blue: 0.071)                // #0E1612
    static let cardInner = Color(red: 0.043, green: 0.071, blue: 0.059)           // #0B120F
    static let cardBorder = Color(red: 0.114, green: 0.176, blue: 0.145)          // #1D2D25
    static let chipBg = Color(red: 0.075, green: 0.114, blue: 0.094)              // #131D18
    static let chipBorder = Color(red: 0.145, green: 0.235, blue: 0.192)          // #253C31
    static let neon = Color(red: 0.067, green: 0.910, blue: 0.486)                // #11E87C
    static let neonBright = Color(red: 0.118, green: 0.949, blue: 0.514)          // #1EF283
    static let neonDim = Color(red: 0.063, green: 0.165, blue: 0.114)             // #102A1D
    static let neonBorder = Color(red: 0.110, green: 0.341, blue: 0.227)          // #1C573A
    static let restoreBg = Color(red: 0.149, green: 0.071, blue: 0.078)           // #261214
    static let restoreText = Color(red: 0.973, green: 0.388, blue: 0.400)         // #F86366
    static let restoreBorder = Color(red: 0.451, green: 0.161, blue: 0.176)       // #73292D
    static let textPrimary = Color(red: 0.949, green: 0.969, blue: 0.957)         // #F2F7F4
    static let textMuted = Color(red: 0.545, green: 0.635, blue: 0.588)           // #8BA296
    static let warnAmber = Color(red: 0.984, green: 0.749, blue: 0.141)           // #FBBF24
}

struct PatchHackView: View {
    @Environment(\.appLanguage) private var language
    @EnvironmentObject private var appState: AppState
    @AppStorage(AppLanguage.storageKey) private var languageCode = AppLanguage.english.rawValue
    @AppStorage(AOVPatchService.onlineUpdateEnabledKey) private var onlineUpdateEnabled = true

    @State private var selectedTargetIDs: Set<String> = [AOVPatchTarget.aovVN.id]
    @State private var inspection = AOVTargetInspection(
        isInstalled: false,
        isApplied: false,
        matchedPaths: []
    )
    @State private var isScanning = false
    @State private var isWorking = false
    @State private var isCheckingOnline = false
    @State private var onlineStatus = AOVPatchService.currentPayloadStatus()
    @State private var onlineNote: String?
    @State private var didInitialOnlineCheck = false
    @State private var overlay: PatchHackOverlay?
    @State private var notice: PatchHackNotice?

    let onOpenFiles: () -> Void
    let onOpenFullHub: () -> Void
    let onOpenSettings: () -> Void
    let onOpenLogs: () -> Void

    private let targets = AOVPatchTarget.allTargets

    private var selectedCount: Int {
        selectedTargetIDs.count
    }

    private var areAllSelected: Bool {
        selectedCount == targets.count && !targets.isEmpty
    }

    private var deviceIdentifierLabel: String {
        UIDevice.current.identifierForVendor?.uuidString.lowercased()
            ?? AOVPatchTarget.aovVN.bundleID
    }

    private var heroBrandImage: UIImage? {
        if let path = Bundle.main.path(forResource: "menu_icon", ofType: "jpg"),
           let image = UIImage(contentsOfFile: path) {
            return image
        }
        return UIImage(named: "menu_icon")
    }

    private var statusBadgeText: String {
        if isWorking {
            return language.text("patch_hack.status_working")
        }
        if isScanning {
            return language.text("patch_hack.status_scanning")
        }
        if inspection.isApplied {
            return language.text("patch_hack.status_patched")
        }
        if !appState.isSupported {
            return language.text("settings.unsupported")
        }
        return language.text("patch_hack.status_ready")
    }

    private var statusBadgeColor: Color {
        if !appState.isSupported {
            return PatchHackPalette.restoreText
        }
        if isWorking || isScanning {
            return PatchHackPalette.warnAmber
        }
        return PatchHackPalette.neon
    }

    var body: some View {
        ZStack {
            emeraldBackdrop

            VStack(spacing: 0) {
                topBar

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        heroCard
                        targetsCard
                        actionButtons
                        onlineUpdateCard
                        infoCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .refreshable {
                    await refreshInspectionAsync()
                    if onlineUpdateEnabled {
                        await checkOnlineUpdate(force: true, silent: true)
                    }
                }
            }
        }
        .overlay {
            if let overlay {
                overlayModal(overlay)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: overlay)
        .preferredColorScheme(.dark)
        .tint(PatchHackPalette.neon)
        .onAppear {
            refreshInspection()
            onlineStatus = AOVPatchService.currentPayloadStatus()
            if onlineUpdateEnabled && !didInitialOnlineCheck {
                didInitialOnlineCheck = true
                Task {
                    await checkOnlineUpdate(force: false, silent: true)
                }
            }
        }
        .onChange(of: onlineUpdateEnabled) { _ in
            onlineStatus = AOVPatchService.currentPayloadStatus()
            onlineNote = nil
        }
        .alert(item: $notice) { item in
            Alert(
                title: Text(item.title),
                message: Text(item.message),
                dismissButton: .default(Text(language.text("common.ok")))
            )
        }
    }

    private var emeraldBackdrop: some View {
        ZStack {
            PatchHackPalette.background
                .ignoresSafeArea()

            RadialGradient(
                colors: [
                    PatchHackPalette.neon.opacity(0.16),
                    PatchHackPalette.neon.opacity(0.04),
                    Color.clear
                ],
                center: UnitPoint(x: 0.25, y: 0.14),
                startRadius: 10,
                endRadius: 340
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    PatchHackPalette.neon.opacity(0.11),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.56),
                startRadius: 10,
                endRadius: 280
            )
            .ignoresSafeArea()
        }
    }

    private var topBar: some View {
        HStack {
            Menu {
                Button {
                    refreshInspection()
                } label: {
                    Label(language.text("patch_hack.rescan"), systemImage: "arrow.clockwise")
                }

                Divider()

                Button(action: onOpenFiles) {
                    Label(language.text("tab.files"), systemImage: "folder.fill")
                }

                Button(action: onOpenFullHub) {
                    Label(language.text("patch_hack.open_3105_hub"), systemImage: "square.grid.2x2.fill")
                }

                Divider()

                Button(action: onOpenLogs) {
                    Label(language.text("logs.title"), systemImage: "apple.terminal")
                }

                Button(action: onOpenSettings) {
                    Label(language.text("settings.title"), systemImage: "gearshape.fill")
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(PatchHackPalette.neonDim)
                        .overlay(
                            Circle()
                                .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1)
                        )
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(PatchHackPalette.neon)
                }
                .frame(width: 40, height: 40)
            }
            .accessibilityLabel(language.text("settings.title"))

            Spacer()

            Text(language.text("patch_hack.title"))
                .font(.headline.weight(.bold))
                .foregroundStyle(PatchHackPalette.textPrimary)

            Spacer()

            Menu {
                ForEach(AppLanguage.allCases) { option in
                    Button {
                        languageCode = option.rawValue
                    } label: {
                        HStack {
                            Text(option.displayName)
                            if languageCode == option.rawValue {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "globe")
                        .font(.system(size: 13, weight: .semibold))
                    Text(language.displayName)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(PatchHackPalette.neon)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(
                    Capsule(style: .continuous)
                        .fill(PatchHackPalette.neonDim.opacity(0.85))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1)
                        )
                )
            }
            .accessibilityLabel(language.text("settings.language"))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    private var heroCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(PatchHackPalette.neonDim)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1.2)
                        )
                    if let customIcon = heroBrandImage {
                        Image(uiImage: customIcon)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    } else {
                        AppLogo(size: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                }
                .frame(width: 60, height: 60)
                .shadow(color: PatchHackPalette.neon.opacity(0.28), radius: 14, y: 4)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(language.text("patch_hack.title"))
                            .font(.title3.weight(.bold))
                            .foregroundStyle(PatchHackPalette.textPrimary)

                        Spacer(minLength: 4)

                        HStack(spacing: 6) {
                            Circle()
                                .fill(statusBadgeColor)
                                .frame(width: 7, height: 7)
                            Text(statusBadgeText)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(statusBadgeColor)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(statusBadgeColor.opacity(0.14))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(statusBadgeColor.opacity(0.38), lineWidth: 1)
                                )
                        )
                    }

                    Text(language.text("patch_hack.subtitle"))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(PatchHackPalette.neon)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(deviceIdentifierLabel)
                        .font(.caption2.monospaced())
                        .foregroundStyle(PatchHackPalette.textMuted)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Rectangle()
                .fill(PatchHackPalette.cardBorder)
                .frame(height: 1)

            HStack(spacing: 10) {
                hardwareChip(icon: "iphone", text: "iOS \(AppInfo.osVersion)")
                hardwareChip(icon: "cpu", text: AppInfo.machineName)
                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(PatchHackPalette.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(PatchHackPalette.cardBorder, lineWidth: 1)
                )
        )
    }

    private func hardwareChip(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(PatchHackPalette.neon)
            Text(text)
                .font(.caption.monospaced().weight(.medium))
                .foregroundStyle(PatchHackPalette.textMuted)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(PatchHackPalette.chipBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(PatchHackPalette.chipBorder, lineWidth: 1)
                )
        )
    }

    private var targetsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language.text("patch_hack.targets"))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(PatchHackPalette.textPrimary)
                    Text(language.text("patch_hack.selected_summary", Int64(selectedCount), Int64(targets.count)))
                        .font(.caption)
                        .foregroundStyle(PatchHackPalette.textMuted)
                }

                Spacer()

                Button {
                    if areAllSelected {
                        selectedTargetIDs.removeAll()
                    } else {
                        selectedTargetIDs = Set(targets.map(\.id))
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: areAllSelected ? "xmark.circle" : "checkmark.circle")
                            .font(.caption.weight(.semibold))
                        Text(language.text(areAllSelected ? "patch.deselect_all" : "patch.select_all"))
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(PatchHackPalette.neon)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(PatchHackPalette.neonDim)
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            ForEach(targets) { target in
                targetRow(target)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(PatchHackPalette.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(PatchHackPalette.cardBorder, lineWidth: 1)
                )
        )
    }

    private func targetRow(_ target: AOVPatchTarget) -> some View {
        let isSelected = selectedTargetIDs.contains(target.id)
        return Button {
            if isSelected {
                selectedTargetIDs.remove(target.id)
            } else {
                selectedTargetIDs.insert(target.id)
            }
        } label: {
            HStack(spacing: 12) {
                Text(target.badge)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(PatchHackPalette.neon)
                    .frame(width: 40, height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(PatchHackPalette.neonDim)
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1)
                            )
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(language.text(target.nameKey))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(PatchHackPalette.textPrimary)
                        .lineLimit(1)

                    Text(target.bundleID)
                        .font(.caption2.monospaced())
                        .foregroundStyle(PatchHackPalette.textMuted)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    if inspection.isApplied {
                        Text(language.text("patch_hack.target_applied"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(PatchHackPalette.neon)
                    } else if !inspection.isInstalled && !isScanning {
                        Text(language.text("patch_hack.target_not_detected"))
                            .font(.caption2)
                            .foregroundStyle(PatchHackPalette.warnAmber)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isSelected ? PatchHackPalette.neon : PatchHackPalette.textMuted.opacity(0.6))
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(PatchHackPalette.cardInner)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                isSelected ? PatchHackPalette.neon.opacity(0.72) : PatchHackPalette.cardBorder,
                                lineWidth: isSelected ? 1.4 : 1
                            )
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button(action: applySelectedPatch) {
                HStack(spacing: 8) {
                    if isWorking {
                        ProgressView()
                            .tint(Color.black)
                    } else {
                        Image(systemName: "bolt.shield.fill")
                            .font(.body.weight(.bold))
                    }
                    Text(language.text("patch_hack.apply_button", Int64(selectedCount)))
                        .font(.headline.weight(.bold))
                }
                .foregroundStyle(Color(red: 0.015, green: 0.08, blue: 0.04))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    LinearGradient(
                        colors: selectedCount > 0
                            ? [PatchHackPalette.neonBright, PatchHackPalette.neon]
                            : [PatchHackPalette.chipBg, PatchHackPalette.chipBg],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .shadow(
                    color: selectedCount > 0 ? PatchHackPalette.neon.opacity(0.32) : .clear,
                    radius: 16,
                    y: 6
                )
                .opacity(selectedCount > 0 && !isWorking ? 1.0 : 0.55)
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0 || isWorking)

            Button(action: restoreOriginalFiles) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.body.weight(.bold))
                    Text(language.text("patch_hack.restore_button", Int64(max(selectedCount, 1))))
                        .font(.headline.weight(.bold))
                }
                .foregroundStyle(PatchHackPalette.restoreText)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(PatchHackPalette.restoreBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(PatchHackPalette.restoreBorder, lineWidth: 1.1)
                        )
                )
                .opacity(isWorking ? 0.55 : 1.0)
            }
            .buttonStyle(.plain)
            .disabled(isWorking)
        }
    }

    private var onlineSourceLabel: String {
        if !onlineUpdateEnabled {
            return language.text("patch_hack.online_source_bundled", onlineStatus.versionLabel)
        }
        switch onlineStatus.source {
        case .cachedOnline:
            return language.text("patch_hack.online_source_remote", onlineStatus.versionLabel)
        case .bundled:
            return language.text("patch_hack.online_source_bundled", onlineStatus.versionLabel)
        }
    }

    private var onlineUpdateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(PatchHackPalette.neonDim)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1)
                        )
                    Image(systemName: "icloud.and.arrow.down.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PatchHackPalette.neon)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(language.text("patch_hack.online_title"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(PatchHackPalette.textPrimary)
                    Text(onlineSourceLabel)
                        .font(.caption2.monospaced())
                        .foregroundStyle(PatchHackPalette.neon)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                Toggle("", isOn: $onlineUpdateEnabled)
                    .labelsHidden()
                    .tint(PatchHackPalette.neon)
            }

            HStack(spacing: 10) {
                Text(onlineNote ?? language.text(onlineUpdateEnabled ? "patch_hack.online_auto_desc" : "patch_hack.online_off_desc"))
                    .font(.caption)
                    .foregroundStyle(PatchHackPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 6)

                Button {
                    Task {
                        await checkOnlineUpdate(force: true, silent: false)
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isCheckingOnline {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(PatchHackPalette.neon)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.caption.weight(.bold))
                        }
                        Text(language.text(isCheckingOnline ? "patch_hack.online_checking" : "patch_hack.online_check_btn"))
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(PatchHackPalette.neon)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(PatchHackPalette.neonDim)
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(isCheckingOnline || isWorking)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(PatchHackPalette.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(PatchHackPalette.cardBorder, lineWidth: 1)
                )
        )
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(language.text("patch_hack.info_title"))
                .font(.headline.weight(.bold))
                .foregroundStyle(PatchHackPalette.textPrimary)

            infoStep(number: "01", text: language.text("patch_hack.info_step_1"))
            infoStep(number: "02", text: language.text("patch_hack.info_step_2"))
            infoStep(number: "03", text: language.text("patch_hack.info_step_3"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(PatchHackPalette.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(PatchHackPalette.cardBorder, lineWidth: 1)
                )
        )
    }

    private func infoStep(number: String, text: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(number)
                .font(.caption2.monospaced().weight(.bold))
                .foregroundStyle(PatchHackPalette.neon)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(PatchHackPalette.neonDim)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1)
                        )
                )

            Text(text)
                .font(.subheadline)
                .foregroundStyle(PatchHackPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func refreshInspection() {
        guard !isScanning else { return }
        isScanning = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = AOVPatchService.inspect()
            DispatchQueue.main.async {
                inspection = result
                isScanning = false
            }
        }
    }

    private func refreshInspectionAsync() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = AOVPatchService.inspect()
                DispatchQueue.main.async {
                    inspection = result
                    continuation.resume()
                }
            }
        }
    }

    @ViewBuilder
    private func overlayModal(_ state: PatchHackOverlay) -> some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                switch state {
                case .loading(let message):
                    ZStack {
                        Circle()
                            .fill(PatchHackPalette.neonDim)
                            .frame(width: 68, height: 68)
                            .overlay(
                                Circle()
                                    .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1.2)
                            )
                        ProgressView()
                            .tint(PatchHackPalette.neonBright)
                            .scaleEffect(1.35)
                    }

                    VStack(spacing: 6) {
                        Text(message)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(PatchHackPalette.textPrimary)
                            .multilineTextAlignment(.center)
                        Text(language.text("patch_hack.loading_hint"))
                            .font(.caption)
                            .foregroundStyle(PatchHackPalette.textMuted)
                            .multilineTextAlignment(.center)
                    }

                case .patchSuccess:
                    ZStack {
                        Circle()
                            .fill(PatchHackPalette.neonDim)
                            .frame(width: 68, height: 68)
                            .overlay(
                                Circle()
                                    .strokeBorder(PatchHackPalette.neon.opacity(0.65), lineWidth: 1.5)
                            )
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(PatchHackPalette.neonBright)
                    }
                    .shadow(color: PatchHackPalette.neon.opacity(0.35), radius: 16, y: 4)

                    VStack(spacing: 6) {
                        Text(language.text("patch_hack.apply_success_title"))
                            .font(.title3.weight(.bold))
                            .foregroundStyle(PatchHackPalette.textPrimary)
                            .multilineTextAlignment(.center)
                        Text(language.text("patch_hack.apply_success_message"))
                            .font(.subheadline)
                            .foregroundStyle(PatchHackPalette.textMuted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(spacing: 10) {
                        Button {
                            overlay = nil
                            _ = openApplicationForBundleID(AOVPatchTarget.aovVN.bundleID)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "gamecontroller.fill")
                                    .font(.body.weight(.bold))
                                Text(language.text("patch_hack.open_game"))
                                    .font(.headline.weight(.bold))
                            }
                            .foregroundStyle(Color(red: 0.015, green: 0.08, blue: 0.04))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                LinearGradient(
                                    colors: [PatchHackPalette.neonBright, PatchHackPalette.neon],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .shadow(color: PatchHackPalette.neon.opacity(0.32), radius: 12, y: 4)
                        }
                        .buttonStyle(.plain)

                        Button {
                            overlay = nil
                        } label: {
                            Text(language.text("common.done"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(PatchHackPalette.textMuted)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(PatchHackPalette.cardInner)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(PatchHackPalette.cardBorder, lineWidth: 1)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }

                case .restoreSuccess:
                    ZStack {
                        Circle()
                            .fill(PatchHackPalette.neonDim)
                            .frame(width: 68, height: 68)
                            .overlay(
                                Circle()
                                    .strokeBorder(PatchHackPalette.neon.opacity(0.65), lineWidth: 1.5)
                            )
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(PatchHackPalette.neonBright)
                    }
                    .shadow(color: PatchHackPalette.neon.opacity(0.28), radius: 14, y: 4)

                    VStack(spacing: 6) {
                        Text(language.text("patch_hack.restore_success_title"))
                            .font(.title3.weight(.bold))
                            .foregroundStyle(PatchHackPalette.textPrimary)
                            .multilineTextAlignment(.center)
                        Text(language.text("patch_hack.restore_success_message"))
                            .font(.subheadline)
                            .foregroundStyle(PatchHackPalette.textMuted)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        overlay = nil
                    } label: {
                        Text(language.text("common.done"))
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Color(red: 0.015, green: 0.08, blue: 0.04))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                LinearGradient(
                                    colors: [PatchHackPalette.neonBright, PatchHackPalette.neon],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(PatchHackPalette.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(PatchHackPalette.neonBorder, lineWidth: 1.2)
                    )
            )
            .shadow(color: Color.black.opacity(0.55), radius: 24, y: 10)
            .padding(.horizontal, 24)
        }
    }

    @MainActor
    private func checkOnlineUpdate(force: Bool, silent: Bool) async {
        guard !isCheckingOnline else { return }
        isCheckingOnline = true
        if !silent {
            onlineNote = language.text("patch_hack.online_checking")
        }
        let result = await AOVPatchService.syncOnlinePayload(force: force, timeout: 6.0)
        isCheckingOnline = false
        switch result {
        case .updated(let status):
            onlineStatus = status
            onlineNote = language.text("patch_hack.online_updated_msg", status.versionLabel)
        case .upToDate(let status):
            onlineStatus = status
            if !silent {
                onlineNote = language.text("patch_hack.online_uptodate_msg")
            }
        case .disabled(let status):
            onlineStatus = status
        case .failed(_, let fallback):
            onlineStatus = fallback
            if !silent {
                onlineNote = language.text("patch_hack.online_failed_msg")
            }
        }
    }

    private func applySelectedPatch() {
        guard !isWorking, selectedTargetIDs.contains(AOVPatchTarget.aovVN.id) else { return }
        isWorking = true
        let useOnline = onlineUpdateEnabled
        overlay = .loading(language.text(useOnline ? "patch_hack.loading_patch_online" : "patch_hack.loading_patch"))
        Task {
            if useOnline {
                let syncResult = await AOVPatchService.syncOnlinePayload(force: false, timeout: 4.5)
                await MainActor.run {
                    switch syncResult {
                    case .updated(let status):
                        onlineStatus = status
                        onlineNote = language.text("patch_hack.online_updated_msg", status.versionLabel)
                    case .upToDate(let status), .disabled(let status):
                        onlineStatus = status
                    case .failed(_, let fallback):
                        onlineStatus = fallback
                    }
                }
            }
            let (outcome, updatedInspection, refreshedStatus) = await Task.detached(priority: .userInitiated) {
                let applyResult: Result<AOVPatchOutcome, Error> = Result {
                    try AOVPatchService.apply()
                }
                let inspected = AOVPatchService.inspect()
                let status = AOVPatchService.currentPayloadStatus()
                return (applyResult, inspected, status)
            }.value
            await MainActor.run {
                isWorking = false
                inspection = updatedInspection
                onlineStatus = refreshedStatus
                switch outcome {
                case .success:
                    overlay = .patchSuccess
                case .failure(let error as AOVPatchError):
                    overlay = nil
                    notice = PatchHackNotice(
                        title: language.text("patch_hack.apply_failed_title"),
                        message: error.localizedDescription(language: language)
                    )
                case .failure(let error):
                    overlay = nil
                    notice = PatchHackNotice(
                        title: language.text("patch_hack.apply_failed_title"),
                        message: error.localizedDescription
                    )
                }
            }
        }
    }

    private func restoreOriginalFiles() {
        guard !isWorking else { return }
        isWorking = true
        overlay = .loading(language.text("patch_hack.loading_restore"))
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome: Result<Void, Error> = Result {
                try AOVPatchService.restore()
            }
            let updatedInspection = AOVPatchService.inspect()
            DispatchQueue.main.async {
                isWorking = false
                inspection = updatedInspection
                switch outcome {
                case .success:
                    overlay = .restoreSuccess
                case .failure(let error as AOVPatchError):
                    overlay = nil
                    notice = PatchHackNotice(
                        title: language.text("patch_hack.restore_failed_title"),
                        message: error.localizedDescription(language: language)
                    )
                case .failure(let error):
                    overlay = nil
                    notice = PatchHackNotice(
                        title: language.text("patch_hack.restore_failed_title"),
                        message: error.localizedDescription
                    )
                }
            }
        }
    }
}

private enum PatchHackOverlay: Equatable {
    case loading(String)
    case patchSuccess
    case restoreSuccess
}

private struct PatchHackNotice: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}
