import CryptoKit
import Foundation

struct AOVPatchTarget: Identifiable, Hashable {
    let id: String
    let badge: String
    let nameKey: String
    let bundleID: String
    let payloadResource: String
    let payloadExtension: String
    let payloadFilename: String

    static let aovVN = AOVPatchTarget(
        id: "com.garena.game.kgvn",
        badge: "VN",
        nameKey: "patch_hack.game_aov_vn",
        bundleID: "com.garena.game.kgvn",
        payloadResource: "CoreAssets",
        payloadExtension: "dat",
        payloadFilename: "HeroSkin_1.bytes"
    )

    static let allTargets: [AOVPatchTarget] = [.aovVN]
}

struct AOVTargetInspection: Equatable {
    let isInstalled: Bool
    let isApplied: Bool
    let matchedPaths: [String]
}

struct AOVPatchOutcome: Equatable {
    let targetBundleID: String
    let patchedPaths: [String]
}

struct AOVOnlineUpdateStatus: Equatable {
    enum Source: Equatable {
        case bundled
        case cachedOnline
    }

    let source: Source
    let versionLabel: String
    let updatedAt: Date?
    let lastCheckedAt: Date?
}

enum AOVOnlineSyncResult: Equatable {
    case upToDate(AOVOnlineUpdateStatus)
    case updated(AOVOnlineUpdateStatus)
    case disabled(AOVOnlineUpdateStatus)
    case failed(String, fallback: AOVOnlineUpdateStatus)
}

enum AOVPatchError: Error {
    case bundledPayloadMissing(String)
    case gameNotInstalled(String)
    case payloadTargetNotFound(String, String)
    case noBackupFound
    case patchEngine(PatchPackageError)
    case unexpected(String)

    func localizedDescription(language: AppLanguage) -> String {
        switch self {
        case .bundledPayloadMissing:
            return language.text("patch_hack.error_payload_missing")
        case .gameNotInstalled(let bundleID):
            return language.text("patch_hack.error_game_missing", bundleID)
        case .payloadTargetNotFound(_, let bundleID):
            return language.text("patch_hack.error_target_not_found", bundleID)
        case .noBackupFound:
            return language.text("patch_hack.error_no_backup")
        case .patchEngine(let error):
            return language.text(error.localizationKey)
        case .unexpected(let detail):
            return detail
        }
    }
}

enum AOVPatchService {
    static let projectID = UUID(uuidString: "A0F1F1C5-3105-4A07-9C2E-000000000001")!
    static let onlineUpdateEnabledKey = "aov_patch.online_update_enabled.v1"
    private static let maximumSearchDepth = 10

    private static let onlineCommitsURL = URL(
        string: "https://api.github.com/repos/TuanAnhCao/3105-Obsidian/commits?path=ThreeOneOSFive/CoreAssets.dat&per_page=1"
    )!
    private static let onlineRawBaseURLString =
        "https://raw.githubusercontent.com/TuanAnhCao/3105-Obsidian/main/ThreeOneOSFive/CoreAssets.dat"

    private static let cachedCommitKey = "aov_patch.online.commit_sha.v1"
    private static let cachedETagKey = "aov_patch.online.etag.v1"
    private static let cachedPlainSHAKey = "aov_patch.online.plain_sha256.v1"
    private static let bundledPlainSHAKey = "aov_patch.online.bundled_sha256.v1"
    private static let cachedUpdatedAtKey = "aov_patch.online.updated_at.v1"
    private static let lastCheckedAtKey = "aov_patch.online.last_checked_at.v1"

