import AppKit
import BackUI
import Testing

@MainActor
struct BackUITests {
    @Test func menuTemplate() throws {
        let svg = #"<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><circle cx="16" cy="16" r="8"/></svg>"#
        let image = try #require(BackStyle.menuIcon(svg, name: "Example"))
        #expect(image.isTemplate)
        #expect(image.accessibilityDescription == "Example")
        #expect(image.size == NSSize(width: 18, height: 18))
    }

    @Test func permissionLabels() {
        #expect(BackStyle.permission("자동 붙여넣기", granted: false, actionable: true) == "자동 붙여넣기 허용…")
        #expect(BackStyle.permission("화면 기록 권한", granted: false) == "화면 기록 권한 필요")
        #expect(BackStyle.permission("화면 기록 권한", granted: true) == "화면 기록 권한 허용됨")
    }
}
