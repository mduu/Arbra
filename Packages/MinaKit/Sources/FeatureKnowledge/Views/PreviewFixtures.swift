import MinaCore

/// Fixture data for the previews of this slice.
enum KnowledgeFixtures {
    static let refunds = KnowledgePage(
        title: "Refunds", summary: "How refunds flow from the shop to the payment provider and back.",
        tags: ["process"], related: ["providers"], updated: .day(year: 2026, month: 12, day: 2), fileName: "refunds",
        body: "A refund starts in the shop's back office …")
    static let providers = KnowledgePage(
        title: "Providers", summary: "Which provider handles which country.", fileName: "providers",
        body: "Two providers, split by country.")
    static let retries = MemoryEntry(
        date: .day(year: 2026, month: 12, day: 9), source: ItemID("7k3m9pqa"),
        summary: "Refund retries are capped at three; more caused duplicate payouts.",
        fileName: "2026-12-09-refund-retries", body: "Found while fixing the retry job …")

    static let payments = KnowledgeTopic(
        title: "Payments", summary: "The payment domain my team owns: checkout, refunds, providers.", tags: ["domain"],
        folder: "payments", pages: [refunds, providers], memory: [retries])
    static let feed = KnowledgeTopic(title: "Feed", summary: "Ranking and the feed service.", folder: "feed")
}