    static var isOnlineUpdateEnabled: Bool {
        if UserDefaults.standard.object(forKey: onlineUpdateEnabledKey) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: onlineUpdateEnabledKey)
    }

    static func currentPayloadStatus(target: AOVPatchTarget = .aovVN) -> AOVOnlineUpdateStatus {
        reconcileBundledCacheIfNeeded(target: target)
        let defaults = UserDefaults.standard
        let lastChecked = defaults.object(forKey: lastCheckedAtKey) as? Date

        if isOnlineUpdateEnabled,
           let cachedURL = cachedOnlineAssetURL(target: target),
           FileManager.default.fileExists(atPath: cachedURL.path),
           let cachedSHA = defaults.string(forKey: cachedPlainSHAKey),
           !cachedSHA.isEmpty {
            let commitShort = defaults.string(forKey: cachedCommitKey).map { String($0.prefix(7)) }
            let label = commitShort ?? String(cachedSHA.prefix(8))
            let updatedAt = defaults.object(forKey: cachedUpdatedAtKey) as? Date
            return AOVOnlineUpdateStatus(
                source: .cachedOnline,
                versionLabel: label,
                updatedAt: updatedAt,
                lastCheckedAt: lastChecked
            )
        }

        let bundledLabel = (try? bundledPlainSHA256(target: target)).map { String($0.prefix(8)) } ?? "local"
        return AOVOnlineUpdateStatus(
            source: .bundled,
            versionLabel: bundledLabel,
            updatedAt: nil,
            lastCheckedAt: lastChecked
        )
    }

    static func clearOnlineCache(target: AOVPatchTarget = .aovVN) {
        if let url = cachedOnlineAssetURL(target: target) {
            try? FileManager.default.removeItem(at: url)
        }
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: cachedCommitKey)
        defaults.removeObject(forKey: cachedETagKey)
        defaults.removeObject(forKey: cachedPlainSHAKey)
        defaults.removeObject(forKey: cachedUpdatedAtKey)
    }

    static func syncOnlinePayload(
        target: AOVPatchTarget = .aovVN,
        force: Bool = false,
        timeout: TimeInterval = 5.0
    ) async -> AOVOnlineSyncResult {
        await OnlineSyncCoordinator.shared.run(target: target, force: force, timeout: timeout)
    }

    static func inspect(target: AOVPatchTarget = .aovVN) -> AOVTargetInspection {
#if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--simulate-aov-ready") {
            let receiptExists = DevicePatchService.latestReceipt(projectID: projectID) != nil
            return AOVTargetInspection(
                isInstalled: true,
                isApplied: receiptExists,
                matchedPaths: ["Documents/Resources/IFix/HeroSkin_1.bytes"]
            )
        }
