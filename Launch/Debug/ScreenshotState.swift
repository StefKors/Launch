// Seeds a named state for scripts/screenshots/make_screenshots.sh. Nothing in this file exists in a
// Release build, and nothing changes in a Debug build unless LAUNCH_SCREENSHOT_STATE is set.

#if DEBUG
import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum ScreenshotState: String, CaseIterable {
    case apps
    case files
    case calculator
    case kill
    case settings
    case onboarding

    nonisolated static let isActive = !(ProcessInfo.processInfo.environment["LAUNCH_SCREENSHOT_STATE"] ?? "").isEmpty

    static let current: ScreenshotState? = {
        guard isActive, let name = ProcessInfo.processInfo.environment["LAUNCH_SCREENSHOT_STATE"] else { return nil }
        guard let state = ScreenshotState(rawValue: name) else {
            fatalError("Unknown LAUNCH_SCREENSHOT_STATE '\(name)'")
        }
        return state
    }()

    /// What is typed. A trigger ("f ", "kill ") turns into the mode badge, as it does in the app.
    var query: String {
        switch self {
        case .apps: "ma"
        case .files: "f report"
        case .calculator: "10 km in miles"
        case .kill: "kill sa"
        case .settings, .onboarding: ""
        }
    }

    /// Shows the window for the script, or draws the single elements instead when it asked for those.
    func present() {
        ScreenshotWindow.setAppearance()
        ScreenshotFiles.cacheIcons()
        Task {
            if let folder = ProcessInfo.processInfo.environment["LAUNCH_ELEMENTS"] {
                await ScreenshotElements.export(to: URL(filePath: folder))
                return
            }
            await ScreenshotWindow.present(window())
        }
    }

    private func window() async -> NSWindow {
        switch self {
        case .apps, .files, .calculator, .kill: await launcherWindow()
        case .settings: titledWindow(SettingsView(hotKey: HotKeySettings(), features: FeatureSettings(), updater: Updater(startingUpdater: false), fileSearch: ScreenshotFiles(), calendar: CalendarStore()), title: "Launch Settings", styleMask: [.titled, .closable])
        case .onboarding: onboardingWindow()
        }
    }

    /// The launcher with its query typed and the results in. Never the key window, so whoever is using
    /// the Mac keeps the keyboard.
    static func model(for query: String) async -> LauncherViewModel {
        let providers: [any SearchProvider] = [ScreenshotApps(), FileProvider(engine: ScreenshotFiles(), history: history), ScreenshotProcesses(), CalculatorProvider()]
        let model = LauncherViewModel(router: QueryRouter(providers: providers))
        model.isPresented = true
        model.query = query
        model.queryChanged()
        while !query.isEmpty && model.results.isEmpty {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return model
    }

    private static let history = PickHistory(defaults: UserDefaults(suiteName: "launch-screenshots")!)

    private func launcherWindow() async -> NSWindow {
        let model = await Self.model(for: query)
        let rows = CGFloat(min(model.results.count, LauncherMetrics.maxRows))
        let height = LauncherMetrics.searchHeight + LauncherMetrics.dividerHeight + rows * LauncherMetrics.rowHeight + LauncherMetrics.listPadding * 2
        let panel = LauncherPanel(size: CGSize(width: LauncherMetrics.panelSize.width, height: height + LauncherMetrics.shadowMargin * 2))
        let host = NSHostingView(rootView: LauncherView(model: model))
        host.sizingOptions = []
        panel.contentView = host
        return panel
    }

    private func onboardingWindow() -> NSWindow {
        let model = OnboardingModel(
            hotKey: HotKeySettings(), features: FeatureSettings(), fileSearch: ScreenshotFiles(),
            probes: .init(fullDiskAccess: { true }, spotlightConflict: { _ in false })
        )
        let window = titledWindow(OnboardingView(model: model), title: "Welcome to Launch", styleMask: [.titled, .closable, .fullSizeContentView])
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.setContentSize(OnboardingView.size)
        return window
    }

    private func titledWindow(_ view: some View, title: String, styleMask: NSWindow.StyleMask) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = title
        window.styleMask = styleMask
        window.isReleasedWhenClosed = false
        return window
    }
}

