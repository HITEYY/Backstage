import Testing
@testable import Backstage

struct LocalizationTests {
    @Test func languageSelection() {
        #expect(PortalStrings.preferred(["zh-Hant-US"]) == "zh-Hant")
        #expect(PortalStrings.preferred(["zh_TW"]) == "zh-Hant")
        #expect(PortalStrings.preferred(["zh-Hans-HK"]) == "zh-Hans")
        #expect(PortalStrings.preferred(["it", "fr-CA"]) == "fr")
        #expect(PortalStrings.preferred(["it"]) == "en")
    }

    @Test func allRowsHaveMatchingArguments() {
        #expect(PortalStrings.table.count == PortalStrings.rows.split(separator: "\n").count)
        for (key, values) in PortalStrings.table {
            #expect(values.count == PortalStrings.languages.count)
            for value in values {
                #expect(!value.isEmpty || key == "개")
                #expect(key.filter { $0 == "@" }.count == value.filter { $0 == "@" }.count)
            }
        }
    }

    @Test func everyLocaleHasPrimaryActions() {
        let actions = ["실행", "종료", "취소", "설치", "제거", "앱", "기록", "설정"]
        for language in PortalStrings.languages.dropFirst() {
            for key in actions {
                #expect(PortalStrings.text(key, language: language) != key)
            }
            #expect(PortalStrings.text("종료", language: language) != PortalStrings.text("제거", language: language))
        }
    }

    @Test func insertedTextIsNotInterpreted() {
        #expect(PortalStrings.text("@ 실행", language: "en", arguments: ["a@b"]) == "Launch a@b")
    }
}
