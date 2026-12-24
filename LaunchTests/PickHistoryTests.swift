import Foundation
import Testing
@testable import Launch

@MainActor
struct PickHistoryTests {
    private let godot = AppEntry(path: "/Applications/Godot.app", name: "Godot", fileName: "Godot")
    private let godspeed = AppEntry(path: "/Applications/Godspeed.app", name: "Godspeed", fileName: "Godspeed")

    private func emptyDefaults() throws -> UserDefaults {
        let name = "PickHistoryTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    /// Godot is launched far more often overall.
    private func first(_ text: String, _ history: PickHistory) -> String? {
        AppProvider.rank([godot, godspeed], for: text, picks: history.weights(for: text)) {
            $0.path == godot.path ? 100 : 20
        }.first?.name
    }

    @Test func whatYouPickForATextComesFirst() throws {
        let history = PickHistory(defaults: try emptyDefaults())
        #expect(first("god", history) == "Godot")

        history.record(godspeed.path, for: "god")
        history.record(godspeed.path, for: "god")
        #expect(first("god", history) == "Godspeed")
        // Shorter and longer texts follow, and case doesn't matter.
        #expect(first("Go", history) == "Godspeed")
        #expect(first("gods", history) == "Godspeed")
    }

    @Test func oneStrayPickDoesNotUndoAHabit() throws {
        let history = PickHistory(defaults: try emptyDefaults())
        for _ in 0..<5 { history.record(godspeed.path, for: "god") }
        history.record(godot.path, for: "god")

        let weights = history.weights(for: "god")
        #expect(weights[godspeed.path, default: 0] > weights[godot.path, default: 0])
    }

    @Test func picksSurviveARestart() throws {
        let defaults = try emptyDefaults()
        PickHistory(defaults: defaults).record(godspeed.path, for: "god")
        #expect(PickHistory(defaults: defaults).weights(for: "god") == [godspeed.path: 1])
    }
}
