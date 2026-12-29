import BackUI
import SwiftUI
import Combine

struct ContentView: View {
    @Bindable var portal: Portal
    @State private var board = ReleaseBoard()
    @State private var tab = PortalTab.apps
    @State private var detail: String?
    @State private var query = ""
    @State private var filter = AppFilter.all
    @Environment(\.scenePhase) private var phase

    @FocusState private var focus: PortalFocus?
    @AccessibilityFocusState(for: .voiceOver) private var spokenFocus: PortalFocus?

    private func focusSearch() {
        focus = .search
        if NSWorkspace.shared.isVoiceOverEnabled { spokenFocus = .search }
    }

    private var sections: AppSections {
        AppSections(portal.entries, query: query, filter: filter, updatable: board.updatable)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                switch tab {
                case .apps:
                    if let entry = portal.entries.first(where: { $0.id == detail }) {
                        Button(tr("모든 앱"), systemImage: "chevron.left") { detail = nil }
                            .buttonStyle(.link).keyboardShortcut("[").help(tr("모든 앱으로 돌아가기 (⌘[)"))
                        AppDetail(entry: entry)
                    } else {
                        AppsView(sections: sections, filter: $filter, open: { detail = $0 },
                                 focus: $focus, spokenFocus: $spokenFocus)
                    }
                case .groups: LaunchGroupsView()
                case .workflow: WorkflowView()
                case .activity: ActivityView()
                }
            }
            .frame(maxWidth: tab == .apps && detail == nil ? 1280 : 880)
            .padding(24).frame(maxWidth: .infinity)
        }
        .id("\(tab.rawValue)/\(detail ?? "")")
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if let progress = portal.progress { BatchBar(progress: progress) }
                FooterBar()
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Picker(tr("화면"), selection: $tab) {
                    ForEach(PortalTab.allCases, id: \.self) { Text(tr($0.rawValue)).tag($0) }
                }.pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            ToolbarItem(placement: .principal) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField(tr("앱 이름 또는 기능 검색"), text: $query).textFieldStyle(.plain)
                        .focused($focus, equals: .search)
                        .accessibilityFocused($spokenFocus, equals: .search)
                        .onSubmit { showResults() }
                    if !query.isEmpty {
                        Button(tr("검색어 지우기"), systemImage: "xmark.circle.fill") { query = "" }
                            .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                    } else {
                        BackSearchHint("⌘F")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .frame(minWidth: 200, idealWidth: 420, maxWidth: 420)
                .background(.background.secondary.opacity(0.6), in: RoundedRectangle(cornerRadius: BackStyle.controlRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: BackStyle.controlRadius, style: .continuous).stroke(.quaternary))
                .help(tr("앱 검색 (⌘F)"))
            }
            ToolbarItem(placement: .primaryAction) {
                SettingsLink { Label(tr("설정"), systemImage: "gearshape") }.help(tr("설정 (⌘,)"))
            }
        }
        .background {
            // Shortcuts that work on every tab.
            Group {
                Button(tr("앱 검색"), action: focusSearch).keyboardShortcut("f")
                Button(tr("새로고침")) { Task { await portal.refresh() } }.keyboardShortcut("r")
            }.opacity(0).accessibilityHidden(true)
        }
        .environment(portal)
        .environment(board)
        .onChange(of: tab) { detail = nil }
        .onChange(of: query) { if !query.isEmpty { showResults() } }
        .onChange(of: sections.ids) { before, after in
            guard tab == .apps, detail == nil, phase == .active, filter != .all,
                  portal.confirmation == nil, portal.problem == nil else { return }
            if let target = focus?.replacement(before: before, after: after) {
                focus = target
            }
            if let target = spokenFocus?.replacement(before: before, after: after) {
                spokenFocus = target
            }
        }
        .onAppear { portal.startMonitoring() }
        .task { await board.check(portal.entries.map(\.product)) }
        .task(id: phase) {
            guard phase != .background else { return }
            while !Task.isCancelled {
                await portal.sampleUsage()
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
            }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .active { Task { await portal.refresh() } }
        }
        .alert(tr("앱 관리"), isPresented: Binding(get: { portal.problem != nil }, set: { if !$0 { portal.problem = nil } })) {
            Button(tr("확인")) { portal.problem = nil }
        } message: { Text(portal.problem ?? "") }
        .alert("\(portal.confirmation?.title ?? "") · \(tr(portal.confirmation?.action.rawValue ?? ""))", isPresented: Binding(
            get: { portal.confirmation != nil }, set: { if !$0 { portal.confirmation = nil } }
        ), presenting: portal.confirmation) { plan in
            Button(tr("@개 @", plan.targets.count, tr(plan.action.rawValue)), role: plan.action == .start ? nil : .destructive) { portal.run(plan) }
            Button(tr("취소"), role: .cancel) {}
        } message: { plan in Text(plan.preview) }
        .modifier(ReleaseAlerts(board: board, portal: portal))
    }

    private func showResults() {
        tab = .apps
        detail = nil
    }
}

private struct ReleaseAlerts: ViewModifier {
    @Bindable var board: ReleaseBoard
    let portal: Portal

    func body(content: Content) -> some View {
        let targets = board.targets(portal.entries, busy: portal.busy)
        content
            .alert("\(board.request?.product.id ?? "") \(board.request?.action.label ?? "")", isPresented: Binding(
                get: { board.request != nil }, set: { if !$0 { board.request = nil } }
            ), presenting: board.request) { request in
                let isRunning = !Lifecycle.running(request.product).isEmpty
                Button(isRunning && request.action.destructive ? tr("종료 후 @", request.action.label) : request.action.label, role: request.action.destructive ? .destructive : nil) {
                    board.perform(request, in: portal)
                }
                Button(tr("취소"), role: .cancel) {}
            } message: { request in
                let isRunning = !Lifecycle.running(request.product).isEmpty
                let note = !isRunning ? "" : request.action.destructive
                    ? tr("실행 중인 앱에 종료를 요청한 뒤 제거합니다.")
                    : tr("내려받기와 확인이 끝나면 실행 중인 앱을 잠시 종료하고, 교체한 뒤 다시 실행합니다.")
                Text([request.action.detail, ReleaseInstall(product: request.product).target.path, note]
                    .filter { !$0.isEmpty }.joined(separator: "\n"))
            }
            .alert(tr("일괄 업데이트"), isPresented: $board.confirmBatch) {
                Button(tr("@개 업데이트", targets.count)) { board.runBatch(targets, in: portal) }
                Button(tr("취소"), role: .cancel) {}
            } message: {
                let list = targets.map { "\($0.product.id) \($0.receipt.version) → \($0.release.version)" }.joined(separator: "\n")
                Text(tr("관리 중인 배포본만 순서대로 업데이트합니다.\n@\n\n실행 중인 앱은 교체할 때만 잠시 종료하고 다시 실행합니다.", list))
            }
    }
}

private struct FooterBar: View {
    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    var body: some View {
        BackFooterBar {
            Text("Backstage \(version)").monospacedDigit()
        } trailing: {
            if Updates.configured {
                Button(tr("Backstage 업데이트 확인…"), action: Updates.check)
                    .buttonStyle(.link)
            } else {
                Text(tr("로컬 빌드"))
            }
        }
    }
}
