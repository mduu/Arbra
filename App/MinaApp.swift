import DesignSystem
import MinaCore
import SwiftUI

/// App entry point. The `App` target is the composition root: it wires the feature slices together.
@main
struct MinaApp: App {
    var body: some Scene {
        WindowGroup("Mina") {
            RootView()
                .frame(minWidth: 900, minHeight: 560)
        }
    }
}
