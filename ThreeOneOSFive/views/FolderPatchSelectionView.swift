import SwiftUI

struct FolderPatchSelectionView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    let containerRoot: URL
    let folder: URL
    let onCreate: ([PatchDraftCandidate]) -> Void

    @State private var candidates: [PatchDraftCandidate] = []
    @State private var selectedIDs = Set<String>()
    @State private var isLoading = true
    @State private var validationMessageKey: String?

    private var selectedCandidates: [PatchDraftCandidate] {
        candidates.filter { selectedIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ObsidianBackdrop()
                if isLoading {
                    ProgressView(language.text("patch.folder_scanning"))
                        .tint(AppTheme.accent)
                        .foregroundStyle(AppTheme.textMuted)
                } else if candidates.isEmpty {
                    VStack(spacing: 12) {
                        AppRowIcon(
                            systemName: "folder",
                            tint: AppTheme.textMuted,
                            symbolSize: 24,
                            frameSize: 56
                        )
                        Text(language.text("patch.folder_empty"))
                            .font(.headline)
                            .foregroundStyle(AppTheme.textPrimary)
                        Text(language.text("patch.folder_empty_message"))
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.textMuted)
                            .multilineTextAlignment(.center)
                    }
                    .padding(24)
                    .frame(maxWidth: 340)
                    .obsidianCard(cornerRadius: 18, elevated: false)
                    .padding()
                } else {
                    fileList
                }
            }
            .navigationTitle(language.text("patch.select_files"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("common.cancel")) { dismiss() }
                        .foregroundStyle(AppTheme.textMuted)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text("patch.add_selected")) {
                        let selection = selectedCandidates
                        dismiss()
                        onCreate(selection)
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(AppTheme.accent)
                    .disabled(selectedIDs.isEmpty)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(selectionActionTitle, action: toggleAll)
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .task { loadCandidates() }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
    }

    private var fileList: some View {
        List {
            if let validationMessageKey {
                Section {
                    Label(
                        language.text(validationMessageKey),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.errRed)
                }
                .listRowBackground(AppTheme.errBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)
            }

            Section {
                ForEach(candidates) { candidate in
                    let isSelected = selectedIDs.contains(candidate.id)
                    Button {
                        toggle(candidate)
                    } label: {
                        HStack(spacing: 12) {
                            AppRowIcon(
                                systemName: "doc.fill",
                                tint: AppTheme.accent,
                                symbolSize: 15,
                                frameSize: 34
                            )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(candidate.url.lastPathComponent)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .lineLimit(1)
                                Text(candidate.relativePath)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(AppTheme.textMuted)
                                    .lineLimit(2)
                            }
                            Spacer(minLength: 8)
                            VStack(alignment: .trailing, spacing: 5) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isSelected ? AppTheme.accent : AppTheme.textMuted.opacity(0.6))
                                Text(ByteCountFormatter.string(
                                    fromByteCount: candidate.byteCount,
                                    countStyle: .file
                                ))
                                .font(.caption2)
                                .foregroundStyle(AppTheme.textMuted)
                            }
                        }
                        .contentShape(Rectangle())
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text(language.text("patch.selected_count", Int64(selectedIDs.count)))
                    .foregroundStyle(AppTheme.textMuted)
                    .textCase(nil)
            } footer: {
                Text(language.text("patch.folder_selection_footer"))
                    .foregroundStyle(AppTheme.textMuted)
            }
            .listRowBackground(AppTheme.cardBackground)
            .listRowSeparatorTint(AppTheme.cardBorder)
        }
        .obsidianGroupedList()
    }

    private var selectionActionTitle: String {
        selectedIDs.count == candidates.count
            ? language.text("patch.deselect_all")
            : language.text("patch.select_all")
    }

    private func loadCandidates() {
        guard isLoading else { return }
        let root = containerRoot
        let selectedFolder = folder
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result {
                try PatchDraftService.candidates(
                    in: selectedFolder,
                    containerRoot: root
                )
            }
            DispatchQueue.main.async {
                isLoading = false
                switch result {
                case .success(let loaded):
                    candidates = loaded
                    selectedIDs = Set(loaded.map(\.id))
                case .failure(let error as PatchPackageError):
                    validationMessageKey = error.localizationKey
                case .failure:
                    validationMessageKey = "patch.error.invalid_project"
                }
            }
        }
    }

    private func toggle(_ candidate: PatchDraftCandidate) {
        validationMessageKey = nil
        if selectedIDs.remove(candidate.id) != nil { return }
        selectedIDs.insert(candidate.id)
    }

    private func toggleAll() {
        validationMessageKey = nil
        if selectedIDs.count == candidates.count {
            selectedIDs.removeAll()
            return
        }
        selectedIDs = Set(candidates.map(\.id))
    }
}
