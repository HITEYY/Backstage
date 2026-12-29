import AppKit
import BackUpdater
import CryptoKit

struct SuiteRelease: Equatable, Sendable {
    let version: String
    let assetID: Int
    let digest: String

    struct Response: Decodable {
        let tag_name: String
        let draft, prerelease: Bool
        let assets: [Asset]
        struct Asset: Decodable {
            let id: Int
            let name: String
            let digest: String?
        }
    }

    static func components(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count),
              parts.allSatisfy({ !$0.isEmpty && $0.count <= 9 && $0.allSatisfy { $0.isASCII && $0.isNumber } })
        else { return nil }
        return parts.compactMap { Int($0) } + Array(repeating: 0, count: 4 - parts.count)
    }

    func isNewer(than installed: String) -> Bool {
        guard let current = Self.components(installed), let next = Self.components(version) else { return false }
        return current.lexicographicallyPrecedes(next)
    }

    static func parse(_ data: Data, product: Product) throws -> Self? {
        let list = try JSONDecoder().decode([Response].self, from: data)
        guard let latest = list.first(where: { !$0.draft && !$0.prerelease }) else { return nil }
        let version = String(latest.tag_name.dropFirst())
        guard latest.tag_name.hasPrefix("v"), components(version) != nil,
              let asset = latest.assets.first(where: { $0.name == "\(product.id)-\(version)-arm64.zip" }),
              asset.id > 0, let digest = asset.digest, digest.hasPrefix("sha256:"),
              digest.count == 71, digest.dropFirst(7).allSatisfy(\.isHexDigit)
        else { throw ReleaseError.package }
        return Self(version: version, assetID: asset.id, digest: String(digest.dropFirst(7)).lowercased())
    }
}

enum ReleaseError: String, LocalizedError {
    case cli = "GitHub CLI를 설치하고 gh auth login으로 로그인하세요."
    case access = "GitHub 연결과 비공개 저장소 읽기 권한을 확인하세요."
    case package = "버전, arm64 ZIP 또는 체크섬을 확인할 수 없습니다."
    case invalid = "앱의 버전, 서명 또는 Apple 공증을 확인할 수 없습니다."
    case changed = "설치 사본이 변경되었거나 관리 대상이 아닙니다. 다시 확인하세요."
    case running = "실행 중인 앱이 종료되지 않아 작업을 진행할 수 없습니다."
    case system = "이 앱은 더 최신 macOS가 필요합니다."
    var errorDescription: String? { tr(rawValue) }
}

enum GitHubReleases {
    static func run(_ tool: String, _ args: [String], output: FileHandle? = nil) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = args
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        var env = ProcessInfo.processInfo.environment
        env["GH_PROMPT_DISABLED"] = "1"
        env["GH_NO_UPDATE_NOTIFIER"] = "1"
        env["GH_PAGER"] = "cat"
        process.environment = env
        let pipe = Pipe()
        if let output { process.standardOutput = output } else { process.standardOutput = pipe }
        try process.run()
        let data = output == nil ? pipe.fileHandleForReading.readDataToEndOfFile() : Data()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw tool.hasSuffix("/gh") ? ReleaseError.access : ReleaseError.invalid
        }
        return data
    }

    static func locateGH(environment: [String: String] = ProcessInfo.processInfo.environment,
                         isExecutable: (String) -> Bool = FileManager.default.isExecutableFile) -> String? {
        var candidates = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"]
        if let pathEnv = environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                let path = String(dir)
                guard path.hasPrefix("/") else { continue }
                let candidate = URL(fileURLWithPath: path).appending(path: "gh").standardizedFileURL.path
                if !candidates.contains(candidate) { candidates.append(candidate) }
            }
        }
        return candidates.first(where: isExecutable)
    }

    static func api(_ product: Product, asset: Int? = nil, output: FileHandle? = nil) throws -> Data {
        guard Product.catalog.contains(product), let gh = locateGH()
        else { throw ReleaseError.cli }
        let endpoint = "repos/stormixus/\(product.id)/releases"
        let args = asset.map { [endpoint + "/assets/\($0)", "-H", "Accept: application/octet-stream"] }
            ?? [endpoint + "?per_page=30"]
        return try run(gh, ["api", "--hostname", "github.com"] + args, output: output)
    }

    static func latest(_ product: Product) throws -> SuiteRelease? {
        try SuiteRelease.parse(api(product), product: product)
    }
}

struct ReleaseInstall: Sendable {
    let product: Product
    let applications: URL
    let isRunning: @Sendable (String) -> Bool

    init(product: Product, applications: URL? = nil,
         isRunning: @escaping @Sendable (String) -> Bool = {
             !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty
         }) {
        self.product = product
        self.isRunning = isRunning
        self.applications = applications ?? Self.installDirectory(for: product,
            user: FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications"),
            system: URL(filePath: "/Applications"),
            suite: URL(filePath: "/Applications/Backstage"))
    }

