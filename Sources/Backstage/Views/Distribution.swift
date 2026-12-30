import SwiftUI
import Sparkle
import BackUpdater
import BackUI

@MainActor
enum Updates {
    static let configured = Validation.feed(Bundle.main.infoDictionary ?? [:]) != nil
    static let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)

    // Scheduled checks run only after the updater starts. Starting it again does nothing.
    static func start() {
        guard configured else { return }
        controller.startUpdater()
    }

    static func check() {
        guard configured else { return }
        start()
        controller.checkForUpdates(nil)
    }
}

struct UpdateSettings: View {
    // Sparkle owns these values. Its update window can change them too, so read them back.
    @State private var checks = false
    @State private var installs = false
    @State private var lastCheck: Date?

    private func read() {
        guard Updates.configured else { return }
        let updater = Updates.controller.updater
        checks = updater.automaticallyChecksForUpdates
        installs = updater.automaticallyDownloadsUpdates
        lastCheck = updater.lastUpdateCheckDate
    }

    var body: some View {
        Section(tr("Backstage 업데이트")) {
            if Updates.configured {
                Toggle(tr("자동으로 업데이트 확인"), isOn: Binding(get: { checks }, set: { value in
                    Updates.controller.updater.automaticallyChecksForUpdates = value
                    read()
                }))
                Toggle(tr("자동으로 내려받아 설치"), isOn: Binding(get: { installs }, set: { value in
                    Updates.controller.updater.automaticallyDownloadsUpdates = value
                    read()
                })).disabled(!checks)
                LabeledContent(tr("마지막 업데이트 확인"), value: lastCheck?.formatted(date: .abbreviated, time: .shortened)
                    ?? tr("아직 확인되지 않음"))
                Button(tr("Backstage 업데이트 확인…"), action: Updates.check)
                Text(tr("하루에 한 번 확인합니다. 자동 설치를 켜면 새 버전을 미리 내려받고 Backstage를 종료할 때 설치합니다."))
                    .foregroundStyle(.secondary)
            } else {
                Text(tr("로컬 빌드에서는 자동 업데이트를 사용할 수 없습니다.")).foregroundStyle(.secondary)
            }
        }
        .onAppear(perform: read)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in read() }
    }
}

struct AppUpdateSettings: View {
    let portal: Portal
    let board: ReleaseBoard
    @AppStorage(AutoUpdate.enabledKey) private var enabled = false
    @AppStorage(AutoUpdate.runningKey) private var running = false

    var body: some View {
        Section(tr("앱 자동 업데이트")) {
            Toggle(tr("Back 앱 자동 업데이트"), isOn: $enabled)
            Toggle(tr("실행 중인 앱도 종료 후 업데이트"), isOn: $running).disabled(!enabled)
            Text(tr("하루에 한 번, Backstage에서 설치한 배포본만 업데이트합니다. 결과는 기록 탭에 남습니다."))
                .foregroundStyle(.secondary)
            Text(tr("실행 중인 앱은 확인창 없이 종료한 뒤 다시 엽니다. 녹화나 파일 복사 같은 작업이 중단될 수 있습니다."))
                .foregroundStyle(.secondary)
        }
        .onChange(of: enabled) {
            if enabled { Task { await board.updateAutomatically(in: portal, force: true) } }
        }
    }
}

struct ReleaseRowState: Equatable {
    var release: SuiteRelease?
    var receipt: ReleaseInstall.Receipt?
    var occupied = false

    var canUpdate: Bool {
        guard let release, let receipt else { return false }
        return release.isNewer(than: receipt.version)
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
            Label(tr("사용자 응용 프로그램"), systemImage: "shippingbox").font(.headline)
            Text(copy.target.path).textSelection(.enabled)
            if occupied && saved == nil {
                Text(tr("기존 사본은 Backstage에서 변경하지 않습니다."))
            } else {
                Button(occupied ? tr("설치 사본 제거…") : tr("dist 사본 설치…")) { confirm = true }
                    .disabled(portal.busy.contains(copy.product.id))
            }
            if !message.isEmpty { Text(message) }
            Text(tr("원본 dist가 실행 우선입니다. 임시 서명 검사는 개발자 신원을 보장하지 않습니다.")).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(20).panel()
        .onAppear(perform: read)
        .alert(occupied ? tr("설치 사본을 휴지통으로 옮길까요?") : tr("로컬 빌드를 복사할까요?"), isPresented: $confirm) {
            if occupied, let saved {
                Button(tr("휴지통으로 이동"), role: .destructive) { perform(removing: saved) }
            } else if !occupied { Button(tr("설치")) { perform(removing: nil) } }
            Button(tr("취소"), role: .cancel) {}
        } message: {
            Text(tr("@\n@\n대상  @", copy.product.bundleID ?? "", occupied ? tr("앱 데이터와 원본은 유지됩니다.") : copy.source.path, copy.target.path))
        }
    }

    func perform(removing receipt: ManagedCopy.Receipt?) {
        let manager = copy
        guard portal.busy.insert(manager.product.id).inserted else { return }
        message = tr("경로와 서명을 확인하는 중…")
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
                    message = tr("설치 사본을 휴지통으로 옮겼습니다.")
                } else {
                    let installed = try await Task.detached { try manager.install() }.value
                    UserDefaults.standard.set(try JSONEncoder().encode(installed), forKey: manager.receiptKey)
                    message = tr("설치했습니다.")
                }
                await portal.refresh()
            } catch { message = error.localizedDescription }
        }
    }
}
