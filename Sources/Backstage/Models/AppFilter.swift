enum PortalTab: String, CaseIterable {
    case apps = "앱", groups = "묶음", workflow = "연동", activity = "기록"
}

enum AppLayout: String, CaseIterable {
    case cards = "카드", list = "목록"
    var symbol: String { self == .cards ? "square.grid.2x2" : "list.bullet" }
}

enum AppFilter: String, CaseIterable {
    case all = "전체", running = "실행 중", updates = "업데이트"

    func includes(_ entry: Entry, updatable: Set<String>) -> Bool {
        switch self {
        case .all: true
        case .running: entry.status == .running
        case .updates: updatable.contains(entry.id)
        }
    }
}

struct AppSections: Equatable {
    let present: [Entry]
    let absent: [Entry]
    // Display order, which focus recovery follows.
    var ids: [String] { (present + absent).map(\.id) }

    init(_ entries: [Entry], query: String = "", filter: AppFilter = .all, updatable: Set<String> = []) {
        let shown = entries.filter { filter.includes($0, updatable: updatable) && $0.matches(query) }
        present = shown.filter { $0.status == .running || $0.status == .ready }
        absent = shown.filter { $0.status == .missing || $0.status == .planned }
    }
}
