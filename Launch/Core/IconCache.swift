import AppKit

final class IconCache {
    static let shared = IconCache()

    private let cache = NSCache<NSString, NSImage>()

    func icon(forFile path: String) -> NSImage {
        if let cached = cache.object(forKey: path as NSString) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: path)
        cache.setObject(icon, forKey: path as NSString)
        return icon
    }

    #if DEBUG
    /// For screenshots, whose files don't exist.
    func store(_ icon: NSImage, forFile path: String) {
        cache.setObject(icon, forKey: path as NSString)
    }
    #endif
}
