import BackUI
import SwiftUI
struct AppIcon: View {
    let entry: Entry
    let size: CGFloat
    @State private var icon: NSImage?
    var body: some View {
        Group {
            if let icon {
                Image(nsImage: icon).resizable()
            } else {
                Image(systemName: entry.status == .planned ? "macbook" : "app.dashed")
                    .font(.system(size: size * 0.53))
                    .foregroundStyle(.secondary)
                    .frame(width: size * 0.82, height: size * 0.82)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: size * 0.2))
            }
        }.frame(width: size, height: size).accessibilityHidden(true)
        .task(id: entry.installation) {
            icon = nil
            let url = entry.installation?.url
            let id = entry.id
            // Avoid synchronous Launch Services registration on the main thread.
            let data = await Task.detached(priority: .utility) { () -> Data? in
                if let url,
                   let bundle = Bundle(url: url),
                   let name = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
                   !name.contains("/"),
                   let file = bundle.url(forResource: name, withExtension: name.hasSuffix(".icns") ? nil : "icns"),
                   let installed = try? Data(contentsOf: file) {
                    return installed
                }
                if let fallback = Bundle.main.url(forResource: id, withExtension: "png", subdirectory: "AppIcons"),
                   let bundled = try? Data(contentsOf: fallback) {
                    return bundled
                }
                return await RemoteCatalog.fetchIcon(for: id)
            }.value
            if !Task.isCancelled, let data { icon = NSImage(data: data) }
        }
    }
}

struct RunningDot: View {
    var body: some View {
        Circle().fill(.green).frame(width: 7, height: 7).accessibilityHidden(true)
    }
}

struct SourceBadge: View {
    let label: String
    var body: some View {
        let tint: Color = label == tr("개발본") ? .orange : (label == tr("배포본") ? .accentColor : .secondary)
        BackBadge(label, tint: tint)
    }
}

struct StateLabel: View {
    let entry: Entry
    var pill = false

    var body: some View {
        if pill {
            BackStatusPill(tr(entry.status.rawValue), active: entry.status == .running)
        } else {
            HStack(spacing: 7) {
                if entry.status == .running { RunningDot() }
                else { Circle().stroke(.tertiary, lineWidth: 1.5).frame(width: 7, height: 7) }
                Text(tr(entry.status.rawValue)).foregroundStyle(.secondary)
            }
        }
    }
}

struct AppControl: View {
    let entry: Entry
    var wide = false
    @Environment(Portal.self) var portal
    var body: some View {
        if portal.busy.contains(entry.id) {
            HStack { ProgressView().controlSize(.small); Text(tr("처리 중")).font(.caption) }
        } else if entry.legacy {
            Text(tr("구버전")).foregroundStyle(.secondary)
        } else if entry.status == .ready {
            Button { portal.perform(entry) } label: { label(tr("실행")) }.buttonStyle(.borderedProminent).frame(minWidth: 62)
                .accessibilityLabel(tr("@ 실행", entry.id))
        } else if entry.status == .running {
            Button { portal.request(.stop, entry: entry) } label: { label(tr("종료")) }
                .disabled(!entry.canStop).accessibilityLabel(tr("@ 종료", entry.id))
        } else {
            Text("—").foregroundStyle(.tertiary).accessibilityHidden(true)
        }
    }

    private func label(_ text: String) -> some View { Text(text).frame(maxWidth: wide ? .infinity : nil) }
}
