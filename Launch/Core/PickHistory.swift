import Foundation

/// Remembers what you open for what you typed, so that "god" offers the app
/// you usually pick for "god" first.
///
/// A pick counts for the typed text and every shorter start of it ("god", "go",
/// "g"). Older picks under the same text fade with each new one, so a habit
/// outweighs a single stray choice and a new habit takes over after a few.
final class PickHistory {
    static let shared = PickHistory()

    private let defaults: UserDefaults
    /// Typed text → path → weight.
    private var picks: [String: [String: Double]]

    private static let key = "queryPicks"
    private static let fade = 0.7
    private static let forgetBelow = 0.05
    private static let longestKey = 12

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        picks = defaults.dictionary(forKey: Self.key) as? [String: [String: Double]] ?? [:]
    }

    func record(_ path: String, for query: String) {
        for text in Self.keys(for: query) {
            var weights = (picks[text] ?? [:])
                .mapValues { $0 * Self.fade }
                .filter { $0.value >= Self.forgetBelow }
            weights[path, default: 0] += 1
            picks[text] = weights
        }
        defaults.set(picks, forKey: Self.key)
    }

    /// Weights for the typed text, or for the longest start of it that has any.
    /// One pick weighs 1; a path picked every time approaches 3.3.
    func weights(for query: String) -> [String: Double] {
        for text in Self.keys(for: query).reversed() {
            if let weights = picks[text] { return weights }
        }
        return [:]
    }

    /// Every start of the query, shortest first.
    private static func keys(for query: String) -> [String] {
        let text = query
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespaces)
            .prefix(longestKey)
        return text.indices.map { String(text[...$0]) }
    }
}
