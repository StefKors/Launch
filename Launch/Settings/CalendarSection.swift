import SwiftUI

/// When the next event appears in the menu bar.
struct CalendarSection: View {
    @Bindable var calendar: CalendarStore

    var body: some View {
        Section("Calendar") {
            Picker("Show events in the menu bar", selection: $calendar.leadTimeMinutes) {
                ForEach(CalendarAgenda.leadTimeChoices, id: \.self) { minutes in
                    Text(label(for: minutes)).tag(minutes)
                }
            }
        }
    }

    private func label(for minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide)) + " before"
    }
}
