import Foundation

/// Where an inherited setting got its value (the explorable rule: inherited values show their origin).
public enum SettingOrigin: String, Sendable, Equatable {
    case task, list, group, settings, standard

    /// "from the list", for the "Off — from the list" labels.
    public var label: String {
        switch self {
        case .task: "set here"
        case .list: "from the list"
        case .group: "from the group"
        case .settings: "from Settings"
        case .standard: "default"
        }
    }
}

/// A value resolved along task → list → group → settings, with where it came from.
public struct InheritedValue<Value: Sendable & Equatable>: Sendable, Equatable {
    public var value: Value
    public var origin: SettingOrigin

    public init(value: Value, origin: SettingOrigin) {
        self.value = value
        self.origin = origin
    }

    /// The first level that sets a value, else the standard value.
    public static func resolve(task: Value?, list: Value?, group: Value?, settings: Value?, standard: Value)
        -> InheritedValue
    {
        if let task { return InheritedValue(value: task, origin: .task) }
        if let list { return InheritedValue(value: list, origin: .list) }
        if let group { return InheritedValue(value: group, origin: .group) }
        if let settings { return InheritedValue(value: settings, origin: .settings) }
        return InheritedValue(value: standard, origin: .standard)
    }
}
