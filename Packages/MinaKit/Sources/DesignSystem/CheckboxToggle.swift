import SwiftUI

extension View {
    /// A checkbox: the system one on the Mac, a tappable circle on iOS (which has no checkbox style).
    public func checkboxToggle() -> some View {
        #if os(macOS)
            toggleStyle(.checkbox)
        #else
            toggleStyle(CircleCheckboxStyle())
        #endif
    }
}

#if !os(macOS)
    /// A checkbox for iOS: a circle that fills when on.
    struct CircleCheckboxStyle: ToggleStyle {
        func makeBody(configuration: Configuration) -> some View {
            Button {
                configuration.isOn.toggle()
            } label: {
                HStack {
                    Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                        .imageScale(.large)
                        .foregroundStyle(configuration.isOn ? Color.accentColor : Color.secondary)
                        .contentTransition(.symbolEffect(.replace))
                    configuration.label
                }
            }
            .buttonStyle(.plain)
        }
    }
#endif
