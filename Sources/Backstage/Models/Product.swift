import Foundation
import os

struct Product: Hashable, Identifiable, Sendable {
    let id: String
    let bundleID: String?
    private let categoryKey: String
    private let summaryKey: String
    private let localizedCategories: [String: String]?
    private let localizedSummaries: [String: String]?

    var category: String {
        localizedCategories?[PortalStrings.language] ?? tr(categoryKey)
    }

    var summary: String {
        localizedSummaries?[PortalStrings.language] ?? tr(summaryKey)
    }

    init(
        id: String,
        bundleID: String?,
        category: String,
        summary: String,
        localizedCategories: [String: String]? = nil,
        localizedSummaries: [String: String]? = nil
    ) {
        self.id = id
        self.bundleID = bundleID
        self.categoryKey = category
        self.summaryKey = summary
        self.localizedCategories = localizedCategories
        self.localizedSummaries = localizedSummaries
    }

    var searchTerms: [String] {
        [id, category, summary, categoryKey, summaryKey,
         localizedCategories?["en"] ?? PortalStrings.text(categoryKey, language: "en"),
         localizedSummaries?["en"] ?? PortalStrings.text(summaryKey, language: "en")]
    }

    static let builtInCatalog = [
        Product(id: "Clipback", bundleID: "com.clipback.local.mac", category: "클립보드", summary: "복사한 내용을 기록하고 이전 항목을 찾아 다시 붙여넣습니다."),
        Product(id: "Snapback", bundleID: "app.snapback.capture", category: "화면 캡처 · OCR", summary: "화면을 캡처하고 이미지에서 텍스트를 추출합니다."),
        Product(id: "Folderback", bundleID: "com.folderback.app", category: "Finder · 파일 관리", summary: "Finder와 파일 대화상자에서 자주 쓰는 폴더에 빠르게 접근합니다."),
        Product(id: "Tuckback", bundleID: "local.tuckback.Tuckback", category: "메뉴 막대", summary: "메뉴 막대 아이콘을 정리하고 필요한 항목만 표시합니다."),
        Product(id: "Notchback", bundleID: "app.notchback.desktop", category: "노치", summary: "노치 주변에서 파일을 임시 보관하고 위젯을 확인합니다."),
        Product(id: "Popback", bundleID: "app.popback.mac", category: "텍스트 선택", summary: "텍스트를 선택하면 바로 사용할 수 있는 작업 메뉴를 표시합니다."),
        Product(id: "Packback", bundleID: "local.packback.desktop", category: "파일 압축", summary: "파일과 폴더를 압축하고, 압축 파일의 내용을 확인한 뒤 풀 수 있습니다."),
        Product(id: "Bayback", bundleID: "com.bayback.desktop", category: "파일 관리", summary: "두 개의 패널에서 폴더를 탐색하고 파일을 복사하거나 이동합니다."),
        Product(id: "Widgetback", bundleID: "local.widgetback.Widgetback", category: "위젯", summary: "메뉴 막대에서 자주 쓰는 위젯을 열고 관리합니다."),
        Product(id: "Shotback", bundleID: "local.shotback.desktop", category: "화면 유지", summary: "화면과 시스템이 잠들지 않도록 타이머와 안전장치로 제어합니다."),
        Product(id: "Soundback", bundleID: "local.soundback.desktop", category: "오디오 제어", summary: "출력·입력 장치, 앱별 볼륨, 샘플레이트와 EQ를 메뉴 막대에서 제어합니다."),
        Product(id: "Flowback", bundleID: "local.flowback.desktop", category: "프로젝트", summary: "하던 프로젝트의 다음 할 일을 보고, 필요한 앱과 파일, 주소를 한 번에 엽니다."),
        Product(id: "MailBack", bundleID: "local.mailback.desktop", category: "메일", summary: "계정별 메일을 확인하고, AI 분류·요약과 선택한 메일의 읽기 전용 공유를 지원합니다."),
        Product(id: "Gridback", bundleID: "local.gridback.desktop", category: "창 정렬", summary: "단축키로 창을 2분할·4분할·3분할로 정렬하고 다른 디스플레이로 옮깁니다."),
        Product(id: "Speakback", bundleID: "local.speakback.desktop", category: "음성 받아쓰기", summary: "전역 단축키로 음성을 녹음해 온디바이스 또는 Whisper API로 텍스트 변환하고 붙여넣습니다.")
    ]

    private static let catalogStore = OSAllocatedUnfairLock(initialState: RemoteCatalog.loadCached(into: builtInCatalog))

    static var catalog: [Product] {
        catalogStore.withLock { $0 }
    }

    static func updateCatalog(_ products: [Product]) {
        catalogStore.withLock { $0 = products }
    }
}

struct Installation: Equatable, Sendable {
    let url: URL
    let version: String
    let build: String

    var sourceLabel: String? {
        let parents = url.standardizedFileURL.pathComponents.dropLast()
        if parents.last == "dist" { return tr("개발본") }
        if parents.count >= 2,
           ["Development", "local"].contains(parents.last ?? ""),
           parents.dropLast().last == "dist" {
            return tr("개발본")
        }
        let path = url.standardizedFileURL.path
        let homeApps = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications").standardizedFileURL.path
        if path.hasPrefix(homeApps + "/") { return tr("배포본") }
        if path.hasPrefix("/Applications/Backstage/") { return tr("배포본") }
        if path.hasPrefix("/Applications/") { return tr("시스템") }
        return nil
    }
}

enum Status: String, CaseIterable {
    case running = "실행 중", ready = "실행 가능", missing = "미설치", planned = "개발 중"
}

struct Entry: Identifiable, Equatable {
    let product: Product
    var installation: Installation?
    var pids: [Int32] = []
    var activeURL: URL?
    var legacy = false
    var id: String { product.id }
    var status: Status {
        if product.bundleID == nil { return .planned }
        if !pids.isEmpty { return .running }
        return installation == nil ? .missing : .ready
    }
}

extension Entry {
    // Every word must appear in the name, category or description.
    func matches(_ query: String) -> Bool {
        let text = product.searchTerms.joined(separator: " ")
        return query.split(whereSeparator: \.isWhitespace).allSatisfy { text.localizedStandardContains($0) }
    }

    var spokenStatus: String {
        status == .planned ? tr("개발 중, 아직 실행 가능한 빌드가 없습니다") : tr(status.rawValue)
    }

    static func changes(from previous: [Entry]?, to current: [Entry], excluding busy: Set<String>) -> [String] {
        guard let previous else { return [] }
        return current.compactMap { entry in
            guard !busy.contains(entry.id), let old = previous.first(where: { $0.id == entry.id }),
                  old.status != entry.status else { return nil }
            let status = old.status == .running && entry.status == .ready ? tr("종료됨") : entry.spokenStatus
            return "\(entry.id) \(status)"
        }
    }
}
