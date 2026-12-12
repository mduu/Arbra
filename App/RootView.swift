import SwiftUI

/// The main window: sidebar, list and detail (specs/ux_design.md §2). A skeleton until milestone M2.
struct RootView: View {
    private enum Entry: String, CaseIterable, Identifiable {
        case needsYou = "Needs you"
        case today = "Today"
        case scheduled = "Scheduled"
        case inbox = "Inbox"

        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .needsYou: "exclamationmark.bubble"
            case .today: "sun.max"
            case .scheduled: "calendar"
            case .inbox: "tray"
            }
        }
    }

    @State private var selection: Entry? = .today

    var body: some View {
        NavigationSplitView {
            List(Entry.allCases, selection: $selection) { entry in
                Label(entry.rawValue, systemImage: entry.symbol).tag(entry)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230)
        } detail: {
            ContentUnavailableView(
                selection?.rawValue ?? "Mina",
                systemImage: selection?.symbol ?? "sparkles",
                description: Text("Mina is being built. Tasks arrive with milestone M2.")
            )
        }
    }
}

#Preview {
    RootView()
}
