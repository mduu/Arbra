import Testing

@testable import MinaCore

struct EditMergeTests {
    /// Regression: on iOS a note typed less than 0.6 s before flagging the task was lost.
    @Test func flaggingKeepsTheTypedNote() {
        let written = TaskItem(title: "Review", body: "old")
        var typing = written
        typing.body = "old and new"
        var flagged = written
        flagged.flagged = true
        let merged = EditMerge.task(flagged, written: written, waiting: typing)
        #expect(merged.flagged)
        #expect(merged.body == "old and new")
        #expect(EditMerge.task(flagged, written: written, waiting: nil) == flagged)
    }

    /// Regression: text typed and then taken back (undo) came back from the waiting write.
    @Test func undoToTheWrittenTextWins() {
        let written = TaskItem(title: "Review", body: "old")
        var typing = written
        typing.body = "old and new"
        #expect(EditMerge.task(written, written: written, waiting: typing).body == "old")
    }

    @Test func pageKeepsBothEdits() {
        let written = KnowledgePage(title: "Refunds", fileName: "refunds", body: "old")
        var typing = written
        typing.body = "new body"
        var renamed = written
        renamed.title = "Refunds and returns"
        let merged = EditMerge.page(renamed, written: written, waiting: typing)
        #expect(merged.title == "Refunds and returns")
        #expect(merged.body == "new body")
    }
}
