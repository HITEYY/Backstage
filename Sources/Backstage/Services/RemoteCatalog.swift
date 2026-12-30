import Foundation
import os

struct RemoteCatalogPayload: Decodable, Sendable {
    let version: String?
    let apps: [String]?
    let items: [Item]?

    struct Item: Decodable, Sendable {
        let id: String
        let bundleID: String?
        let category: String
        let summary: String
        let categories: [String: String]?
        let summaries: [String: String]?
    }
}

enum RemoteCatalog {
    static let endpoint = URL(string: "https://usebackstage.app/catalog.json")!
    static let iconsBaseURL = URL(string: "https://usebackstage.app/icons/")!
    private static let minInterval: TimeInterval = 30 * 60

    static var cacheDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appending(path: "Backstage", directoryHint: .isDirectory)
    }

    static var cacheFile: URL {
        cacheDirectory.appending(path: "catalog.json")
    }

    static var iconsDirectory: URL {
        cacheDirectory.appending(path: "icons", directoryHint: .isDirectory)
    }

    static func cachedIconURL(for id: String) -> URL {
        iconsDirectory.appending(path: "\(id).webp")
    }

    /// Parses and validates remote catalog items, returning nil when invalid.
    static func parse(_ data: Data) -> [Product]? {
        guard data.count <= 1_048_576,
              let payload = try? JSONDecoder().decode(RemoteCatalogPayload.self, from: data),
              let rawItems = payload.items, !rawItems.isEmpty, rawItems.count <= 200
        else { return nil }

        var seen = Set<String>()
        var result = [Product]()
        let validID = #/^[A-Za-z0-9_-]{1,48}$/#
        for item in rawItems {
            guard item.id.wholeMatch(of: validID) != nil,
                  seen.insert(item.id).inserted,
                  !item.category.isEmpty,
                  !item.summary.isEmpty
            else { continue }
            if let bid = item.bundleID, bid.isEmpty || bid.contains("/") || bid.contains(" ") {
                continue
            }
            result.append(Product(
                id: item.id,
                bundleID: item.bundleID,
                category: item.category,
                summary: item.summary,
                localizedCategories: item.categories,
                localizedSummaries: item.summaries
            ))
        }
        return result.isEmpty ? nil : result
    }

    /// Merges remote items on top of built-in defaults without ever losing built-in apps.
    static func merged(builtIn: [Product], remote: [Product]) -> [Product] {
        var byID = Dictionary(uniqueKeysWithValues: remote.map { ($0.id, $0) })
        var result = [Product]()
        for product in builtIn {
            if let updated = byID.removeValue(forKey: product.id) {
                result.append(updated)
            } else {
                result.append(product)
            }
        }
        // Preserve remote order for newly introduced apps.
        for product in remote where byID[product.id] != nil {
            result.append(product)
        }
        return result
    }

    static func loadCached(into defaults: [Product] = Product.builtInCatalog) -> [Product] {
        guard let data = try? Data(contentsOf: cacheFile),
              let remote = parse(data)
        else { return defaults }
        return merged(builtIn: defaults, remote: remote)
    }

    private static let lastAttempt = OSAllocatedUnfairLock<Date?>(initialState: nil)

    private static func shouldFetch(force: Bool) -> Bool {
        lastAttempt.withLock { previous in
            if !force, let previous, Date().timeIntervalSince(previous) < minInterval {
                return false
            }
            previous = Date()
            return true
        }
    }

    /// Fetches remote catalog metadata when stale (or forced), caches it, and updates `Product.catalog`.
    @discardableResult
    static func refresh(force: Bool = false) async -> Bool {
        guard shouldFetch(force: force) else { return false }
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              let remote = parse(data)
        else { return false }

        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        try? data.write(to: cacheFile, options: .atomic)
        let updated = merged(builtIn: Product.builtInCatalog, remote: remote)
        Product.updateCatalog(updated)
        return true
    }

    static func fetchIcon(for id: String) async -> Data? {
        let validID = #/^[A-Za-z0-9_-]{1,48}$/#
        guard id.wholeMatch(of: validID) != nil else { return nil }
        let local = cachedIconURL(for: id)
        if let cached = try? Data(contentsOf: local), !cached.isEmpty {
            return cached
        }
        let url = iconsBaseURL.appending(path: "\(id).webp")
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              http.statusCode == 200,
              !data.isEmpty, data.count <= 512_000
        else { return nil }
        try? FileManager.default.createDirectory(at: iconsDirectory, withIntermediateDirectories: true)
        try? data.write(to: local, options: .atomic)
        return data
    }
}
