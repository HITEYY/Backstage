import BackUI
import SwiftUI

struct AppsView: View {
    let sections: AppSections
    @Binding var filter: AppFilter
    let open: (String) -> Void
    var focus: FocusState<PortalFocus?>.Binding
    var spokenFocus: AccessibilityFocusState<PortalFocus?>.Binding
    @AppStorage("BackstageAppLayout") private var layout = AppLayout.cards
    @Environment(Portal.self) private var portal
    @Environment(ReleaseBoard.self) private var board

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            controls
            if !board.message.isEmpty { Text(board.message).font(.callout).textSelection(.enabled) }
            if let failure = board.failures.min(by: { $0.key < $1.key }) {
                Label("앱 \(board.failures.count)개의 업데이트를 확인하지 못했습니다. \(failure.value)", systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
            }
            if sections.ids.isEmpty {
                ContentUnavailableView(filter == .updates ? "업데이트할 앱이 없습니다" : "일치하는 앱이 없습니다",
                                       systemImage: filter == .updates ? "checkmark.circle" : "magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            section("설치됨", sections.present)
            section("미설치", sections.absent)
            HStack {
                Text("Backstage " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"))
                Spacer()
                if Updates.configured { Button("Backstage 업데이트 확인…", action: Updates.check) }
                else { Text("로컬 빌드") }
            }.font(.callout).foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { filterPicker; Spacer(minLength: 16); actions }
            VStack(alignment: .leading, spacing: 10) { filterPicker; HStack(spacing: 8) { actions } }
        }
    }

    private func title(_ item: AppFilter) -> String {
        "\(item.rawValue) \(portal.entries.filter { item.includes($0, updatable: board.updatable) }.count)"
    }

    private var filterPicker: some View {
        Picker("상태", selection: $filter) {
            ForEach(AppFilter.allCases, id: \.self) { Text(title($0)).tag($0) }
        }.pickerStyle(.segmented).labelsHidden().fixedSize()
            .focused(focus, equals: .filter)
            .accessibilityFocused(spokenFocus, equals: .filter)
    }

    @ViewBuilder private var actions: some View {
        SuiteButtons()
        let count = board.targets(portal.entries, busy: portal.busy).count
        if count > 0 || board.batchRunning {
            Button(board.batchRunning ? "업데이트 중…" : "모두 업데이트…") { board.confirmBatch = true }
                .tint(.accentColor).disabled(board.batchRunning)
        }
        Button {
            Task { await portal.refresh(); await board.check(portal.entries.map(\.product)) }
        } label: {
            if board.checking { ProgressView().controlSize(.small) }
            else { Image(systemName: "arrow.clockwise") }
        }
        .disabled(board.checking || board.batchRunning)
        .help("새로고침 및 업데이트 확인").accessibilityLabel("새로고침 및 업데이트 확인")
        Picker("보기", selection: $layout) {
            ForEach(AppLayout.allCases, id: \.self) {
                Image(systemName: $0.symbol).accessibilityLabel($0.rawValue).tag($0)
            }
        }.pickerStyle(.segmented).labelsHidden().fixedSize().help("카드 또는 목록으로 보기")
    }

    @ViewBuilder private func section(_ title: String, _ entries: [Entry]) -> some View {
        if !entries.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title).font(.title3.bold())
                Text("\(entries.count)개").foregroundStyle(.secondary)
            }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            if layout == .cards {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14)], spacing: 14) {
                    ForEach(entries) { card($0) }
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(entries) { entry in
                        row(entry)
                        if entry.id != entries.last?.id { Divider().padding(.leading, 48) }
                    }
                }.padding(.horizontal, 16).panel()
            }
        }
    }

    private func detailButton(_ entry: Entry, @ViewBuilder label: () -> some View) -> some View {
        Button { open(entry.id) } label: { label().contentShape(Rectangle()) }
            .buttonStyle(.plain).help("\(entry.id) 상세 보기")
            .accessibilityLabel("\(entry.id), \(entry.product.category), \(entry.spokenStatus), 상세 보기")
            .focused(focus, equals: .detail(entry.id))
            .accessibilityFocused(spokenFocus, equals: .detail(entry.id))
    }

    private func card(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            detailButton(entry) {
                HStack(spacing: 12) {
                    AppIcon(entry: entry, size: 60)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(entry.id).font(.headline)
                            if let label = entry.installation?.sourceLabel { SourceBadge(label: label) }
                        }.padding(.trailing, 28)
                        Text(entry.product.category).foregroundStyle(.secondary).lineLimit(1)
                        HStack {
                            StateLabel(entry: entry)
                            Spacer(minLength: 4)
                            if entry.status == .running { ResourceLabel(entry: entry, style: .inline) }
                            else if let version = entry.installation?.version { Text("버전 \(version)").foregroundStyle(.secondary) }
                        }.font(.caption).lineLimit(1)
                    }
                }
            }
            HStack(spacing: 8) {
                if entry.status == .running || entry.status == .ready {
                    AppControl(entry: entry, wide: true).frame(maxWidth: .infinity)
                        .focused(focus, equals: .action(entry.id))
                        .accessibilityFocused(spokenFocus, equals: .action(entry.id))
                }
                releaseButton(entry, wide: true)
            }.controlSize(.large).frame(minHeight: 28)
        }
        .padding(14).panel()
        .overlay(alignment: .topTrailing) { AppMenu(entry: entry, open: open).padding(10) }
    }

    private func row(_ entry: Entry) -> some View {
        HStack(spacing: 12) {
            detailButton(entry) {
                HStack(spacing: 12) {
                    AppIcon(entry: entry, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(entry.id).font(.headline)
                            if let label = entry.installation?.sourceLabel { SourceBadge(label: label) }
                        }
                        Text(entry.product.category).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    ResourceLabel(entry: entry, style: .stacked)
                    Text(entry.installation?.version ?? "—").monospacedDigit().foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)
                    StateLabel(entry: entry).frame(width: 84, alignment: .leading)
                }
            }
            releaseButton(entry, wide: false)
            if entry.status == .running || entry.status == .ready {
                AppControl(entry: entry).frame(width: 76)
                    .focused(focus, equals: .action(entry.id))
                    .accessibilityFocused(spokenFocus, equals: .action(entry.id))
            }
            AppMenu(entry: entry, open: open)
        }.padding(.vertical, 9)
    }

    // Updates always get a button. A first install does only when the app is missing; otherwise it is in the menu.
    @ViewBuilder private func releaseButton(_ entry: Entry, wide: Bool) -> some View {
        if !portal.busy.contains(entry.id), let action = board.download(for: entry.product),
           case .download(let release, let old) = action, old != nil || entry.status == .missing {
            Button { board.request = ReleaseRequest(product: entry.product, action: action) } label: {
                Text(old == nil ? "설치…" : wide ? "\(release.version)로 업데이트…" : "업데이트…")
                    .frame(maxWidth: wide ? .infinity : nil).lineLimit(1)
            }
            .tint(.accentColor).disabled(board.batchRunning)
            .accessibilityLabel("\(entry.id) \(release.version) \(action.label)")
        }
    }
}

