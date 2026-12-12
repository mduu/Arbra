import Testing

@testable import MinaCore

struct PickupRetryTests {
    /// Regression: a failed pickup was started again on every reload.
    @Test func failedPickupWaitsUntilTheTaskChanges() {
        let task = TaskItem(title: "Clean up", run: true)
        #expect(PickupRules.mayRetry(task, failedAs: nil))
        #expect(!PickupRules.mayRetry(task, failedAs: task))
        var changed = task
        changed.body = "Use the other repository."
        #expect(PickupRules.mayRetry(changed, failedAs: task))
    }
}
