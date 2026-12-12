import MinaCore
import SwiftUI

/// The confirmations for deleting a list (its tasks move to the Inbox or go with it) and a group (its lists stay).
struct DeleteListDialogs: ViewModifier {
    let model: AppModel
    @Binding var list: TaskList?
    @Binding var group: ListGroup?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                "Delete “\(list?.title ?? "")”?",
                isPresented: Binding(get: { list != nil }, set: { if !$0 { list = nil } }),
                presenting: list
            ) { list in
                if hasTasks(list) {
                    Button("Move Tasks to Inbox") { model.deleteList(list, movingTasksTo: .inbox) }
                        .keyboardShortcut(.defaultAction)
                    Button("Delete List and Tasks", role: .destructive) { model.deleteList(list, movingTasksTo: nil) }
                } else {
                    Button("Delete", role: .destructive) { model.deleteList(list, movingTasksTo: nil) }
                }
                Button("Cancel", role: .cancel) {}
            } message: { list in
                Text(
                    hasTasks(list)
                        ? "The list has tasks. Move them to the Inbox, or delete them with the list."
                        : "The list is empty.")
            }
            .confirmationDialog(
                "Delete the group “\(group?.title ?? "")”?",
                isPresented: Binding(get: { group != nil }, set: { if !$0 { group = nil } }), presenting: group
            ) { group in
                Button("Delete Group", role: .destructive) { model.deleteGroup(group) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("Its lists stay, without a group.")
            }
    }

    private func hasTasks(_ list: TaskList) -> Bool {
        !model.snapshot.tasks(in: .list(list.id)).isEmpty
    }
}
