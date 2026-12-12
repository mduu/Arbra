import Foundation
import MinaCore

/// Where Mina keeps which calendars count as mine on this device (Mina's own settings, also read by the helper).
public enum CalendarChoice {
    /// Mina's settings domain; the helper reads it from outside the app.
    public static let defaultsSuite = "com.marcduerst.mina"
    /// The ids of the calendars that count as mine.
    public static let myCalendarsKey = "myCalendars"
    /// Set once the user picked calendars; until then every calendar that is not a subscription counts as mine.
    public static let chosenKey = "myCalendarsChosen"

    /// The calendars that count as mine: the user's pick, or before any pick every one that is not a subscription.
    public static func mine(in defaults: UserDefaults?, calendars: [CalendarInfo]) -> Set<String> {
        if defaults?.bool(forKey: chosenKey) == true {
            return Set(defaults?.stringArray(forKey: myCalendarsKey) ?? [])
        }
        let stored = Set(defaults?.stringArray(forKey: myCalendarsKey) ?? [])
        return stored.isEmpty ? Set(calendars.filter { !$0.isSubscribed }.map(\.id)) : stored
    }
}
