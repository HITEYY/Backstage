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
