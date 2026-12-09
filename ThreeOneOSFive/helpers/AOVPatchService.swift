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

enum AOVPatchError: Error {
    case bundledPayloadMissing(String)
    case gameNotInstalled(String)
    case payloadTargetNotFound(String, String)
    case noBackupFound
    case patchEngine(PatchPackageError)
    case unexpected(String)

    func localizedDescription(language: AppLanguage) -> String {
        switch self {
        case .bundledPayloadMissing(let filename):
            return language.text("patch_hack.error_payload_missing", filename)
        case .gameNotInstalled(let bundleID):
            return language.text("patch_hack.error_game_missing", bundleID)
        case .payloadTargetNotFound(let filename, let bundleID):
            return language.text("patch_hack.error_target_not_found", filename, bundleID)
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
    private static let maximumSearchDepth = 10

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
        guard let payloadURL = Bundle.main.url(
            forResource: target.payloadResource,
            withExtension: target.payloadExtension
        ) else {
            throw AOVPatchError.bundledPayloadMissing(target.payloadFilename)
        }

        let encryptedData: Data
        do {
            encryptedData = try Data(contentsOf: payloadURL, options: .mappedIfSafe)
        } catch {
            throw AOVPatchError.unexpected(error.localizedDescription)
        }

        let payloadData: Data
        do {
            payloadData = try decryptBundledAsset(encryptedData)
        } catch {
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
            log("aov-patch: applied \(target.payloadFilename) (\(payloadData.count) bytes) -> \(matchedPaths.joined(separator: ", "))")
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
}
