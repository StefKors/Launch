import AppKit

/// File and folder search, backed by fsearch.
///
/// A plain query only gets a "File Search" row; choosing it switches the
/// launcher into file mode (the "Files" badge), where the real results appear.
struct FileProvider: SearchProvider {
    let id = "files"
    let triggers = ["f", "file", "/"]
    let modeInfo: ModeInfo? = ModeInfo(name: "Files", placeholder: "Search files", noun: "files", icon: Feature.fileSearch.icon)
    let includedInDefaultSearch = true
    let defaultLimit = 1

    let engine: any FileSearching
    var history = PickHistory.shared

    private static let resultLimit = 30
    private static let minModeRowQueryLength = 2

    func results(for query: ParsedQuery) async -> [LauncherItem] {
        let text = query.text
        guard !text.isEmpty else { return [] }

        // Get the cores clocked up before the first file search.
        engine.keepWarm()

        guard query.isExclusive else {
            return text.count >= Self.minModeRowQueryLength ? [modeItem(for: text)] : []
        }

        switch await engine.search(text, limit: Self.resultLimit) {
        case .hits(let hits):
            // Files opened for this text before come first; the rest keep
            // fsearch's order. (Its own boost is only in its daemon.)
            let picks = history.weights(for: text)
            let ordered = hits.enumerated().sorted {
                let (a, b) = (picks[$0.element.path, default: 0], picks[$1.element.path, default: 0])
                return a == b ? $0.offset < $1.offset : a > b
            }
            return ordered.map { item(for: $0.element, query: text) }
        case .indexing(let progress):
            return [statusItem(title: "Indexing files…", subtitle: progress, symbol: "hourglass")]
        case .failed(let message):
            return [statusItem(title: "File search unavailable", subtitle: message, symbol: "exclamationmark.triangle")]
        case .superseded:
            return []
        }
    }

    private func modeItem(for text: String) -> LauncherItem {
        LauncherItem(
            id: "\(id):mode",
            title: "File Search",
            subtitle: "Search files for “\(text)”",
            icon: Feature.fileSearch.icon,
            primary: .init(title: "Search Files") { [id] in .enterMode(providerID: id, query: text) }
        )
    }

    private func item(for hit: FileHit, query: String) -> LauncherItem {
        let url = hit.url
        let parent = url.deletingLastPathComponent().path
        return LauncherItem(
            id: "\(id):\(hit.path)",
            title: url.lastPathComponent,
            subtitle: (parent as NSString).abbreviatingWithTildeInPath,
            icon: .file(path: hit.path),
            primary: .init(title: "Open") { [history] in
                history.record(hit.path, for: query)
                NSWorkspace.shared.open(url)
                return .done
            },
            command: .init(title: "Reveal in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([url])
                return .done
            },
            option: .init(title: "Copy Path") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(hit.path, forType: .string)
                return .done
            }
        )
    }

    /// A row that explains why there are no files to show. Return keeps the
    /// launcher open.
    private func statusItem(title: String, subtitle: String?, symbol: String) -> LauncherItem {
        LauncherItem(
            id: "\(id):status",
            title: title,
            subtitle: subtitle,
            icon: .symbol(symbol),
            primary: .init(title: "Dismiss") { .failed(subtitle ?? title) }
        )
    }
}
