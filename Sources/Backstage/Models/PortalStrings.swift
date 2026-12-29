import Foundation

enum PortalStrings {
    static let languages = ["ko", "en", "ja", "zh-Hans", "zh-Hant", "de", "fr", "es", "ru"]
    static let language = preferred(Locale.preferredLanguages)

    static func preferred(_ preferences: [String]) -> String {
        for tag in preferences {
            let parts = tag.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" })
            guard let first = parts.first else { continue }
            if first == "zh" {
                if parts.contains("hans") { return "zh-Hans" }
                return parts.contains(where: { ["hant", "hk", "tw", "mo"].contains($0) }) ? "zh-Hant" : "zh-Hans"
            }
            if languages.contains(String(first)) { return String(first) }
        }
        return "en"
    }

    // A single embedded table also works in the standalone signed application.
    static let table: [String: [String]] = {
        var result: [String: [String]] = [:]
        for line in rows.split(separator: "\n") {
            let cells = line.components(separatedBy: "|").map { $0.replacingOccurrences(of: "\\n", with: "\n") }
            result[cells[0]] = cells
        }
        return result
    }()

    static func text(_ key: String, language: String, arguments: [String] = []) -> String {
        let index = languages.firstIndex(of: language) ?? 1
        let values = table[key]
        let format = values.flatMap { $0.indices.contains(index) ? $0[index] : nil } ?? key
        guard !arguments.isEmpty else { return format }
        let parts = format.components(separatedBy: "@")
        guard parts.count == arguments.count + 1 else { return format }
        return zip(parts, arguments).reduce(into: "") { $0 += $1.0 + $1.1 } + (parts.last ?? "")
    }
}

func tr(_ key: String, _ arguments: Any...) -> String {
    PortalStrings.text(key, language: PortalStrings.language, arguments: arguments.map { String(describing: $0) })
}

extension PortalStrings {
    static func message(for error: Error) -> String {
        let text = error.localizedDescription
        return table[text] == nil ? text : tr(text)
    }
}
