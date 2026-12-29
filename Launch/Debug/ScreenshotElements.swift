// Draws single parts of the app on a transparent background for scripts/screenshots/make_elements.sh.
// Every part is the app's own view. Nothing in this file exists in a Release build.

#if DEBUG
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum ScreenshotElements {
    static func export(to folder: URL) async {
        do {
            var elements = parts
            for (name, query) in [("apps", "ma"), ("files", "f report"), ("calculator", "10 km in miles"), ("kill", "kill sa")] {
                let model = await ScreenshotState.model(for: query)
                elements.append(Element("launcher-\(name)", padding: 130, inWindow: true) { LauncherCard(model: model).modifier(Zoom()) })
            }
            let empty = await ScreenshotState.model(for: "")
            elements.append(Element("launcher-empty", padding: 130, inWindow: true) { LauncherCard(model: empty).modifier(Zoom()) })
            try await ElementExporter.export(elements, to: folder)
        } catch {
            fatalError("Could not export the elements: \(error)")
        }
    }

    /// A window draws at the scale of the screen, so what needs one is drawn larger.
    private struct Zoom: ViewModifier {
        func body(content: Content) -> some View {
            content.fixedSize().modifier(Enlarged(factor: 1.4))
        }
    }

    private struct Enlarged: ViewModifier {
        let factor: CGFloat
        @State private var size = CGSize(width: 10, height: 10)
        func body(content: Content) -> some View {
            content
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                .scaleEffect(factor)
                .frame(width: size.width * factor, height: size.height * factor)
        }
    }

    private static var parts: [Element] {
        [
            Element("row-selected-mail", padding: 130, inWindow: true) { selectedRow("Mail").modifier(Zoom()) },
            Element("row-selected-music", padding: 130, inWindow: true) { selectedRow("Music").modifier(Zoom()) },
            Element("row-selected-notes", padding: 130, inWindow: true) { selectedRow("Notes").modifier(Zoom()) },
            Element("badge-files", pixels: 1200) { ModeBadge(name: "Files", icon: Feature.fileSearch.icon) },
            Element("badge-kill", pixels: 1200) { ModeBadge(name: "Kill", icon: Feature.kill.icon) },
            Element("icon-calculator", pixels: 1200) { ItemIcon(icon: .tile(symbol: "equal", tint: .orange), size: 128) },
            Element("icon-kill", pixels: 1200) { ItemIcon(icon: Feature.kill.icon, size: 128) },
            Element("key-command", pixels: 1200) { key(.command) },
            Element("key-option", pixels: 1200) { key(.option) },
            Element("key-return", pixels: 1200) { key(.return) },
            Element("key-delete", pixels: 1200) { key(.delete) },
            Element("key-space", pixels: 1200) { key(.text("Space")) },
            Element("keys-command-space", pixels: 1600) { HStack(spacing: 5) { key(.command); key(.text("Space")) } },
            Element("keys-force-quit", pixels: 1600) { HStack(spacing: 5) { key(.option); key(.return) } },
            Element("feature-rows", pixels: 1800) {
                VStack(alignment: .leading, spacing: 16) {
                    FeatureRow(symbol: "square.grid.2x2", title: "Open apps", detail: "Type a few letters or the initials: “sysset” finds System Settings.")
                    FeatureRow(symbol: "doc.text.magnifyingglass", title: "Find files", detail: "Pick File Search under any query to search everything on your Mac.")
                    FeatureRow(symbol: "xmark.circle", title: "Quit processes", detail: "Type “kill ” and a name to quit it, or force-quit with ⌥↩.")
                }
                .frame(width: 440)
                .padding(24)
                .modifier(Card(radius: 18))
            },
            Element("calendar-menu", pixels: 1600) { CalendarMenu().modifier(Card(radius: 13)) }
        ]
    }

    /// Key caps are see-through, so they stand on the window colour here.
    private static func key(_ key: KeyCap.Key) -> some View {
        KeyCap(key: key).background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private static func selectedRow(_ app: String) -> some View {
        let item = LauncherItem(id: app, title: app, icon: .file(path: "/System/Applications/\(app).app"), primary: .init(title: "Open") { .done })
        return ResultRows(items: [item], selectedID: item.id) { _ in }.frame(width: 420)
    }

    /// The rows of the menu bar menu, in the app's own text and colours. A real menu only opens under the
    /// pointer and would take over the Mac.
    private struct CalendarMenu: View {
        private let day = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_796_464_800))

        var body: some View {
            VStack(alignment: .leading, spacing: 7) {
                header("Today")
                row("Design review", 9.5, 0.75, EventColor(red: 0.20, green: 0.55, blue: 0.96))
                row("Lunch with the garden club", 12, 1, EventColor(red: 0.30, green: 0.75, blue: 0.40))
                row("Piano lesson", 16.5, 0.5, EventColor(red: 0.96, green: 0.58, blue: 0.20))
                Divider().padding(.vertical, 1)
                header("Tomorrow")
                row("Swimming", 8, 1, EventColor(red: 0.30, green: 0.75, blue: 0.40))
                row("Book the campsite", 14, 0.25, EventColor(red: 0.85, green: 0.35, blue: 0.62))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .fixedSize()
        }

        private func header(_ title: String) -> some View {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
        }

        private func row(_ title: String, _ hour: Double, _ length: Double, _ color: EventColor) -> some View {
            let start = day.addingTimeInterval(hour * 3600)
            let event = CalendarEvent(id: title, title: title, start: start, end: start.addingTimeInterval(length * 3600), isAllDay: false, calendarColor: color)
            return Text(AttributedString(MenuBarController.rowTitle(for: event)))
        }
    }

    private struct Card: ViewModifier {
        let radius: CGFloat
        func body(content: Content) -> some View {
            content
                .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(.separator) }
                .compositingGroup()
                .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
        }
    }
}

