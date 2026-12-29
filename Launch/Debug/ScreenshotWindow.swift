// Prepares a window for scripts/screenshots. Nothing in this file exists in a Release build.

#if DEBUG
import AppKit
import SwiftUI

/// Shows one window in a known size on a plain backdrop and tells the script when to capture it.
@MainActor
enum ScreenshotWindow {
    private static var backdrop: NSWindow?
    static var backdropNumber: Int { backdrop?.windowNumber ?? 0 }

    /// Light or dark for the whole app, whatever the Mac itself uses.
    static func setAppearance() {
        switch ProcessInfo.processInfo.environment["SCREENSHOT_APPEARANCE"] {
        case "light": NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case "dark": NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
    }

    static func present(_ window: NSWindow) async {
        // A settings form only knows its height once it is on screen.
        window.orderFrontRegardless()
        try? await Task.sleep(for: .milliseconds(500))
        await showOnBackdrop(window)
        // No blinking cursor: it is never the same twice.
        window.makeFirstResponder(nil)
        try? await Task.sleep(for: .milliseconds(300))
        print("SCREENSHOT_BACKDROP \(backdropNumber)")
        print("SCREENSHOT_WINDOW \(window.windowNumber) \(ProcessInfo.processInfo.processIdentifier)")
        fflush(stdout)
    }

    /// The launcher is clear glass and shows what is behind it. Make that a plain gradient, never the
    /// desktop or another app.
    static func showOnBackdrop(_ window: NSWindow) async {
        backdrop?.orderOut(nil)
        if let area = NSScreen.screens.max(by: { $0.backingScaleFactor < $1.backingScaleFactor })?.frame {
            window.setFrameOrigin(CGPoint(x: area.midX - window.frame.width / 2, y: area.midY - window.frame.height / 2))
        }
        let size = window.frame.height > 640 ? CGSize(width: 1440, height: 900) : CGSize(width: 1120, height: 700)
        let origin = CGPoint(x: window.frame.midX - size.width / 2, y: window.frame.midY - size.height / 2)
        let backdrop = NSWindow(contentRect: CGRect(origin: origin, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        backdrop.isReleasedWhenClosed = false
        backdrop.hasShadow = false
        backdrop.level = window.level
        let dark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        backdrop.contentView = NSHostingView(rootView: ScreenshotBackdrop(isDark: dark))
        self.backdrop = backdrop

        window.orderFrontRegardless()
        backdrop.order(.below, relativeTo: window.windowNumber)
        drawAsActive(window)

        try? await Task.sleep(for: .seconds(1.5))
    }

    /// Draws the window as if it were in front, with coloured buttons and full contrast.
    /// Really activating the app would take the keyboard away from whoever is using the Mac.
    private static func drawAsActive(_ window: NSWindow) {
        let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
        for name in ["isKeyWindow", "isMainWindow", "_hasActiveAppearance", "_hasActiveControls", "_hasKeyAppearance", "hasKeyAppearance", "hasMainAppearance",
                     "_isKeyWindow", "_hasMainAppearance", "_forceMainAppearance", "_hasActiveAppearanceIgnoringKeyFocus", "_isKeyWindowIgnoringFocus",
                     "_hasActiveAppearanceForStandardWindowButton:"] {
            guard let method = class_getInstanceMethod(type(of: window), Selector((name))) else { continue }
            class_replaceMethod(type(of: window), Selector((name)), imp_implementationWithBlock(yes), method_getTypeEncoding(method))
        }
        if let frame = window.contentView?.superview, let method = class_getInstanceMethod(type(of: frame), Selector(("_currentThemeStateIsActive"))) {
            class_replaceMethod(type(of: frame), Selector(("_currentThemeStateIsActive")), imp_implementationWithBlock(yes), method_getTypeEncoding(method))
        }
        if let method = class_getInstanceMethod(NSApplication.self, #selector(getter: NSApplication.isActive)) {
            method_setImplementation(method, imp_implementationWithBlock(yes))
        }
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        NotificationCenter.default.post(name: NSWindow.didBecomeMainNotification, object: window)
        // Tell the window buttons and the shadow about it.
        for name in ["acquireKeyAppearance", "acquireMainAppearance", "_setShadowActiveState", "_sendForcedWindowChangedKeyState"] {
            let selector = Selector((name))
            if window.responds(to: selector) { window.perform(selector) }
        }
        window.contentView?.superview?.needsDisplay = true
    }
}

struct ScreenshotBackdrop: View {
    let isDark: Bool

    var body: some View {
        MeshGradient(
            width: 3, height: 3,
            points: [[0, 0], [0.5, 0], [1, 0], [0, 0.45], [0.55, 0.5], [1, 0.4], [0, 1], [0.45, 1], [1, 1]],
            colors: isDark
                ? [Color(hex: 0x15162E), Color(hex: 0x241F47), Color(hex: 0x10263A),
                   Color(hex: 0x4B2A5E), Color(hex: 0x1F2138), Color(hex: 0x17505A),
                   Color(hex: 0x9A4A5C), Color(hex: 0x3D2A5C), Color(hex: 0x122436)]
                : [Color(hex: 0xBFD9FF), Color(hex: 0xD8CCFF), Color(hex: 0xBDEBF2),
                   Color(hex: 0xF6CFE3), Color(hex: 0xB9CCFF), Color(hex: 0xC8F0E0),
                   Color(hex: 0xFFD9BF), Color(hex: 0xE3D0FF), Color(hex: 0xBFE0FF)]
        )
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
#endif
