import Testing

@testable import MinaCore

struct ItemIDTests {
    @Test func acceptsValidID() {
        #expect(ItemID("7k3m9pqa")?.rawValue == "7k3m9pqa")
    }

    @Test func lowercasesUpperCase() {
        #expect(ItemID("7K3M9PQA")?.rawValue == "7k3m9pqa")
    }

    @Test(arguments: ["", "7k3m9pq", "7k3m9pqab", "7k3m9pqi", "7k3m9pql", "7k3m9pqo", "7k3m9pqu", "7k3m9pq-"])
    func rejectsInvalidID(_ text: String) {
        #expect(ItemID(text) == nil)
    }

    @Test func randomIDsAreValidAndDistinct() {
        let ids = (0..<500).map { _ in ItemID.random() }
        #expect(ids.allSatisfy { ItemID($0.rawValue) != nil })
        #expect(Set(ids).count == ids.count)
    }

    @Test func randomIsDeterministicWithSeededGenerator() {
        var first = SeededGenerator(seed: 42)
        var second = SeededGenerator(seed: 42)
        #expect(ItemID.random(using: &first) == ItemID.random(using: &second))
    }
}

/// A small deterministic generator for tests (SplitMix64).
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
