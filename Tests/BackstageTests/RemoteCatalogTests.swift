import Foundation
import Testing
@testable import Backstage

struct RemoteCatalogTests {
    @Test func parsesValidRemoteItemsAndSkipsInvalid() {
        let json = """
        {
          "version": "0.9.1",
          "apps": ["Clipback", "Futureback"],
          "items": [
            {
              "id": "Futureback",
              "bundleID": "local.futureback.desktop",
              "category": "미래",
              "summary": "새 원격 앱입니다.",
              "categories": {"ko": "미래", "en": "Future"},
              "summaries": {"ko": "새 원격 앱입니다.", "en": "A brand new remote app."}
            },
            {
              "id": "../bad",
              "bundleID": "local.bad",
              "category": "bad",
              "summary": "bad"
            },
            {
              "id": "Futureback",
              "bundleID": "local.dup",
              "category": "dup",
              "summary": "dup"
            }
          ]
        }
        """
        let parsed = RemoteCatalog.parse(Data(json.utf8))
        #expect(parsed?.count == 1)
        #expect(parsed?.first?.id == "Futureback")
        #expect(parsed?.first?.bundleID == "local.futureback.desktop")
    }

    @Test func mergesWithoutDroppingBuiltInApps() {
        let builtIn = [
            Product(id: "Clipback", bundleID: "com.clipback.local.mac", category: "클립보드", summary: "old"),
            Product(id: "Snapback", bundleID: "app.snapback.capture", category: "캡처", summary: "keep")
        ]
        let remote = [
            Product(id: "Clipback", bundleID: "com.clipback.local.mac", category: "클립보드", summary: "updated"),
            Product(id: "Futureback", bundleID: "local.futureback.desktop", category: "새 앱", summary: "added")
        ]
        let merged = RemoteCatalog.merged(builtIn: builtIn, remote: remote)
        #expect(merged.map(\.id) == ["Clipback", "Snapback", "Futureback"])
        #expect(merged[1].summary == "keep")
        #expect(merged[2].bundleID == "local.futureback.desktop")
    }
}
