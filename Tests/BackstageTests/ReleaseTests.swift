import Foundation
import Testing
@testable import Backstage

struct ReleaseTests {
    let product = Product.catalog[0]
    let digest = String(repeating: "a", count: 64)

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
}
