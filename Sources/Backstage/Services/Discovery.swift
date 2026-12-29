import AppKit

enum Discovery {
    static func candidates(_ product: Product, portal: URL, registered: URL?,
                           running: [URL] = [], alternatives: [URL] = []) -> [URL] {
        let name = product.id + ".app"
        var urls = [URL]()
        let dist = portal.deletingLastPathComponent()
        let root = dist.deletingLastPathComponent()
        if dist.lastPathComponent == "dist", root.lastPathComponent == "Backstage" {
            let builds = root.deletingLastPathComponent().appending(path: "\(product.id)/dist")
            switch product.id {
            case "Bayback": urls.append(builds.appending(path: "Development/\(name)"))
            case "Packback": urls.append(builds.appending(path: "local/\(name)"))
            default: break
            }
            urls.append(builds.appending(path: name))
        }
        urls += [URL(fileURLWithPath: "/Applications/Backstage").appending(path: name),
                 URL(fileURLWithPath: "/Applications").appending(path: name),
                 FileManager.default.homeDirectoryForCurrentUser.appending(path: "Applications/\(name)")]
        // Launch Services may rank a backup or Xcode staging directory first.
        let active = running.count == 1 ? running : []
        let projectBuilds = alternatives.filter {
            $0.pathComponents.suffix(3).elementsEqual([product.id, "dist", name])
        }
        for candidate in active + [registered].compactMap({ $0 }) + projectBuilds {
            let path = candidate.resolvingSymlinksInPath()
            let parent = path.deletingLastPathComponent()
            if path.lastPathComponent == name,
               !path.pathComponents.contains(where: { ["backups", ".Trash", ".build", "AppTranslocation"].contains($0) || $0.hasSuffix(".xcarchive") || $0.hasPrefix(".backstage-") }),
               !urls.contains(where: { $0.path == path.path }),
               !(product.id == "Clipback" && parent.lastPathComponent == "Clipback") {
                urls.append(path)
            }
        }
        return urls
    }

    // Read the on-disk manifest on every scan so replaced builds bypass Bundle caching.
    static func inspect(_ url: URL, for product: Product) -> Installation? {
        guard let id = product.bundleID,
              let data = try? Data(contentsOf: url.appending(path: "Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              info["CFBundleIdentifier"] as? String == id,
              info["CFBundlePackageType"] as? String == "APPL",
              let executable = info["CFBundleExecutable"] as? String, executable == product.id,
              FileManager.default.isExecutableFile(atPath: url.appending(path: "Contents/MacOS/\(executable)").path)
        else { return nil }
        return Installation(url: url, version: info["CFBundleShortVersionString"] as? String ?? "—",
                            build: info["CFBundleVersion"] as? String ?? "—")
    }

    static func scan(_ product: Product) -> Installation? {
        guard let id = product.bundleID else { return nil }
        let workspace = NSWorkspace.shared
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: id).compactMap(\.bundleURL)
        let urls = candidates(product, portal: Bundle.main.bundleURL,
                              registered: workspace.urlForApplication(withBundleIdentifier: id),
                              running: running, alternatives: workspace.urlsForApplications(withBundleIdentifier: id))
        return urls.lazy.compactMap { inspect($0, for: product) }.first
    }
}
