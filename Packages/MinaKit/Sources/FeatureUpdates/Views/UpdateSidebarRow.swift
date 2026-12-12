import DesignSystem
import SwiftUI

/// A quiet sidebar line announcing a new version (pure): tapping it opens the update card again.
public struct UpdateSidebarRow: View {
    let version: String
    let open: () -> Void
    @Environment(\.minaPalette) private var palette

    public init(version: String, open: @escaping () -> Void) {
        self.version = version
        self.open = open
    }

    public var body: some View {
        Button(action: open) {
            Label {
                Text("Mina \(version) is available")
            } icon: {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(palette.sbDot1)
            }
        }
        .buttonStyle(.plain)
        .font(.caption)
        .foregroundStyle(palette.sbText)
        .help("Show what's new and install the update")
    }
}

#Preview("Update in the sidebar") {
    UpdateSidebarRow(version: "0.2.0", open: {})
        .padding()
        .minaTheme(.default)
}
