import SwiftUI

/// App entry point. The `App` target is the composition root: it wires the feature slices together.
@main
struct MinaApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup("Mina") {
            RootView(model: model)
                .frame(minWidth: 900, minHeight: 560)
                .task { await model.start() }
        }
    }
}