struct AppMenu: View {
    let entry: Entry
    let open: (String) -> Void
    @Environment(Portal.self) private var portal
    @Environment(ReleaseBoard.self) private var board

    var body: some View {
        Menu {
            Button("상세 보기") { open(entry.id) }
            if entry.canStop && !portal.busy.contains(entry.id) {
                Button("재시작…") { portal.request(.restart, entry: entry) }
            }
            if let install = entry.installation {
                Button("Finder에서 보기") { NSWorkspace.shared.activateFileViewerSelecting([install.url]) }
            }
            if let url = URL(string: "https://github.com/stormixus/\(entry.id)/releases") {
                Link("GitHub 릴리스 열기", destination: url)
            }
            Divider()
            Group {
                if let action = board.download(for: entry.product) {
                    Button("배포본 \(action.label)…") { board.request = ReleaseRequest(product: entry.product, action: action) }
                }
                if let receipt = board.states[entry.id]?.receipt {
                    Button("배포본 제거…", role: .destructive) {
                        board.request = ReleaseRequest(product: entry.product, action: .remove(receipt))
                    }
                }
            }.disabled(board.batchRunning || portal.busy.contains(entry.id))
        } label: { Image(systemName: "ellipsis") }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help("\(entry.id) 추가 작업").accessibilityLabel("\(entry.id) 추가 작업")
    }
}