// MARK: - Invented results

/// Only apps that come with macOS, never what is installed on this Mac.
private struct ScreenshotApps: SearchProvider {
    let id = "apps"
    let triggers: [String] = []
    let includedInDefaultSearch = true
    let defaultLimit = 5

    private static let entries = [
        "App Store", "Automator", "Books", "Calculator", "Calendar", "Contacts", "FaceTime", "Freeform", "Home", "Image Capture",
        "Mail", "Maps", "Messages", "Music", "News", "Notes", "Photos", "Podcasts", "Preview", "Reminders", "Shortcuts", "Stickies",
        "Stocks", "System Settings", "TextEdit", "Voice Memos", "Weather"
    ].map { AppEntry(path: "/System/Applications/\($0).app", name: $0, fileName: $0) }

    func results(for query: ParsedQuery) async -> [LauncherItem] {
        guard !query.text.isEmpty else { return [] }
        return AppProvider.rank(Self.entries, for: query.text, picks: [:], usage: { _ in 0 }).map {
            LauncherItem(id: "apps:\($0.path)", title: $0.name, icon: .file(path: $0.path), primary: .init(title: "Open") { .done })
        }
    }
}

/// Invented files in a home folder, whatever that folder is called.
nonisolated final class ScreenshotFiles: FileSearching {
    private static let files = [
        "Documents/Finance/Quarterly Report.xlsx", "Documents/Garden/Soil Report.pdf", "Documents/Travel/Trip Report.pages",
        "Desktop/Report Cover.png", "Documents/Finance/Annual Report 2026.pdf", "Downloads/Weather Report.csv", "Documents/Reports"
    ]

    private static func path(_ file: String) -> String { NSHomeDirectory() + "/" + file }

    /// The files don't exist, so give each the icon of its type.
    @MainActor static func cacheIcons() {
        for file in files {
            let type = UTType(filenameExtension: (file as NSString).pathExtension) ?? .folder
            IconCache.shared.store(NSWorkspace.shared.icon(for: (file as NSString).pathExtension.isEmpty ? .folder : type), forFile: path(file))
        }
    }

    func search(_ query: String, limit: Int) async -> FileSearchOutcome {
        .hits(Self.files.map { FileHit(kind: "file", path: Self.path($0), size: 0, mtime: 0, score: 0) })
    }

    func status() async -> FileSearchStatus? {
        FileSearchStatus(ready: true, progress: nil, fullDiskAccess: true, entries: 1_284_310, indexBytes: 0)
    }

    func keepWarm() {}
}

/// Invented processes, all of apps that come with macOS.
private struct ScreenshotProcesses: SearchProvider {
    let id = "processes"
    let triggers = ProcessProvider().triggers
    let modeInfo = ProcessProvider().modeInfo
    let includedInDefaultSearch = false
    let defaultLimit = 0

    private static let processes: [(name: String, pid: Int, path: String, app: String?)] = [
        ("Safari", 4821, "/Applications/Safari.app", "/System/Cryptexes/App/System/Applications/Safari.app"),
        ("Messages", 1377, "/System/Applications/Messages.app", "/System/Applications/Messages.app"),
        ("Safari Networking", 4830, "/System/Library/Frameworks/WebKit.framework", nil),
        ("Safari Web Content", 4836, "/System/Library/Frameworks/WebKit.framework", nil),
        ("SafariBookmarksSyncAgent", 962, "/usr/libexec/SafariBookmarksSyncAgent", nil)
    ]

    func results(for query: ParsedQuery) async -> [LauncherItem] {
        Self.processes.map { process in
            LauncherItem(
                id: "processes:\(process.pid)", title: process.name, subtitle: "PID \(process.pid) · \(process.path)",
                icon: process.app.map { .file(path: $0) } ?? .symbol("terminal"), primary: .init(title: "Quit") { .done }
            )
        }
    }
}
#endif
