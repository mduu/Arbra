import MinaCore
import SwiftUI

/// A setting that is inherited unless set here: "Inherit (Off — from the list)", "On", "Off". Shows where the
/// inherited value comes from (the explorable rule).
public struct InheritedBoolPicker: View {
    let title: String
    let value: Bool?
    let inherited: InheritedValue<Bool>
    let help: String
    let onChange: (Bool?) -> Void

    public init(
        _ title: String, value: Bool?, inherited: InheritedValue<Bool>, help: String,
        onChange: @escaping (Bool?) -> Void
    ) {
        self.title = title
        self.value = value
        self.inherited = inherited
        self.help = help
        self.onChange = onChange
    }

    public var body: some View {
        Picker(title, selection: Binding(get: { Choice(value) }, set: { onChange($0.value) })) {
            Text(Self.inheritLabel(inherited)).tag(Choice.inherit)
            Text("On").tag(Choice.on)
            Text("Off").tag(Choice.off)
        }
        .help(help)
    }

    /// "Inherit (Off — from Settings)".
    public static func inheritLabel(_ inherited: InheritedValue<Bool>) -> String {
        "Inherit (\(inherited.value ? "On" : "Off") — \(inherited.origin.label))"
    }

    private enum Choice: Hashable {
        case inherit, on, off

        init(_ value: Bool?) {
            switch value {
            case nil: self = .inherit
            case true?: self = .on
            case false?: self = .off
            }
        }

        var value: Bool? {
            switch self {
            case .inherit: nil
            case .on: true
            case .off: false
            }
        }
    }
}

#Preview {
    Form {
        InheritedBoolPicker(
            "Remote Control", value: nil, inherited: InheritedValue(value: false, origin: .settings),
            help: "Start sessions with Claude Code's Remote Control", onChange: { _ in })
    }
    .formStyle(.grouped)
    .frame(width: 420)
}