    // Follow a moved bundle. checkTarget still requires its original receipt before any mutation.
    static func installDirectory(for product: Product, user: URL, system: URL, suite: URL? = nil) -> URL {
        let name = product.id + ".app"
        let files = FileManager.default
        if let suite, files.fileExists(atPath: suite.appending(path: name).path) { return suite }
        if files.fileExists(atPath: user.appending(path: name).path) { return user }
        if files.fileExists(atPath: system.appending(path: name).path) { return system }
        return suite ?? user
    }

    var target: URL { applications.appending(path: product.id + ".app") }
    var key: String { "GitHubReceipt." + product.id }

    struct Receipt: Codable, Equatable, Sendable {
        let version: String
        let signature: Data
        let inode: UInt64
    }

    func validate(_ url: URL) throws -> Receipt {
        guard let id = product.bundleID, url.resolvingSymlinksInPath().path == url.standardizedFileURL.path,
              let install = Discovery.inspect(url, for: product),
              let signature = Validation.signature(at: url, id: id),
              let inode = try FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? NSNumber
        else { throw ReleaseError.invalid }
        return Receipt(version: install.version, signature: signature, inode: inode.uint64Value)
    }

    // A download may start while the app runs. Replacing or removing the bundle may not.
    func checkTarget(_ old: Receipt?, whileRunning: Bool = false) throws {
        guard Product.catalog.contains(product),
              applications.standardizedFileURL.path == applications.resolvingSymlinksInPath().path,
              (try? applications.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true
        else { throw ReleaseError.changed }
        if let old {
            guard try validate(target) == old else { throw ReleaseError.changed }
        } else if FileManager.default.fileExists(atPath: target.path) { throw ReleaseError.changed }
        guard let id = product.bundleID, whileRunning || !isRunning(id)
        else { throw ReleaseError.running }
    }

    func remove(_ old: Receipt, trash: (URL) throws -> Void = {
        try FileManager.default.trashItem(at: $0, resultingItemURL: nil)
    }) throws {
        try checkTarget(old)
        try trash(target)
    }

    func verifyDistribution(_ app: URL, version: String) throws -> Receipt {
        let receipt = try validate(app)
        guard receipt.version == version else { throw ReleaseError.invalid }
        let requirement = "=anchor apple generic and certificate leaf[subject.OU] = \"2TRCDEKA52\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
        _ = try GitHubReleases.run("/usr/bin/codesign", ["--verify","--deep","--strict","-R",requirement,app.path])
        _ = try GitHubReleases.run("/usr/sbin/spctl", ["--assess","--type","execute",app.path])
        if let min = Bundle(url: app)?.object(forInfoDictionaryKey: "LSMinimumSystemVersion") as? String,
           let v = SuiteRelease.components(min),
           !ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion: v[0], minorVersion: v[1], patchVersion: v[2])) {
            throw ReleaseError.system
        }
        return receipt
    }

    struct Staged: Sendable {
        let work: URL
        let app: URL
        let receipt: Receipt
    }

    func install(_ release: SuiteRelease, replacing old: Receipt?) throws -> Receipt {
        let staged = try stage(release, replacing: old)
        defer { discard(staged) }
        return try swap(staged, replacing: old)
    }

    // Downloads and verifies without touching the installed copy, so the app can keep running.
    func stage(_ release: SuiteRelease, replacing old: Receipt?) throws -> Staged {
        let fm = FileManager.default
        try checkTarget(old, whileRunning: true)
        if let old, !release.isNewer(than: old.version) { throw ReleaseError.changed }
        try fm.createDirectory(at: applications, withIntermediateDirectories: true)
        try checkTarget(old, whileRunning: true)
        let work = applications.appending(path: ".backstage-" + UUID().uuidString)
        try fm.createDirectory(at: work, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        var ready = false
        defer { if !ready { try? fm.removeItem(at: work) } }
        let zip = work.appending(path: "package.zip")
        try Data().write(to: zip)
        let handle = try FileHandle(forWritingTo: zip)
        defer { try? handle.close() }
        _ = try GitHubReleases.api(product, asset: release.assetID, output: handle)
        try handle.synchronize()
        let hash = SHA256.hash(data: try Data(contentsOf: zip, options: .mappedIfSafe))
        guard hash.map({ String(format: "%02x", $0) }).joined() == release.digest else { throw ReleaseError.package }
        let unpacked = work.appending(path: "unpacked")
        try fm.createDirectory(at: unpacked, withIntermediateDirectories: false)
        _ = try GitHubReleases.run("/usr/bin/tar", ["-xf",zip.path,"-C",unpacked.path])
        let app = unpacked.appending(path: target.lastPathComponent)
        let receipt = try verifyDistribution(app, version: release.version)
        ready = true
        return Staged(work: work, app: app, receipt: receipt)
    }

    func swap(_ staged: Staged, replacing old: Receipt?) throws -> Receipt {
        try checkTarget(old)
        guard try validate(staged.app) == staged.receipt else { throw ReleaseError.changed }
        let flag = old == nil ? RENAME_EXCL : RENAME_SWAP
        guard renamex_np(staged.app.path, target.path, UInt32(flag)) == 0 else { throw ReleaseError.changed }
        return staged.receipt
    }

    // After a swap this also deletes the replaced version, which now sits in the work folder.
    func discard(_ staged: Staged) { try? FileManager.default.removeItem(at: staged.work) }
}
