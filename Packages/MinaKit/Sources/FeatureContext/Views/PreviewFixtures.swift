import MinaCore

/// Fixture data for the previews of this slice.
enum ContextFixtures {
    static let payments = KnowledgeTopic(
        title: "Payments", summary: "Checkout, refunds, providers.", folder: "payments")
    static let feed = KnowledgeTopic(title: "Feed", summary: "Ranking and the feed service.", folder: "feed")
    static let hosts = [HostChoice(id: "h7pc3m2a", name: "Studio Mac"), HostChoice(id: "m4qk8z2t", name: "MacBook")]

    static let team = ContextItem(
        name: "Team", host: "h7pc3m2a",
        run: RunSettings(allowed: true, tools: ["Read", "Grep", "Bash(git *)"], mcp: ["monitoring"], limitMinutes: 30),
        repositories: [
            RepositoryRef(github: "example/feed-service", working: true),
            RepositoryRef(github: "example/shared-contracts"),
            RepositoryRef(path: "~/Dev/Git/scratch"),
        ],
        knowledge: [payments.id], documents: ["~/Documents/Specs/feed-ranking.pdf"],
        body: "We own the feed and its ranking. Pull requests need one review from the team.")

    static let personal = ContextItem(name: "Personal", local: true)
}