// MARK: - Exporter

/// One object to draw by itself on a transparent background.
struct Element {
    let name: String
    /// Longest side of the object in pixels. Shadows come on top of that.
    var pixels: CGFloat = 1600
    /// Room for shadows. The script trims what is left over. A tiny object needs a small one, or the
    /// drawing gets too large.
    var padding: CGFloat = 72
    /// Also save a PDF, for shapes that are pure vectors.
    var vector = false
    /// For views with a material, glass or an AppKit control, which only a window can draw. These are at the
    /// scale of the screen, so `pixels` does not apply.
    var inWindow = false
    let view: AnyView

    init(_ name: String, pixels: CGFloat = 1600, padding: CGFloat = 72, vector: Bool = false, inWindow: Bool = false, @ViewBuilder view: () -> some View) {
        self.name = name
        self.pixels = pixels
        self.padding = padding
        self.vector = vector
        self.inWindow = inWindow
        self.view = AnyView(view())
    }
}

@MainActor
enum ElementExporter {
    /// Writes every element in light and dark to `folder`, then a file called `done`.
    static func export(_ elements: [Element], to folder: URL) async throws {
        for scheme in [ColorScheme.light, .dark] {
            let target = folder.appending(path: scheme == .light ? "light" : "dark")
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            for element in elements {
                if element.inWindow {
                    try await show(element, scheme: scheme, target: target.appending(path: "\(element.name).png"))
                    continue
                }
                let view = element.view.fixedSize().padding(element.padding)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.isOpaque = false
                // The first pass runs onAppear, the second one draws the result.
                _ = renderer.cgImage
                try await Task.sleep(for: .milliseconds(50))
                guard let size = renderer.cgImage.map({ CGSize(width: $0.width, height: $0.height) }) else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: "\(element.name) drew nothing"])
                }
                renderer.scale = element.pixels / (max(size.width, size.height) - 2 * element.padding)
                guard let image = renderer.cgImage.flatMap(sRGB) else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: "\(element.name) drew nothing"])
                }
                try write(image, to: target.appending(path: "\(element.name).png"))
                if element.vector {
                    writePDF(renderer, padding: element.padding, to: target.appending(path: "\(element.name).pdf"))
                }
            }
        }
        try Data().write(to: folder.appending(path: "done"))
    }

    /// Shows a view in a clear window of its own and waits for the script to capture it.
    private static func show(_ element: Element, scheme: ColorScheme, target: URL) async throws {
        let host = NSHostingView(rootView: element.view.fixedSize().padding(element.padding).ignoresSafeArea())
        host.frame.size = host.fittingSize
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.contentView = host
        // An enlarged view only knows its size once it is on screen.
        window.orderFrontRegardless()
        try await Task.sleep(for: .milliseconds(400))
        await ScreenshotWindow.showOnBackdrop(window)
        window.makeFirstResponder(nil)
        try await Task.sleep(for: .milliseconds(200))
        print("SCREENSHOT_ELEMENT \(window.windowNumber) \(ScreenshotWindow.backdropNumber) \(target.path)")
        fflush(stdout)
        while !FileManager.default.fileExists(atPath: target.path) {
            try await Task.sleep(for: .milliseconds(50))
        }
        window.orderOut(nil)
    }

    /// SwiftUI may draw in another colour space. Every file is plain sRGB, so colours match everywhere.
    private static func sRGB(_ image: CGImage) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage()
    }

    private static func write(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }

    private static func writePDF(_ renderer: ImageRenderer<some View>, padding: CGFloat, to url: URL) {
        renderer.render { size, draw in
            // Without most of the padding, which is only there for shadows.
            var box = CGRect(x: 0, y: 0, width: size.width - 2 * padding + 8, height: size.height - 2 * padding + 8)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            context.translateBy(x: 4 - padding, y: 4 - padding)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
    }
}
#endif
