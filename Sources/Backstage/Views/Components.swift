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
            guard let url = entry.installation?.url else { return }
            // Avoid synchronous Launch Services registration on the main thread.
            let data = await Task.detached(priority: .utility) { () -> Data? in
                guard let bundle = Bundle(url: url),
                      let name = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String,
                      !name.contains("/"),
                      let file = bundle.url(forResource: name, withExtension: name.hasSuffix(".icns") ? nil : "icns")
                else { return nil }
                return try? Data(contentsOf: file)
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
        let tint: Color = label == "개발본" ? .orange : (label == "배포본" ? .accentColor : .secondary)
        Text(label)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

struct StateLabel: View {
    let entry: Entry
    var pill = false

    var body: some View {
        let running = entry.status == .running
        let content = HStack(spacing: 5) {
            if running { RunningDot() }
            else if !pill { Circle().stroke(.tertiary, lineWidth: 1.5).frame(width: 7, height: 7) }
            Text(entry.status.rawValue)
                .font(pill ? .caption2.weight(.semibold) : .body)
                .foregroundStyle(running && pill ? Color.green : .secondary)
        }
        if pill {
            content
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    running ? Color.green.opacity(0.14) : Color.primary.opacity(0.06),
                    in: Capsule()
                )
        } else {
            content
        }
    }
}

struct AppControl: View {
    let entry: Entry
    var wide = false
    @Environment(Portal.self) var portal
    var body: some View {
        if portal.busy.contains(entry.id) {
            HStack { ProgressView().controlSize(.small); Text("처리 중").font(.caption) }
        } else if entry.legacy {
            Text("구버전").foregroundStyle(.secondary)
        } else if entry.status == .ready {
            Button { portal.perform(entry) } label: { label("실행") }.buttonStyle(.borderedProminent).frame(minWidth: 62)
                .accessibilityLabel("\(entry.id) 실행")
        } else if entry.status == .running {
            Button { portal.request(.stop, entry: entry) } label: { label("종료") }
                .disabled(!entry.canStop).accessibilityLabel("\(entry.id) 종료")
        } else {
            Text("—").foregroundStyle(.tertiary).accessibilityHidden(true)
        }
    }

    private func label(_ text: String) -> some View { Text(text).frame(maxWidth: wide ? .infinity : nil) }
}
