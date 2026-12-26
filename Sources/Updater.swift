import Cocoa
import CryptoKit
import Security

struct ReleaseVersion: Comparable {
    let parts: [Int]
    init?(_ raw: String) {
        let value = raw.hasPrefix("v") ? String(raw.dropFirst()) : raw
        let fields = value.split(separator: ".", omittingEmptySubsequences: false)
        guard fields.count == 3, fields.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
        let numbers = fields.compactMap { Int($0) }
        guard numbers.count == 3 else { return nil }
        parts = numbers
    }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.parts.lexicographicallyPrecedes(rhs.parts) }
}

struct GitHubRelease: Decodable {
    struct Asset: Decodable { let name: String; let browser_download_url: URL; let size: Int }
    let tag_name: String
    let draft: Bool
    let prerelease: Bool
    let assets: [Asset]
    func archive(after current: ReleaseVersion) -> (ReleaseVersion, Asset, Asset)? {
        guard !draft, !prerelease, let version = ReleaseVersion(tag_name), version > current else { return nil }
        let name = "Key-Parade-\(version.parts.map(String.init).joined(separator: "."))-universal.zip"
        func asset(_ name: String, limit: Int) -> Asset? {
            let url = "https://github.com/mitch1991/key-parade/releases/download/\(tag_name)/\(name)"
            return assets.first { $0.name == name && $0.browser_download_url.absoluteString == url && $0.size > 0 && $0.size <= limit }
        }
        guard let zip = asset(name, limit: 100_000_000), let checksum = asset(name + ".sha256", limit: 1024) else { return nil }
        return (version, zip, checksum)
    }
}

