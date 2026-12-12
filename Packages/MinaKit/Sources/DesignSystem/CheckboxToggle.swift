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
            CircleCheckbox(configuration: configuration)
        }
    }

    /// The circle in theme colours (a style cannot read the environment itself).
    private struct CircleCheckbox: View {
        let configuration: ToggleStyleConfiguration
        @Environment(\.minaPalette) private var palette

        var body: some View {
            Button {
                configuration.isOn.toggle()
            } label: {
                HStack {
                    Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                        .imageScale(.large)
                        .foregroundStyle(configuration.isOn ? palette.primary : palette.text2)
                        .contentTransition(.symbolEffect(.replace))
                    configuration.label
                }
            }
            .buttonStyle(.plain)
        }
    }
#endif
