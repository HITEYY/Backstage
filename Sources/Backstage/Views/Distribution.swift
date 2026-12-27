import SwiftUI
import Sparkle
import BackUpdater
import BackUI

@MainActor
enum Updates {
    static let configured = Validation.feed(Bundle.main.infoDictionary ?? [:]) != nil
    static let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
    static var started = false
    static func check() {
        guard configured else { return }
        if !started {
            controller.startUpdater()
            started = true
        }
        controller.checkForUpdates(nil)
    }
}

struct Releases: View {
    let entries: [Entry]
    @State private var refreshID = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("앱 업데이트").font(.largeTitle.bold())
                Spacer()
                Button("릴리스 확인", systemImage: "arrow.clockwise") { refreshID += 1 }
            }
            Text("로그인된 GitHub CLI로 비공개 릴리스를 확인합니다. 배포본은 ~/Applications에 설치하며, 프로젝트에서 실행한 Backstage는 개발 빌드를 먼저 엽니다.")
                .foregroundStyle(.secondary)
            ForEach(entries) { entry in
                Divider()
                ReleaseRow(entry: entry, refreshID: refreshID)
            }
        }.padding(22).panel()
        HStack {
            Text("Backstage " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"))
                .font(.headline)
            Spacer()
            if Updates.configured {
                Button("Backstage 업데이트 확인…", action: Updates.check)
            } else {
                Text("로컬 빌드").foregroundStyle(.secondary)
            }
        }.padding(20).panel()
    }
}

private struct ReleaseRow: View {
    let entry: Entry
    let refreshID: Int
    @Environment(Portal.self) private var portal
    @State private var release: SuiteRelease?
    @State private var receipt: ReleaseInstall.Receipt?
    @State private var status = "확인 중…"
    @State private var occupied = false
    @State private var action: Action?
    @State private var result = ""
    private var manager: ReleaseInstall { ReleaseInstall(product: entry.product) }
    private var busy: Bool { portal.busy.contains(entry.id) }

    private enum Action: Identifiable {
        case download(SuiteRelease, ReleaseInstall.Receipt?)
        case remove(ReleaseInstall.Receipt)
        var id: String { label }
        var label: String {
            switch self {
            case .download(_, nil): "설치"
            case .download: "업데이트"
            case .remove: "제거"
            }
        }
        var detail: String {
            switch self {
            case .download(let release, _): "GitHub에서 \(release.version) 버전을 내려받고 서명과 공증을 확인합니다."
            case .remove: "배포본만 휴지통으로 옮깁니다. 앱 데이터와 개발 빌드는 유지됩니다."
            }
        }
    }

    private func readReceipt() {
        occupied = FileManager.default.fileExists(atPath: manager.target.path)
        receipt = occupied ? UserDefaults.standard.data(forKey: manager.key).flatMap {
            try? JSONDecoder().decode(ReleaseInstall.Receipt.self, from: $0)
        } : nil
    }

