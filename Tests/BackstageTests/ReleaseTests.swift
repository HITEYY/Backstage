import Foundation
import Testing
@testable import Backstage

struct ReleaseTests {
    let product = Product.catalog[0]
    let digest = String(repeating: "a", count: 64)

    @Test func followsMovedBundleWithoutOverwritingUnmanagedCopy() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        let user = root.appending(path: "user"), system = root.appending(path: "system")
        func selected() -> URL { ReleaseInstall.installDirectory(for: product, user: user, system: system) }
        #expect(selected() == user)
        let name = product.id + ".app"
        try files.createDirectory(at: system.appending(path: name), withIntermediateDirectories: true)
        #expect(selected() == system)
        let copy = ReleaseInstall(product: product, applications: selected(), isRunning: { _ in false })
        #expect(throws: ReleaseError.changed) { try copy.checkTarget(nil) }
        try files.createDirectory(at: user.appending(path: name), withIntermediateDirectories: true)
        #expect(selected() == user)
    }

    @Test func newInstallsUseTheSuiteFolder() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        let user = root.appending(path: "user"), system = root.appending(path: "system"), suite = system.appending(path: "Backstage")
        func selected() -> URL { ReleaseInstall.installDirectory(for: product, user: user, system: system, suite: suite) }
        #expect(selected() == suite)
        try files.createDirectory(at: user.appending(path: product.id + ".app"), withIntermediateDirectories: true)
        #expect(selected() == user)
        try files.createDirectory(at: suite.appending(path: product.id + ".app"), withIntermediateDirectories: true)
        #expect(selected() == suite)
    }

    @MainActor @Test func interruptedAppsReopen() async throws {
        struct Broken: Error {}
        var steps: [String] = []
        func run(_ running: Bool = true, reopen: Bool = true, failing: String? = nil) async throws {
            steps = []
            func step(_ name: String) throws { steps.append(name); if name == failing { throw Broken() } }
            try await Lifecycle.interrupt(running, reopen: reopen, stop: { try step("quit") }, start: { try step("open") }) {
                try step("work")
            }
        }
        try await run()
        #expect(steps == ["quit", "work", "open"])
        try await run(false)
        #expect(steps == ["work"])
        try await run(reopen: false)
        #expect(steps == ["quit", "work"])
        await #expect(throws: Broken.self) { try await run(reopen: false, failing: "work") }
        #expect(steps == ["quit", "work", "open"])
        await #expect(throws: Broken.self) { try await run(failing: "quit") }
        #expect(steps == ["quit", "open"])
        await #expect(throws: Lifecycle.RestartFailure.self) { try await run(failing: "open") }
    }

    @Test func downloadsMayStartWhileRunning() throws {
        let dir = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appending(path: UUID().uuidString)
        let install = ReleaseInstall(product: product, applications: dir, isRunning: { _ in true })
        try install.checkTarget(nil, whileRunning: true)
        #expect(throws: ReleaseError.running) { try install.checkTarget(nil) }
    }

    func response(_ name: String, checksum: String? = nil) -> Data {
        Data("""
        [{"tag_name":"v4.0","draft":true,"prerelease":false,"assets":[]},
         {"tag_name":"v3.0","draft":false,"prerelease":true,"assets":[]},
         {"tag_name":"v1.10.0","draft":false,"prerelease":false,"assets":[
          {"id":96,"name":"\(name)","digest":"sha256:\(checksum ?? digest)"}]}]
        """.utf8)
    }

    @Test func numericVersionsAndAssetSelection() throws {
        let release = try #require(try SuiteRelease.parse(response("Clipback-1.10.0-arm64.zip"), product: product))
        #expect(release.assetID == 96)
        #expect(release.isNewer(than: "1.9.9"))
        #expect(!release.isNewer(than: "1.10"))
        #expect(!release.isNewer(than: "1.11"))
        #expect(!release.isNewer(than: "unknown"))
        #expect(try SuiteRelease.parse(Data("[]".utf8), product: product) == nil)
        for bad in ["1..0", "v1", "-2", "1.3-beta", "1/2", "1.0.0.0.1"] {
            #expect(SuiteRelease.components(bad) == nil)
        }
    }

    @Test func rejectsWrongProductOrHash() {
        #expect(throws: ReleaseError.package) {
            try SuiteRelease.parse(response("Other-1.10.0-arm64.zip"), product: product)
        }
        #expect(throws: ReleaseError.package) {
            try SuiteRelease.parse(response("Clipback-1.10.0-arm64.zip", checksum: "bad"), product: product)
        }
    }

    @Test func existingFilesProtected() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.resolvingSymlinksInPath().appending(path: UUID().uuidString)
        let install = ReleaseInstall(product: product, applications: dir)
        try fm.createDirectory(at: install.target, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        #expect(throws: ReleaseError.changed) { try install.checkTarget(nil) }
        #expect(throws: ReleaseError.invalid) {
            try install.remove(.init(version: "1", signature: Data(), inode: 1))
        }
        #expect(fm.fileExists(atPath: install.target.path))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["BACKSTAGE_TEST_DOWNLOAD"] != nil))
    func isolatedGitHubInstall() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.resolvingSymlinksInPath().appending(path: UUID().uuidString)
        defer { try? fm.removeItem(at: dir) }
        let name = ProcessInfo.processInfo.environment["BACKSTAGE_TEST_DOWNLOAD"]
        let product = try #require(Product.catalog.first { $0.id == name })
        let release = try #require(try GitHubReleases.latest(product))
        let install = ReleaseInstall(product: product, applications: dir, isRunning: { _ in false })
        var previous: ReleaseInstall.Receipt?
        if let archive = ProcessInfo.processInfo.environment["BACKSTAGE_TEST_PREVIOUS_ZIP"] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            _ = try GitHubReleases.run("/usr/bin/tar", ["-xf", archive, "-C", dir.path])
            previous = try install.validate(install.target)
        }
        let receipt = try install.install(release, replacing: previous)
        #expect(receipt.version == release.version)
        #expect(try install.validate(install.target) == receipt)
        #expect(throws: ReleaseError.changed) { try install.install(release, replacing: receipt) }
        try install.remove(receipt) { try fm.moveItem(at: $0, to: dir.appending(path: "removed")) }
        #expect(!fm.fileExists(atPath: install.target.path))
    }

    @Test func installationSourceLabels() {
        let home = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications/Clipback.app")
        #expect(Installation(url: home, version: "1.0.1", build: "1").sourceLabel == tr("배포본"))
        #expect(Installation(url: URL(fileURLWithPath: "/Applications/Backstage/Clipback.app"), version: "1.0.1", build: "1").sourceLabel == tr("배포본"))
        #expect(Installation(url: URL(fileURLWithPath: "/Applications/Clipback.app"), version: "1.0.1", build: "1").sourceLabel == tr("시스템"))
        #expect(Installation(url: URL(fileURLWithPath: "/Volumes/MacExt/Projects/Clipback/dist/Clipback.app"), version: "1.0.1", build: "1").sourceLabel == tr("개발본"))
        #expect(Installation(url: URL(fileURLWithPath: "/Volumes/MacExt/Projects/Bayback/dist/Development/Bayback.app"), version: "1.1", build: "2").sourceLabel == tr("개발본"))
        let nestedDist = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications/test/dist/Clipback.app")
        #expect(Installation(url: nestedDist, version: "1.0.1", build: "1").sourceLabel == tr("개발본"))
        #expect(Installation(url: URL(fileURLWithPath: "/Volumes/dist/archive/Clipback.app"), version: "1.0.1", build: "1").sourceLabel == nil)
        #expect(Installation(url: URL(fileURLWithPath: "/tmp/Clipback.app"), version: "1.0.1", build: "1").sourceLabel == nil)
    }

    @Test func automaticUpdatesRunOnceADay() throws {
        let name = "AutoUpdateTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let now = Date()
        #expect(!AutoUpdate.due(in: defaults, at: now))
        defaults.set(true, forKey: AutoUpdate.enabledKey)
        #expect(AutoUpdate.due(in: defaults, at: now))
        for (age, due) in [(0.0, false), (86399, false), (86400, true), (-60, true)] {
            defaults.set(now.addingTimeInterval(-age), forKey: AutoUpdate.dateKey)
            #expect(AutoUpdate.due(in: defaults, at: now) == due)
        }
        defaults.set(false, forKey: AutoUpdate.enabledKey)
        #expect(!AutoUpdate.due(in: defaults, at: now))
    }

    @Test func locateGHFallsBackToAbsolutePathEntries() {
        let hit = GitHubReleases.locateGH(environment: ["PATH": "relative/bin:/custom/bin"], isExecutable: { $0 == "/custom/bin/gh" })
        #expect(hit == "/custom/bin/gh")
        let ignored = GitHubReleases.locateGH(environment: ["PATH": "relative/bin"], isExecutable: { $0 == "relative/bin/gh" })
        #expect(ignored == nil)
    }

    @Test func releaseRowStateDetectsUpdateEligibility() {
        let release = SuiteRelease(version: "1.2.0", assetID: 1, digest: digest)
        let older = ReleaseInstall.Receipt(version: "1.1.0", signature: Data(), inode: 1)
        let current = ReleaseInstall.Receipt(version: "1.2.0", signature: Data(), inode: 2)
        #expect(ReleaseRowState(release: release, receipt: older, occupied: true).canUpdate)
        #expect(!ReleaseRowState(release: release, receipt: current, occupied: true).canUpdate)
        #expect(!ReleaseRowState(release: release, receipt: nil, occupied: false).canUpdate)
    }
}
