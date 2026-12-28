import Foundation
import Testing
@testable import Backstage

@Suite struct AppFilterTests {
    private func entry(_ index: Int, installed: Bool, running: Bool = false) -> Entry {
        let copy = Installation(url: URL(filePath: "/Applications/Sample.app"), version: "1.0.0", build: "1")
        return Entry(product: Product.catalog[index], installation: installed ? copy : nil, pids: running ? [42] : [])
    }

    @Test func missingAppsMoveToTheirOwnSection() {
        let entries = [entry(0, installed: false), entry(1, installed: true), entry(2, installed: false, running: true)]
        let sections = AppSections(entries)
        #expect(sections.present.map(\.id) == ["Snapback", "Folderback"])
        #expect(sections.absent.map(\.id) == ["Clipback"])
        #expect(sections.ids == ["Snapback", "Folderback", "Clipback"])
    }

    @Test func filtersCombineWithSearch() {
        let entries = [entry(0, installed: true, running: true), entry(1, installed: true), entry(2, installed: true, running: true)]
        #expect(AppSections(entries, filter: .running).ids == ["Clipback", "Folderback"])
        #expect(AppSections(entries, query: "Finder", filter: .running).ids == ["Folderback"])
        #expect(AppSections(entries, filter: .updates, updatable: ["Snapback"]).ids == ["Snapback"])
        #expect(AppSections(entries, filter: .updates).ids.isEmpty)
    }
}
