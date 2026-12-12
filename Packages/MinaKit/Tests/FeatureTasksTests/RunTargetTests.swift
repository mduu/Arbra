import MinaCore
import Testing

@testable import FeatureTasks

struct RunTargetTests {
    @Test func namesTheHostOrSaysWhatIsMissing() {
        let allowing = ContextItem(name: "Site", host: "h1", run: RunSettings(allowed: true))
        let blocking = ContextItem(name: "Site", host: "h1")
        let unhosted = ContextItem(name: "Notes")
        func target(_ item: ContextItem) -> RunTarget {
            RunTarget(
                effective: [ContextResolver.Effective(id: item.id, origin: .list)], contexts: [item.id: item],
                hostNames: ["h1": "MacBook"])
        }
        #expect(target(allowing) == .host("MacBook"))
        #expect(target(blocking) == .notAllowed("MacBook"))
        #expect(target(unhosted) == .noHost)
        #expect(target(allowing).isReady && !target(blocking).isReady)
    }
}
