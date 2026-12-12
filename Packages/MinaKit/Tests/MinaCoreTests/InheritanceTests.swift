import Testing

@testable import MinaCore

struct InheritanceTests {
    @Test func firstSetLevelWins() {
        #expect(
            InheritedValue.resolve(task: nil, list: nil, group: nil, settings: nil, standard: false)
                == .init(value: false, origin: .standard))
        #expect(
            InheritedValue.resolve(task: nil, list: nil, group: true, settings: false, standard: false)
                == .init(value: true, origin: .group))
        #expect(
            InheritedValue.resolve(task: false, list: true, group: true, settings: true, standard: false)
                == .init(value: false, origin: .task))
        #expect(
            InheritedValue.resolve(task: nil, list: nil, group: nil, settings: true, standard: false).origin.label
                == "from Settings")
    }
}
