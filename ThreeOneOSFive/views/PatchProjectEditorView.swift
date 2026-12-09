import SwiftUI

struct PatchProjectEditorView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    let existingProject: PatchProject?
    let passwordIsProtected: Bool
    let initialDraft: PatchProjectDraft?
    let onSave: (PatchProject, String?) -> Void

    @State private var name: String
    @State private var author: String
    @State private var isPrivate: Bool
    @State private var bundleID: String
    @State private var bundleIdentifiers: [String]
    @State private var directories: [PatchDirectory]
    @State private var rules: [PatchRule]
    @State private var password = ""
    @State private var ruleEditor: PatchRuleEditorContext?
    @State private var validationMessageKey: String?

    init(
        existingProject: PatchProject?,
        passwordIsProtected: Bool,
        initialDraft: PatchProjectDraft? = nil,
        onSave: @escaping (PatchProject, String?) -> Void
    ) {
        self.existingProject = existingProject
        self.passwordIsProtected = passwordIsProtected
        self.initialDraft = initialDraft
        self.onSave = onSave
        _name = State(initialValue: existingProject?.name ?? initialDraft?.name ?? "")
        _author = State(initialValue: existingProject?.author ?? "")
        _isPrivate = State(initialValue: existingProject?.isPrivate ?? false)
        _bundleID = State(initialValue: initialDraft?.bundleIdentifiers.first ?? "")
        _bundleIdentifiers = State(
            initialValue: existingProject?.bundleIdentifiers
                ?? initialDraft?.bundleIdentifiers
                ?? []
        )
        _directories = State(
            initialValue: existingProject?.directories ?? initialDraft?.directories ?? []
        )
        _rules = State(initialValue: existingProject?.rules ?? initialDraft?.rules ?? [])
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(language.text("patch.project_name"), text: $name)
                        .textInputAutocapitalization(.words)
                        .foregroundStyle(AppTheme.textPrimary)
                    TextField(language.text("patch.author_optional"), text: $author)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .foregroundStyle(AppTheme.textPrimary)
                } header: {
                    Text(language.text("patch.project"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                if existingProject == nil {
                    Section {
                        if let capturedBundle = initialDraft?.bundleIdentifiers.first {
                            LabeledContent {
                                Text(capturedBundle)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(AppTheme.textMuted)
                            } label: {
                                Text(language.text("patch.target_bundle"))
                                    .foregroundStyle(AppTheme.textPrimary)
                            }
                        } else {
                            TextField("com.example.app", text: $bundleID)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.body.monospaced())
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                    } header: {
                        Text(language.text("patch.target_bundle"))
                            .foregroundStyle(AppTheme.textMuted)
                    } footer: {
                        Text(language.text("patch.workspace_bundle_footer"))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    .listRowBackground(AppTheme.cardBackground)
                    .listRowSeparatorTint(AppTheme.cardBorder)
                }

                if existingProject != nil || !rules.isEmpty || !directories.isEmpty {
                    Section {
                        ForEach(rules) { rule in
                            Button {
                                ruleEditor = PatchRuleEditorContext(rule: rule)
                            } label: {
                                HStack(spacing: 10) {
                                    ruleRow(rule)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(AppTheme.textMuted.opacity(0.7))
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(language.text("patch.edit_rule_hint"))
                        }
                        .onDelete { rules.remove(atOffsets: $0) }

                        if existingProject != nil {
                            Button {
                                ruleEditor = PatchRuleEditorContext(rule: nil)
                            } label: {
                                Label(language.text("patch.add_rule"), systemImage: "plus.circle.fill")
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                        if !directories.isEmpty {
                            LabeledContent {
                                Text("\(directories.count)")
                                    .foregroundStyle(AppTheme.textMuted)
                            } label: {
                                Text(language.text("patch.folders"))
                                    .foregroundStyle(AppTheme.textPrimary)
                            }
                        }
                    } header: {
                        Text(language.text("patch.captured_content"))
                            .foregroundStyle(AppTheme.textMuted)
                    } footer: {
                        Text(language.text("patch.workspace_edit_footer"))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                    .listRowBackground(AppTheme.cardBackground)
                    .listRowSeparatorTint(AppTheme.cardBorder)
                }

                Section {
                    if existingProject == nil {
                        SecureField(language.text("patch.password_optional"), text: $password)
                            .textContentType(.newPassword)
                            .foregroundStyle(AppTheme.textPrimary)
                    } else {
                        Label(
                            language.text(passwordIsProtected ? "patch.password_locked" : "patch.no_password"),
                            systemImage: passwordIsProtected ? "lock.fill" : "lock.open"
                        )
                        .foregroundStyle(passwordIsProtected ? AppTheme.accent : AppTheme.textMuted)
                    }
                } header: {
                    Text(language.text("patch.password"))
                        .foregroundStyle(AppTheme.textMuted)
                } footer: {
                    Text(language.text(existingProject == nil
                        ? "patch.password_immutable_footer"
                        : "patch.password_existing_footer"))
                    .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                Section {
                    Toggle(isOn: $isPrivate) {
                        Label {
                            Text(language.text("patch.private"))
                                .foregroundStyle(AppTheme.textPrimary)
                        } icon: {
                            Image(systemName: "eye.slash.fill")
                                .foregroundStyle(AppTheme.accent)
                        }
                    }
                    .disabled(existingProject != nil)
                } header: {
                    Text(language.text("patch.privacy"))
                        .foregroundStyle(AppTheme.textMuted)
                } footer: {
                    Text(language.text(existingProject == nil
                        ? "patch.private_footer"
                        : "patch.private_existing_footer"))
                    .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                if let validationMessageKey {
                    Section {
                        Label(language.text(validationMessageKey), systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(AppTheme.errRed)
                    }
                    .listRowBackground(AppTheme.errBackground)
                    .listRowSeparatorTint(AppTheme.cardBorder)
                }
            }
            .obsidianGroupedList()
            .navigationTitle(language.text(existingProject == nil ? "patch.new" : "patch.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("common.cancel")) { dismiss() }
                        .foregroundStyle(AppTheme.textMuted)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text("common.done"), action: save)
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .sheet(item: $ruleEditor) { context in
                PatchRuleEditorView(rule: context.rule) { savedRule in
                    if let index = rules.firstIndex(where: { $0.id == savedRule.id }) {
                        rules[index] = savedRule
                    } else {
                        rules.append(savedRule)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
    }

    private func ruleRow(_ rule: PatchRule) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(rule.bundleID)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
            Text(rule.relativePath)
                .font(.caption.monospaced())
                .foregroundStyle(AppTheme.textMuted)
                .lineLimit(2)
            if rule.hasReplacement {
                Text(rule.replacementFilename)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppTheme.accent)
            } else {
                Label(language.text("patch.replacement_required"), systemImage: "exclamationmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.warnAmber)
            }
        }
        .padding(.vertical, 3)
    }

    private func save() {
        let projectName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let projectAuthor = author.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !projectName.isEmpty, projectName.utf8.count <= 120 else {
            validationMessageKey = "patch.error.invalid_project"
            return
        }
        guard projectAuthor.utf8.count <= PatchPackageLimits.maximumAuthorBytes,
              !projectAuthor.unicodeScalars.contains(
                where: CharacterSet.controlCharacters.contains
              ) else {
            validationMessageKey = "patch.error.invalid_author"
            return
        }
        author = projectAuthor
        if existingProject == nil, isPrivate, password.isEmpty {
            validationMessageKey = "patch.error.private_password"
            return
        }
        if existingProject == nil, initialDraft == nil {
            do {
                let canonical = try PatchPathValidator.canonicalBundleIdentifier(bundleID)
                guard canonical == bundleID.trimmingCharacters(in: .whitespacesAndNewlines) else {
                    throw PatchPackageError.invalidBundleIdentifier
                }
                bundleID = canonical
                bundleIdentifiers = [canonical]
            } catch let error as PatchPackageError {
                validationMessageKey = error.localizationKey
                return
            } catch {
                validationMessageKey = "patch.error.invalid_bundle"
                return
            }
        }
        guard !bundleIdentifiers.isEmpty || !rules.isEmpty || !directories.isEmpty else {
            validationMessageKey = "patch.error.invalid_project"
            return
        }
        guard let incompleteRule = rules.first(where: { !$0.hasReplacement }) else {
            saveCompleteProject(named: projectName)
            return
        }
        validationMessageKey = "patch.error.replacement_required"
        ruleEditor = PatchRuleEditorContext(rule: incompleteRule)
    }

    private func saveCompleteProject(named projectName: String) {
        let project = PatchProject(
            id: existingProject?.id ?? UUID(),
            name: projectName,
            author: author,
            isPrivate: isPrivate,
            createdAt: existingProject?.createdAt ?? Date(),
            updatedAt: Date(),
            bundleIdentifiers: bundleIdentifiers,
            directories: directories,
            rules: rules
        )
        do {
            try PatchPackageCodec.validate(project)
            onSave(project, existingProject == nil && !password.isEmpty ? password : nil)
            dismiss()
        } catch let error as PatchPackageError {
            validationMessageKey = error.localizationKey
        } catch {
            validationMessageKey = "patch.error.invalid_project"
        }
    }
}

private struct PatchRuleEditorContext: Identifiable {
    let id = UUID()
    let rule: PatchRule?
}

struct PatchRuleEditorView: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    let originalRule: PatchRule?
    let onSave: (PatchRule) -> Void

    @State private var bundleID: String
    @State private var relativePath: String
    @State private var replacementFilename: String
    @State private var replacementData: Data
    @State private var showFileImporter = false
    @State private var isImporting = false
    @State private var validationMessageKey: String?

    init(rule: PatchRule?, onSave: @escaping (PatchRule) -> Void) {
        originalRule = rule
        self.onSave = onSave
        _bundleID = State(initialValue: rule?.bundleID ?? "")
        _relativePath = State(initialValue: rule?.relativePath ?? "")
        _replacementFilename = State(initialValue: rule?.replacementFilename ?? "")
        _replacementData = State(initialValue: rule?.replacementData ?? Data())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("com.example.app", text: $bundleID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                        .foregroundStyle(AppTheme.textPrimary)
                    TextField("Library/path/file", text: $relativePath)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                        .foregroundStyle(AppTheme.textPrimary)
                } header: {
                    Text(language.text("patch.destination"))
                        .foregroundStyle(AppTheme.textMuted)
                } footer: {
                    Text(language.text("patch.bundle_not_uuid_footer"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                Section {
                    Button {
                        showFileImporter = true
                    } label: {
                        HStack(spacing: 12) {
                            AppRowIcon(
                                systemName: replacementFilename.isEmpty ? "doc.badge.plus" : "doc.fill",
                                tint: AppTheme.accent,
                                symbolSize: 15,
                                frameSize: 34
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(replacementFilename.isEmpty
                                     ? language.text("patch.choose_file")
                                     : replacementFilename)
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .lineLimit(1)
                                Text(language.text(replacementFilename.isEmpty
                                     ? "patch.replacement_required"
                                     : "patch.change_replacement"))
                                    .font(.caption)
                                    .foregroundStyle(replacementFilename.isEmpty ? AppTheme.warnAmber : AppTheme.textMuted)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppTheme.textMuted.opacity(0.7))
                        }
                        .contentShape(Rectangle())
                    }
                    .disabled(isImporting)
                    if isImporting {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(AppTheme.accent)
                            Text(language.text("patch.importing_replacement"))
                                .font(.subheadline)
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }
                    if !replacementFilename.isEmpty {
                        LabeledContent {
                            Text(ByteCountFormatter.string(
                                fromByteCount: Int64(replacementData.count),
                                countStyle: .file
                            ))
                            .foregroundStyle(AppTheme.textMuted)
                        } label: {
                            Text(language.text("patch.file_size"))
                                .foregroundStyle(AppTheme.textPrimary)
                        }
                    }
                } header: {
                    Text(language.text("patch.replacement_file"))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .listRowBackground(AppTheme.cardBackground)
                .listRowSeparatorTint(AppTheme.cardBorder)

                if let validationMessageKey {
                    Section {
                        Label(language.text(validationMessageKey), systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(AppTheme.errRed)
                    }
                    .listRowBackground(AppTheme.errBackground)
                    .listRowSeparatorTint(AppTheme.cardBorder)
                }
            }
            .obsidianGroupedList()
            .navigationTitle(language.text(originalRule == nil ? "patch.add_rule" : "patch.edit_rule"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text("common.cancel")) { dismiss() }
                        .foregroundStyle(AppTheme.textMuted)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text("common.done"), action: save)
                        .fontWeight(.semibold)
                        .foregroundStyle(AppTheme.accent)
                        .disabled(isImporting)
                }
            }
            .sheet(isPresented: $showFileImporter) {
                FileDocumentPicker(
                    allowsMultipleSelection: false,
                    onSelection: { result in
                        showFileImporter = false
                        importFile(result)
                    },
                    onCancel: {
                        showFileImporter = false
                    }
                )
                .ignoresSafeArea()
            }
        }
        .preferredColorScheme(.dark)
        .tint(AppTheme.accent)
    }

    private func importFile(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        isImporting = true
        validationMessageKey = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
            do {
                let values = try url.resourceValues(
                    forKeys: [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey]
                )
                guard values.isDirectory != true,
                      values.isSymbolicLink != true,
                      values.isRegularFile == true else {
                    throw PatchPackageError.invalidProject
                }
                let importedData = try Data(contentsOf: url, options: .mappedIfSafe)
                DispatchQueue.main.async {
                    replacementData = importedData
                    replacementFilename = url.lastPathComponent
                    isImporting = false
                }
            } catch let error as PatchPackageError {
                DispatchQueue.main.async {
                    validationMessageKey = error.localizationKey
                    isImporting = false
                }
            } catch {
                DispatchQueue.main.async {
                    validationMessageKey = "patch.error.invalid_project"
                    isImporting = false
                }
            }
        }
    }

    private func save() {
        do {
            let canonicalBundle = try PatchPathValidator.canonicalBundleIdentifier(bundleID)
            let canonicalPath = try PatchPathValidator.canonicalRelativePath(relativePath)
            guard !replacementFilename.isEmpty else { throw PatchPackageError.invalidProject }
            onSave(PatchRule(
                id: originalRule?.id ?? UUID(),
                bundleID: canonicalBundle,
                relativePath: canonicalPath,
                replacementFilename: replacementFilename,
                replacementData: replacementData
            ))
            dismiss()
        } catch let error as PatchPackageError {
            validationMessageKey = error.localizationKey
        } catch {
            validationMessageKey = "patch.error.invalid_project"
        }
    }
}