final class Updater: ObservableObject {
    static let releases = URL(string: "https://github.com/mitch1991/key-parade/releases")!
    private static let endpoint = URL(string: "https://api.github.com/repos/mitch1991/key-parade/releases/latest")!
    @Published private(set) var status = ""
    @Published private(set) var busy = false
    @Published private(set) var ready = false
    private var pending: (app: URL, directory: URL, version: ReleaseVersion)?
    private var lastCheck: Date?
    private var generation = 0
    private var task: Task<Void, Never>?
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 180
        config.httpAdditionalHeaders = ["User-Agent": "Key-Parade-Updater", "Accept": "application/vnd.github+json"]
        return URLSession(configuration: config)
    }()
    var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0" }

    // Called only from the main thread, outside a play session.
    func check(manual: Bool = false) {
        guard !busy, !ready else { return }
        if !manual, let lastCheck, Date().timeIntervalSince(lastCheck) < 3600 { return }
        lastCheck = Date()
        status = "Checking for updates…"
        busy = true
        generation += 1
        let token = generation
        task = Task { @MainActor in
            do {
                guard let current = ReleaseVersion(version) else { throw UpdateError.invalid("Invalid installed version.") }
                let (data, response) = try await session.data(from: Self.endpoint)
                if (response as? HTTPURLResponse)?.statusCode == 404 {
                    finish(token, "No published release yet."); return
                }
                try Self.requireOK(response)
                guard token == generation else { return }
                let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
                guard let latest = ReleaseVersion(release.tag_name) else { throw UpdateError.invalid("Invalid release version.") }
                guard latest > current, !release.draft, !release.prerelease else {
                    finish(token, "You’re up to date."); return
                }
                guard let (target, archive, checksum) = release.archive(after: current) else {
                    throw UpdateError.invalid("New release has no compatible update archive.")
                }
                // Require a genuine Developer ID build before downloading executable content.
                let requirement = try Self.signingRequirement()
                guard token == generation else { return }
                status = "Downloading \(release.tag_name)…"
                let (hashData, hashResponse) = try await session.data(from: checksum.browser_download_url)
                try Self.requireOK(hashResponse)
                guard hashData.count <= 1024, let expected = String(data: hashData, encoding: .utf8)?.split(whereSeparator: \.isWhitespace).first,
                    expected.count == 64, expected.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { throw UpdateError.invalid("Invalid update checksum.") }
                guard token == generation else { return }
                let (file, zipResponse) = try await session.download(from: archive.browser_download_url)
                defer { try? FileManager.default.removeItem(at: file) }
                try Self.requireOK(zipResponse)
                guard token == generation else { return }
                status = "Verifying signed update…"
                let staged = try await Task.detached(priority: .utility) {
                    let bytes = try Data(contentsOf: file, options: .mappedIfSafe)
                    guard bytes.count == archive.size, SHA256.hash(data: bytes).map({ String(format: "%02x", $0) }).joined() == expected.lowercased() else { throw UpdateError.invalid("Update checksum mismatch.") }
                    return try Self.stage(file, target: target, requirement: requirement)
                }.value
                guard token == generation else { try? FileManager.default.removeItem(at: staged.directory); return }
                pending = (staged.app, staged.directory, target)
                ready = true
                finish(token, "Update ready. It will install when you quit.")
            } catch {
                finish(token, "Update unavailable: \(error.localizedDescription)")
            }
        }
    }
    private func finish(_ token: Int, _ message: String) {
        guard token == generation else { return }
        busy = false
        task = nil
        status = message
    }
    func pause() {
        guard busy else { return }
        generation += 1
        task?.cancel()
        task = nil
        lastCheck = nil
        busy = false
        status = ""
    }
    func cancel() {
        pause()
        lastCheck = nil
        ready = false
        status = ""
        if let pending { try? FileManager.default.removeItem(at: pending.directory) }
        pending = nil
    }
    private static func requireOK(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, http.url?.scheme == "https" else {
            throw UpdateError.invalid("Release server is unavailable.")
        }
    }
    private static func signingRequirement() throws -> SecRequirement {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(Bundle.main.bundleURL as CFURL, [], &code) == errSecSuccess, let code else { throw UpdateError.invalid("Cannot verify installed app.") }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let team = (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String,
              team.count == 10, team.allSatisfy({ $0.isASCII && ($0.isUppercase || $0.isNumber) }) else {
            throw UpdateError.invalid("Install the signed release from GitHub to enable automatic updates.")
        }
        let expression = "anchor apple generic and identifier \"local.mitch.KeyParade\" and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"\(team)\""
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString(expression as CFString, [], &requirement) == errSecSuccess, let requirement else { throw UpdateError.invalid("Cannot create signature requirement.") }
        try verify(Bundle.main.bundleURL, requirement: requirement)
        return requirement
    }
    private static func verify(_ app: URL, requirement: SecRequirement) throws {
        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess else { throw UpdateError.invalid("Developer ID signature validation failed.") }
    }
    private static func stage(_ file: URL, target: ReleaseVersion, requirement: SecRequirement) throws -> (app: URL, directory: URL) {
        let fm = FileManager.default
        let directory = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: Bundle.main.bundleURL, create: true)
        do {
            let zip = directory.appendingPathComponent("update.zip")
            try fm.copyItem(at: file, to: zip)
            let process = Process()
            // bsdtar's default extraction rejects traversal and symlink escapes.
            // On macOS it also restores AppleDouble metadata from ditto ZIPs.
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
            process.arguments = ["-xf", zip.path, "-C", directory.path]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run(); process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw UpdateError.invalid("Unable to unpack update.") }
            let app = directory.appendingPathComponent("Key Parade.app")
            try verifyCandidate(app, target: target, requirement: requirement)
            // Check the notarized ticket and Gatekeeper policy before staging.
            let gatekeeper = Process()
            gatekeeper.executableURL = URL(fileURLWithPath: "/usr/sbin/spctl")
            gatekeeper.arguments = ["--assess", "--type", "execute", app.path]
            gatekeeper.standardOutput = FileHandle.nullDevice; gatekeeper.standardError = FileHandle.nullDevice
            try gatekeeper.run(); gatekeeper.waitUntilExit()
            guard gatekeeper.terminationStatus == 0 else { throw UpdateError.invalid("Gatekeeper rejected the update.") }
            return (app, directory)
        } catch {
            try? fm.removeItem(at: directory)
            throw error
        }
    }
    private static func verifyCandidate(_ app: URL, target: ReleaseVersion, requirement: SecRequirement) throws {
        guard try app.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey]).isSymbolicLink == false,
              let bundle = Bundle(url: app), bundle.bundleIdentifier == "local.mitch.KeyParade",
              let raw = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              ReleaseVersion(raw) == target else { throw UpdateError.invalid("Unexpected update bundle.") }
        try verify(app, requirement: requirement)
    }
    // Release CI exercises the real extraction, Developer ID and Gatekeeper
    // path with its signed archive, without installing over the running app.
    static func verifyReleaseArchive(_ file: URL) throws {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let version = ReleaseVersion(raw) else { throw UpdateError.invalid("Invalid installed version.") }
        let result = try stage(file, target: version, requirement: signingRequirement())
        defer { try? FileManager.default.removeItem(at: result.directory) }
        try verifyCandidate(result.app, target: version, requirement: signingRequirement())
    }
    // Atomic swap on the same volume; the old app is left untouched if the swap fails.
    func installOnQuit() throws {
        guard let pending else { return }
        try Self.verifyCandidate(pending.app, target: pending.version, requirement: Self.signingRequirement())
        let result = pending.app.path.withCString { source in
            Bundle.main.bundleURL.path.withCString { destination in renamex_np(source, destination, UInt32(RENAME_SWAP)) }
        }
        guard result == 0 else { throw UpdateError.invalid("Cannot replace the app. Move Key Parade to a writable Applications folder or install from GitHub.") }
        try? FileManager.default.removeItem(at: pending.directory)
        self.pending = nil
        ready = false
    }
}

private enum UpdateError: LocalizedError {
    case invalid(String)
    var errorDescription: String? { if case .invalid(let reason) = self { return reason }; return nil }
}
