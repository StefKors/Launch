import AppKit
import SoulverCore

/// Math and unit conversions typed straight into the field: "12 * 7",
/// "10 l in dl", "20% of 80". Powered by SoulverCore.
struct CalculatorProvider: SearchProvider {
    let id = "calculator"
    let triggers: [String] = []
    let includedInDefaultSearch = true
    let defaultLimit = 1

    private let calculator = Calculator(customization: .standard)

    /// The answer for `text`, or nil when it isn't a calculation. A bare
    /// number, or text with no digit in it, is never one: "safari" and "42"
    /// should only find apps.
    func answer(for text: String) -> String? {
        guard text.contains(where: \.isNumber) else { return nil }
        let result = calculator.calculate(text)
        guard !result.isEmptyResult, !result.isFailedResult, !result.isPendingResult else { return nil }
        let value = result.stringValue.trimmingCharacters(in: .whitespaces)
        guard !value.isEmpty, value != text else { return nil }
        return value
    }

    func results(for query: ParsedQuery) async -> [LauncherItem] {
        guard let value = answer(for: query.text) else { return [] }
        let copy = LauncherItem.Action(title: "Copy Result") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(value, forType: .string)
            return .done
        }
        return [LauncherItem(
            id: "\(id):\(query.text)",
            title: value,
            subtitle: query.text,
            icon: .tile(symbol: "equal", tint: .orange),
            primary: copy,
            command: nil,
            option: nil
        )]
    }
}