    private var summary: String {
        if let receipt { return "설치 \(receipt.version) · " + status }
        if occupied { return "기존 사본 보호 중 · " + status }
        if let current = entry.installation { return "로컬 \(current.version) · " + status }
        if entry.status == .running { return "실행 중 · " + status }
        return "미설치 · " + status
    }

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(entry: entry, size: 38)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(entry.id).font(.headline)
                    if let url = URL(string: "https://github.com/stormixus/\(entry.id)/releases") {
                        Link(destination: url) { Image(systemName: "arrow.up.right.square") }
                            .accessibilityLabel("\(entry.id) GitHub 릴리스")
                    }
                }
                Text(summary).font(.callout).foregroundStyle(.secondary)
                if !result.isEmpty { Text(result).font(.caption).textSelection(.enabled) }
            }
            Spacer()
            if busy { ProgressView().controlSize(.small) }
            else {
                if let release, !occupied || receipt.map({ release.isNewer(than: $0.version) }) == true {
                    Button(receipt == nil ? "설치…" : "업데이트…") { action = .download(release, receipt) }
                        .buttonStyle(.borderedProminent)
                }
                if let receipt {
                    Button("제거…", role: .destructive) { action = .remove(receipt) }
                } else if occupied {
                    Button("Finder") { NSWorkspace.shared.activateFileViewerSelecting([manager.target]) }
                }
            }
        }
        .task(id: refreshID) {
            readReceipt()
            release = nil
            status = "확인 중…"
            let product = entry.product
            do {
                let latest = try await Task.detached { try GitHubReleases.latest(product) }.value
                guard !Task.isCancelled else { return }
                release = latest
                status = latest.map { "최신 " + $0.version } ?? "정식 릴리스 없음"
            } catch {
                if !Task.isCancelled { status = error.localizedDescription }
            }
        }
        .alert("\(entry.id) \(action?.label ?? "")", isPresented: Binding(
            get: { action != nil }, set: { if !$0 { action = nil } }
        ), presenting: action) { selected in
            Button(selected.label, role: selected.label == "제거" ? .destructive : nil) { perform(selected) }
            Button("취소", role: .cancel) {}
        } message: { selected in
            Text("\(selected.detail)\n\(manager.target.path)\n작업 전에 실행 중인 사본을 모두 종료하세요.")
        }
    }

    private func perform(_ selected: Action) {
        let copy = manager
        guard portal.busy.insert(copy.product.id).inserted else { return }
        result = selected.label + " 중…"
        Task {
            defer { portal.busy.remove(copy.product.id); readReceipt() }
            do {
                switch selected {
                case .download(let release, let old):
                    let saved = try await Task.detached { try copy.install(release, replacing: old) }.value
                    UserDefaults.standard.set(try JSONEncoder().encode(saved), forKey: copy.key)
                case .remove(let old):
                    try await Task.detached { try copy.remove(old) }.value
                    UserDefaults.standard.removeObject(forKey: copy.key)
                }
                result = selected.label + " 완료"
                await portal.refresh()
            } catch {
                result = error.localizedDescription
                portal.problem = copy.product.id + " · " + error.localizedDescription
            }
        }
    }
}

struct InstallationCard: View {
    let copy: ManagedCopy
    @Environment(Portal.self) private var portal
    @State private var saved: ManagedCopy.Receipt?
    @State private var occupied = false
    @State private var confirm = false
    @State private var message = ""

    private func read() {
        occupied = FileManager.default.fileExists(atPath: copy.target.path)
        saved = UserDefaults.standard.data(forKey: copy.receiptKey).flatMap { try? JSONDecoder().decode(ManagedCopy.Receipt.self, from: $0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("사용자 응용 프로그램", systemImage: "shippingbox").font(.headline)
            Text(copy.target.path).textSelection(.enabled)
            if occupied && saved == nil {
                Text("기존 사본은 Backstage에서 변경하지 않습니다.")
            } else {
                Button(occupied ? "설치 사본 제거…" : "dist 사본 설치…") { confirm = true }
                    .disabled(portal.busy.contains(copy.product.id))
            }
            if !message.isEmpty { Text(message) }
            Text("원본 dist가 실행 우선입니다. 임시 서명 검사는 개발자 신원을 보장하지 않습니다.").foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(20).panel()
        .onAppear(perform: read)
        .alert(occupied ? "설치 사본을 휴지통으로 옮길까요?" : "로컬 빌드를 복사할까요?", isPresented: $confirm) {
            if occupied, let saved {
                Button("휴지통으로 이동", role: .destructive) { perform(removing: saved) }
            } else if !occupied { Button("설치") { perform(removing: nil) } }
            Button("취소", role: .cancel) {}
        } message: {
            Text("\(copy.product.bundleID ?? "")\n\(occupied ? "앱 데이터와 원본은 유지됩니다." : copy.source.path)\n대상  \(copy.target.path)")
        }
    }

    func perform(removing receipt: ManagedCopy.Receipt?) {
        let manager = copy
        guard portal.busy.insert(manager.product.id).inserted else { return }
        message = "경로와 서명을 확인하는 중…"
        Task {
            defer { portal.busy.remove(manager.product.id); read() }
            do {
                if let receipt {
                    try await Task.detached {
                        try manager.remove(receipt, running: {
                            guard let id = manager.product.bundleID else { return true }
                            return !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
                        }, trash: { url in try FileManager.default.trashItem(at: url, resultingItemURL: nil) })
                    }.value
                    UserDefaults.standard.removeObject(forKey: manager.receiptKey)
                    message = "설치 사본을 휴지통으로 옮겼습니다."
                } else {
                    let installed = try await Task.detached { try manager.install() }.value
                    UserDefaults.standard.set(try JSONEncoder().encode(installed), forKey: manager.receiptKey)
                    message = "설치했습니다."
                }
                await portal.refresh()
            } catch { message = error.localizedDescription }
        }
    }
}
