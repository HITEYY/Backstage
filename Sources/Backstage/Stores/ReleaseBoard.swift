import Foundation
import Observation

enum ReleaseAction {
    case download(SuiteRelease, ReleaseInstall.Receipt?)
    case remove(ReleaseInstall.Receipt)

    var label: String {
        switch self {
        case .download(_, nil): tr("설치")
        case .download: tr("업데이트")
        case .remove: tr("제거")
        }
    }
    var detail: String {
        switch self {
        case .download(let release, _): tr("GitHub에서 @ 버전을 내려받고 서명과 공증을 확인합니다.", release.version)
        case .remove: tr("배포본만 휴지통으로 옮깁니다. 앱 데이터와 개발 빌드는 유지됩니다.")
        }
    }
    var destructive: Bool { if case .remove = self { true } else { false } }
}

struct ReleaseRequest {
    let product: Product
    let action: ReleaseAction
}

@MainActor @Observable
final class ReleaseBoard {
    struct Target {
        let product: Product
        let release: SuiteRelease
        let receipt: ReleaseInstall.Receipt
    }

    private(set) var states: [String: ReleaseRowState] = [:]
    private(set) var failures: [String: String] = [:]
    private(set) var checking = false
    private(set) var batchRunning = false
    private(set) var message = ""
    var request: ReleaseRequest?
    var confirmBatch = false
    private var checkID = 0

    var updatable: Set<String> { Set(states.filter(\.value.canUpdate).keys) }

    func targets(_ entries: [Entry], busy: Set<String>) -> [Target] {
        entries.compactMap { entry in
            guard !busy.contains(entry.id), let state = states[entry.id], state.canUpdate,
                  let release = state.release, let receipt = state.receipt else { return nil }
            return Target(product: entry.product, release: release, receipt: receipt)
        }
    }

    // A release can be installed only where no copy exists, and can replace only a copy we manage.
    func download(for product: Product) -> ReleaseAction? {
        guard let state = states[product.id], let release = state.release,
              !state.occupied || state.canUpdate else { return nil }
        return .download(release, state.receipt)
    }

    func check(_ products: [Product]) async {
        guard !batchRunning else { return }
        checkID += 1
        let current = checkID
        checking = true
        message = ""
        failures = [:]
        for product in products { readReceipt(product) }
        await withTaskGroup(of: (Product, Result<SuiteRelease?, any Error>).self) { group in
            for product in products {
                group.addTask {
                    let lookup = Task.detached { try GitHubReleases.latest(product) }
                    return (product, await lookup.result)
                }
            }
            for await (product, result) in group {
                guard current == checkID, !Task.isCancelled else { continue }
                switch result {
                case .success(let release): states[product.id, default: ReleaseRowState()].release = release
                case .failure(let error):
                    states[product.id]?.release = nil
                    failures[product.id] = error.localizedDescription
                }
            }
        }
        if current == checkID { checking = false }
    }

    private func readReceipt(_ product: Product) {
        let manager = ReleaseInstall(product: product)
        let occupied = FileManager.default.fileExists(atPath: manager.target.path)
        var state = states[product.id] ?? ReleaseRowState()
        state.occupied = occupied
        state.receipt = occupied ? UserDefaults.standard.data(forKey: manager.key).flatMap {
            try? JSONDecoder().decode(ReleaseInstall.Receipt.self, from: $0)
        } : nil
        states[product.id] = state
    }

    func perform(_ request: ReleaseRequest, in portal: Portal) {
        let copy = ReleaseInstall(product: request.product)
        let id = request.product.id, label = request.action.label
        guard !batchRunning, portal.busy.insert(id).inserted else { return }
        message = tr("@ @ 중…", id, label)
        Task {
            defer { portal.busy.remove(id); readReceipt(request.product) }
            do {
                switch request.action {
                case .download(let release, let old):
                    try await install(release, replacing: old, with: copy)
                case .remove(let old):
                    try await Lifecycle.whileQuit(copy.product, prefer: copy.target, reopen: false) {
                        try await Task.detached { try copy.remove(old) }.value
                        UserDefaults.standard.removeObject(forKey: copy.key)
                    }
                }
                message = tr("@ @ 완료", id, label)
                await portal.refresh()
            } catch let error as Lifecycle.RestartFailure {
                message = tr("@ @ 완료 · @", id, label, error.localizedDescription)
                portal.problem = message
                await portal.refresh()
            } catch {
                message = tr("@ @ 실패 · @", id, label, error.localizedDescription)
                portal.problem = message
            }
        }
    }

    // The app keeps running during the download and quits only for the swap.
    private func install(_ release: SuiteRelease, replacing old: ReleaseInstall.Receipt?,
                         with copy: ReleaseInstall) async throws {
        let staged = try await Task.detached { try copy.stage(release, replacing: old) }.value
        defer { Task.detached { copy.discard(staged) } }
        try await Lifecycle.whileQuit(copy.product, prefer: copy.target, reopen: true) {
            let saved = try await Task.detached { try copy.swap(staged, replacing: old) }.value
            UserDefaults.standard.set(try JSONEncoder().encode(saved), forKey: copy.key)
            states[copy.product.id] = ReleaseRowState(release: release, receipt: saved, occupied: true)
        }
    }

    func runBatch(_ targets: [Target], in portal: Portal) {
        guard !batchRunning, !targets.isEmpty else { return }
        batchRunning = true
        message = tr("일괄 업데이트 준비 중…")
        Task {
            defer { batchRunning = false }
            var done = 0
            var failed: [String] = []
            var unopened: [String] = []
            for (index, target) in targets.enumerated() {
                let id = target.product.id
                let copy = ReleaseInstall(product: target.product)
                guard portal.busy.insert(id).inserted else {
                    failed.append(tr("@: 다른 작업 진행 중", id))
                    continue
                }
                defer { portal.busy.remove(id) }
                do {
                    message = tr("(@/@) @ @ 업데이트 중…", index + 1, targets.count, id, target.release.version)
                    try await install(target.release, replacing: target.receipt, with: copy)
                    done += 1
                } catch let error as Lifecycle.RestartFailure {
                    done += 1
                    unopened.append("\(id): \(error.localizedDescription)")
                } catch {
                    failed.append(tr("@: 업데이트 실패 (@)", id, error.localizedDescription))
                }
            }
            await portal.refresh()
            let count = failed.isEmpty ? tr("일괄 업데이트 완료 (@개)", done) : tr("완료 @개 · 실패 @개", done, failed.count)
            message = ([count] + failed + unopened).joined(separator: "\n")
            if !failed.isEmpty || !unopened.isEmpty { portal.problem = message }
        }
    }
}