#endif
        let applied = DevicePatchService.latestReceipt(projectID: projectID) != nil
        guard let containerPath = ContainerStore.resolveAppContainerPath(bundleID: target.bundleID),
              ContainerStore.isApplicationContainerPath(containerPath) else {
            return AOVTargetInspection(isInstalled: false, isApplied: applied, matchedPaths: [])
        }
        let containerURL = PatchPathValidator.canonicalFileURL(
            URL(fileURLWithPath: containerPath, isDirectory: true)
        )
        let paths = findPayloadRelativePaths(in: containerURL, filename: target.payloadFilename)
        return AOVTargetInspection(isInstalled: true, isApplied: applied, matchedPaths: paths)
    }

    static func apply(target: AOVPatchTarget = .aovVN) throws -> AOVPatchOutcome {
        let loaded = try loadActiveEncryptedPayload(target: target)
        let encryptedData = loaded.encryptedData
        let payloadSourceLabel = loaded.status.source == .cachedOnline
            ? "online(\(loaded.status.versionLabel))"
            : "bundled(\(loaded.status.versionLabel))"

        let payloadData: Data
        do {
            payloadData = try decryptBundledAsset(encryptedData)
        } catch {
            if loaded.status.source == .cachedOnline {
                clearOnlineCache(target: target)
            }
            throw AOVPatchError.unexpected(error.localizedDescription)
        }

        guard let containerPath = ContainerStore.resolveAppContainerPath(bundleID: target.bundleID),
              ContainerStore.isApplicationContainerPath(containerPath) else {
            throw AOVPatchError.gameNotInstalled(target.bundleID)
        }

        let containerURL = PatchPathValidator.canonicalFileURL(
            URL(fileURLWithPath: containerPath, isDirectory: true)
        )

        if let existingReceipt = DevicePatchService.latestReceipt(projectID: projectID) {
            do {
                try DevicePatchService.restore(receipt: existingReceipt, allowChangedTargets: true)
                log("aov-patch: restored previous backup before re-applying \(target.payloadFilename)")
            } catch let error as PatchPackageError {
                throw AOVPatchError.patchEngine(error)
            } catch {
                throw AOVPatchError.unexpected(error.localizedDescription)
            }
        }

        let matchedPaths = findPayloadRelativePaths(in: containerURL, filename: target.payloadFilename)
        guard !matchedPaths.isEmpty else {
            log("aov-patch: no \(target.payloadFilename) found inside \(target.bundleID)")
            throw AOVPatchError.payloadTargetNotFound(target.payloadFilename, target.bundleID)
        }

        let rules = matchedPaths.map { relativePath in
            PatchRule(
                bundleID: target.bundleID,
                relativePath: relativePath,
                replacementFilename: target.payloadFilename,
                replacementData: payloadData
            )
        }

        let project = PatchProject(
            id: projectID,
            name: "Patch Hack — AOV ESP",
            author: "3105",
            isPrivate: false,
            bundleIdentifiers: [target.bundleID],
            directories: [],
            rules: rules
        )

        do {
            _ = try DevicePatchService.apply(project: project)
            log("aov-patch: applied \(target.payloadFilename) [\(payloadSourceLabel)] (\(payloadData.count) bytes) -> \(matchedPaths.joined(separator: ", "))")
            return AOVPatchOutcome(targetBundleID: target.bundleID, patchedPaths: matchedPaths)
        } catch let error as PatchPackageError {
            log("aov-patch: apply failed (\(error))")
            throw AOVPatchError.patchEngine(error)
        } catch {
            log("aov-patch: apply failed (\(error.localizedDescription))")
            throw AOVPatchError.unexpected(error.localizedDescription)
        }
    }

    static func restore() throws {
        guard let receipt = DevicePatchService.latestReceipt(projectID: projectID) else {
            throw AOVPatchError.noBackupFound
        }
        do {
            try DevicePatchService.restore(receipt: receipt, allowChangedTargets: true)
            log("aov-patch: restored original HeroSkin_1.bytes backup")
        } catch let error as PatchPackageError {
            log("aov-patch: restore failed (\(error))")
            throw AOVPatchError.patchEngine(error)
        } catch {
            log("aov-patch: restore failed (\(error.localizedDescription))")
            throw AOVPatchError.unexpected(error.localizedDescription)
        }
    }

    static func findPayloadRelativePaths(
        in containerRoot: URL,
        filename: String,
        fileManager: FileManager = .default
    ) -> [String] {
        let documentsURL = containerRoot.appendingPathComponent("Documents", isDirectory: true)
        let inDocuments = scanDirectory(
            documentsURL,
            relativeTo: containerRoot,
            filename: filename,
            fileManager: fileManager
        )
        if !inDocuments.isEmpty {
            return inDocuments
        }
        return scanDirectory(
            containerRoot,
            relativeTo: containerRoot,
            filename: filename,
            skipTopLevelNames: ["tmp", ".Trash", "SystemData"],
            fileManager: fileManager
        )
    }

    private static func scanDirectory(
        _ directoryURL: URL,
        relativeTo containerRoot: URL,
        filename: String,
        skipTopLevelNames: Set<String> = [],
        fileManager: FileManager
    ) -> [String] {
        let rootPath = PatchPathValidator.canonicalFileURL(containerRoot).path
        let rootPrefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        var results: [String] = []
        var seen = Set<String>()

        guard let enumerator = fileManager.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .isDirectoryKey],
            options: [.skipsPackageDescendants]
        ) else {
            return []
        }

        for case let candidateURL as URL in enumerator {
            if enumerator.level > maximumSearchDepth {
                enumerator.skipDescendants()
                continue
            }
            if !skipTopLevelNames.isEmpty,
               enumerator.level == 1,
               skipTopLevelNames.contains(candidateURL.lastPathComponent) {
                enumerator.skipDescendants()
                continue
            }

            guard let values = try? candidateURL.resourceValues(
                forKeys: [.isRegularFileKey, .isSymbolicLinkKey]
            ) else {
                continue
            }
            if values.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            guard values.isRegularFile == true,
                  candidateURL.lastPathComponent.caseInsensitiveCompare(filename) == .orderedSame else {
                continue
            }

            let canonicalPath = PatchPathValidator.canonicalFileURL(candidateURL).path
            guard canonicalPath.hasPrefix(rootPrefix) else { continue }
            let rawRelative = String(canonicalPath.dropFirst(rootPrefix.count))
            guard let canonicalRelative = try? PatchPathValidator.canonicalRelativePath(rawRelative),
                  seen.insert(canonicalRelative).inserted else {
                continue
            }
            results.append(canonicalRelative)
        }

        return results.sorted()
    }

    private static let assetMask: [UInt8] = [
        0xB0, 0x38, 0x3E, 0x9D, 0xE8, 0xD7, 0xA9, 0xD3,
        0x80, 0x8C, 0x93, 0xF5, 0x48, 0x5D, 0x5F, 0x57,
        0x42, 0x4A, 0xD7, 0x68, 0x4C, 0xCF, 0xF8, 0x58,
        0x3D, 0x52, 0xCC, 0x64, 0x12, 0x83, 0xF3, 0x78
    ]

    private static let assetPart: [UInt8] = [
        0xCD, 0x76, 0x5E, 0x64, 0xCA, 0x21, 0x91, 0x59,
        0x4F, 0x85, 0x9F, 0x12, 0xA2, 0xAA, 0xCF, 0x3D,
        0x3A, 0x99, 0x91, 0xBC, 0xD6, 0xDD, 0x96, 0x8C,
        0x18, 0x2A, 0x8A, 0x8E, 0x08, 0x8F, 0x82, 0xBD
    ]

    private static func decryptBundledAsset(_ encryptedData: Data) throws -> Data {
        let keyBytes = zip(assetMask, assetPart).map(^)
        let key = SymmetricKey(data: Data(keyBytes))
        let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
        return try AES.GCM.open(
            sealedBox,
            using: key,
            authenticating: Data("3105.CoreAssets.v1".utf8)
        )
    }

    private static func bundledAssetURL(target: AOVPatchTarget) -> URL? {
        Bundle.main.url(forResource: target.payloadResource, withExtension: target.payloadExtension)
    }

    private static func cachedOnlineAssetURL(target: AOVPatchTarget) -> URL? {
        guard let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            return nil
        }
        return appSupport
            .appendingPathComponent("3105", isDirectory: true)
            .appendingPathComponent("OnlinePayload", isDirectory: true)
            .appendingPathComponent("\(target.payloadResource).dat", isDirectory: false)
    }

    private static func bundledPlainSHA256(target: AOVPatchTarget) throws -> String {
        guard let url = bundledAssetURL(target: target) else {
            throw AOVPatchError.bundledPayloadMissing(target.payloadFilename)
        }
        let enc = try Data(contentsOf: url, options: .mappedIfSafe)
        let plain = try decryptBundledAsset(enc)
        return sha256Hex(plain)
    }

    private static func reconcileBundledCacheIfNeeded(target: AOVPatchTarget) {
        guard let currentBundledSHA = try? bundledPlainSHA256(target: target) else { return }
        let defaults = UserDefaults.standard
        let recorded = defaults.string(forKey: bundledPlainSHAKey)
        if recorded != currentBundledSHA {
            if recorded != nil {
                clearOnlineCache(target: target)
                log("aov-patch: detected updated bundled IPA payload, cleared older online cache")
            }
            defaults.set(currentBundledSHA, forKey: bundledPlainSHAKey)
        }
    }

    private static func loadActiveEncryptedPayload(
        target: AOVPatchTarget
    ) throws -> (encryptedData: Data, status: AOVOnlineUpdateStatus) {
        let status = currentPayloadStatus(target: target)
        if status.source == .cachedOnline,
           let cachedURL = cachedOnlineAssetURL(target: target),
           let cachedData = try? Data(contentsOf: cachedURL, options: .mappedIfSafe),
           (try? decryptBundledAsset(cachedData)) != nil {
            return (cachedData, status)
        }
        if status.source == .cachedOnline {
            clearOnlineCache(target: target)
        }
        guard let payloadURL = bundledAssetURL(target: target) else {
            throw AOVPatchError.bundledPayloadMissing(target.payloadFilename)
        }
        do {
            let bundledData = try Data(contentsOf: payloadURL, options: .mappedIfSafe)
            return (bundledData, currentPayloadStatus(target: target))
        } catch {
            throw AOVPatchError.unexpected(error.localizedDescription)
        }
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private struct GitHubCommitEntry: Decodable {
        struct CommitBody: Decodable {
            struct Committer: Decodable {
                let date: String?
            }
            let committer: Committer?
        }
        let sha: String
        let commit: CommitBody?
    }

    fileprivate static func performOnlineSync(
        target: AOVPatchTarget,
        force: Bool,
        timeout: TimeInterval
    ) async -> AOVOnlineSyncResult {
        reconcileBundledCacheIfNeeded(target: target)
        let current = currentPayloadStatus(target: target)
        if !force && !isOnlineUpdateEnabled {
            return .disabled(current)
        }

        let defaults = UserDefaults.standard
        let bundledSHA = (try? bundledPlainSHA256(target: target)) ?? ""

        // Step 1: Query latest commit touching ThreeOneOSFive/CoreAssets.dat (avoids Fastly CDN 5m lag)
        var commitInfo: (sha: String, date: Date?)?
        do {
            var metaReq = URLRequest(
                url: onlineCommitsURL,
                cachePolicy: .reloadIgnoringLocalCacheData,
                timeoutInterval: min(timeout, 5.0)
            )
            metaReq.setValue("3105-Obsidian", forHTTPHeaderField: "User-Agent")
            metaReq.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (metaData, metaResp) = try await URLSession.shared.data(for: metaReq)
            if let http = metaResp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
               let entries = try? JSONDecoder().decode([GitHubCommitEntry].self, from: metaData),
               let latest = entries.first,
               !latest.sha.isEmpty {
                let parsedDate = latest.commit?.committer?.date.flatMap {
                    ISO8601DateFormatter().date(from: $0)
                }
                commitInfo = (latest.sha, parsedDate)
            }
        } catch {
            // Fall through to direct raw ETag check
        }

        if let commitInfo,
           let recordedCommit = defaults.string(forKey: cachedCommitKey),
           recordedCommit == commitInfo.sha {
            let hasValidCache = current.source == .cachedOnline || !bundledSHA.isEmpty
            if hasValidCache {
                defaults.set(Date(), forKey: lastCheckedAtKey)
                return .upToDate(currentPayloadStatus(target: target))
            }
        }

        // Step 2: Download CoreAssets.dat (commit-pinned if commitInfo known, else main + ETag/cache-buster)
        let downloadURL: URL
        if let commitInfo {
            downloadURL = URL(
                string: "https://raw.githubusercontent.com/TuanAnhCao/3105-Obsidian/\(commitInfo.sha)/ThreeOneOSFive/CoreAssets.dat"
            ) ?? URL(string: onlineRawBaseURLString)!
        } else if force {
            let ts = Int(Date().timeIntervalSince1970)
            downloadURL = URL(string: "\(onlineRawBaseURLString)?cb=\(ts)")!
        } else {
            downloadURL = URL(string: onlineRawBaseURLString)!
        }

        var dlReq = URLRequest(
            url: downloadURL,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: max(timeout, 12.0)
        )
        dlReq.setValue("3105-Obsidian", forHTTPHeaderField: "User-Agent")
        if commitInfo == nil && !force, let etag = defaults.string(forKey: cachedETagKey) {
            dlReq.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: dlReq)
            guard let http = response as? HTTPURLResponse else {
                return .failed("Invalid HTTP response", fallback: current)
            }
            if http.statusCode == 304 {
                defaults.set(Date(), forKey: lastCheckedAtKey)
                return .upToDate(currentPayloadStatus(target: target))
            }
            guard (200..<300).contains(http.statusCode), !data.isEmpty else {
                return .failed("HTTP \(http.statusCode)", fallback: current)
            }

            // Validate AES-256-GCM signature before accepting downloaded bytes
            let plainRemote = try decryptBundledAsset(data)
            let remotePlainSHA = sha256Hex(plainRemote)
            let newETag = http.value(forHTTPHeaderField: "ETag")
            let existingCachedSHA = defaults.string(forKey: cachedPlainSHAKey)

            defaults.set(Date(), forKey: lastCheckedAtKey)
            if let commitInfo {
                defaults.set(commitInfo.sha, forKey: cachedCommitKey)
            }
            if let newETag {
                defaults.set(newETag, forKey: cachedETagKey)
            }

            if !bundledSHA.isEmpty && remotePlainSHA == bundledSHA {
                clearOnlineCache(target: target)
                if let commitInfo {
                    defaults.set(commitInfo.sha, forKey: cachedCommitKey)
                }
                if let newETag {
                    defaults.set(newETag, forKey: cachedETagKey)
                }
                log("aov-patch: online payload matches bundled IPA (\(remotePlainSHA.prefix(8)))")
                return .upToDate(currentPayloadStatus(target: target))
            }

            if existingCachedSHA == remotePlainSHA,
               let cachedURL = cachedOnlineAssetURL(target: target),
               FileManager.default.fileExists(atPath: cachedURL.path) {
                log("aov-patch: online payload already cached (\(remotePlainSHA.prefix(8)))")
                return .upToDate(currentPayloadStatus(target: target))
            }

            guard let destURL = cachedOnlineAssetURL(target: target) else {
                return .failed("Unavailable storage path", fallback: current)
            }
            try FileManager.default.createDirectory(
                at: destURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: destURL, options: .atomic)
            defaults.set(remotePlainSHA, forKey: cachedPlainSHAKey)
            defaults.set(commitInfo?.date ?? Date(), forKey: cachedUpdatedAtKey)
            log("aov-patch: downloaded & verified online payload (\(plainRemote.count) bytes, sha=\(remotePlainSHA.prefix(8)))")
            return .updated(currentPayloadStatus(target: target))
        } catch {
            log("aov-patch: online update check failed — \(error.localizedDescription)")
            return .failed(error.localizedDescription, fallback: current)
        }
    }
}

private actor OnlineSyncCoordinator {
    static let shared = OnlineSyncCoordinator()
    private var inFlightTask: Task<AOVOnlineSyncResult, Never>?

    func run(target: AOVPatchTarget, force: Bool, timeout: TimeInterval) async -> AOVOnlineSyncResult {
        if let existing = inFlightTask {
            return await existing.value
        }
        let task = Task {
            await AOVPatchService.performOnlineSync(target: target, force: force, timeout: timeout)
        }
        inFlightTask = task
        let result = await task.value
        inFlightTask = nil
        return result
    }
}
