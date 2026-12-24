import AppKit

struct AppProvider: SearchProvider {
    let id = "apps"
    let triggers: [String] = []
    let includedInDefaultSearch = true
    let defaultLimit = 10

    let index: AppIndex
    var history = PickHistory.shared

    /// What one unit of pick history adds to a match score. Enough that a
    /// repeated choice beats a better name match, while a single one only
    /// reorders matches of about the same quality.
    private static let pickBoost = 100.0

    func results(for query: ParsedQuery) async -> [LauncherItem] {
        index.refreshIfStale()

        // Nothing typed, nothing shown: the panel opens as just the field.
        guard !query.text.isEmpty else { return [] }

        return Self.rank(index.entries, for: query.text, picks: history.weights(for: query.text), usage: index.usageBoost)
            .map { item(for: $0, query: query.text) }
    }

    /// Matching apps, best first: how well the name matches, plus how often
    /// the app is launched at all, plus how often it was picked for this text.
    static func rank(_ entries: [AppEntry], for text: String, picks: [String: Double], usage: (AppEntry) -> Double) -> [AppEntry] {
        entries
            .compactMap { entry -> (AppEntry, Double)? in
                let best = [entry.name, entry.fileName]
                    .compactMap { FuzzyMatcher.score(text, in: $0) }
                    .max()
                guard let best else { return nil }
                return (entry, best + usage(entry) + picks[entry.path, default: 0] * pickBoost)
            }
            .sorted { $0.1 > $1.1 }
            .map(\.0)
    }

    private func item(for entry: AppEntry, query: String) -> LauncherItem {
        let url = entry.url
        return LauncherItem(
            id: "\(id):\(entry.path)",
            title: entry.name,
            subtitle: nil,
            icon: .file(path: entry.path),
            primary: .init(title: "Open") { [index, history] in
                index.recordLaunch(of: entry)
                history.record(entry.path, for: query)
                Task { try? await NSWorkspace.shared.openApplication(at: url, configuration: .init()) }
                return .done
            },
            command: .init(title: "Reveal in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([url])
                return .done
            }
        )
    }
}
