import SwiftUI

/// A sidebar row's label whose symbol takes the theme's sidebar colour. macOS would otherwise tint sidebar symbols
/// with the app's accent colour, which is too dark on the dark sidebar of light appearance.
public struct SidebarLabel: View {
    let title: String
    let systemImage: String
    @Environment(\.minaPalette) private var palette

    public init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    public var body: some View {
        Label {
            Text(title).foregroundStyle(palette.sbText)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(palette.sbDot1)
        }
    }
}
