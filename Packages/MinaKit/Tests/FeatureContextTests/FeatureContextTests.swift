import MinaCore
import Testing

@testable import FeatureContext

@Suite struct GitHubRepositoryTests {
    @Test(arguments: [
        "owner/repo", " owner/repo \n", "https://github.com/owner/repo", "https://github.com/owner/repo.git",
        "https://github.com/owner/repo/", "https://www.github.com/owner/repo/tree/main", "http://github.com/owner/repo",
        "github.com/owner/repo", "git@github.com:owner/repo.git", "ssh://git@github.com/owner/repo.git",
        "https://github.com/owner/repo?tab=readme",
    ])
    func parsesOwnerAndRepository(_ text: String) {
        #expect(GitHubRepository.parse(text) == "owner/repo")
    }

    @Test func keepsDotsAndUnderscoresInNames() {
        #expect(GitHubRepository.parse("my-org/my_repo.swift") == "my-org/my_repo.swift")
    }

    @Test(arguments: [
        "", "owner", "owner/", "/repo", "owner/repo/extra", "https://gitlab.com/owner/repo", "https://github.com/owner",
        "git@gitlab.com:owner/repo.git", "own er/repo", "owner/re po", "-owner/repo", "owner/..", "~/Dev/Git/repo",
    ])
    func rejectsAnythingElse(_ text: String) {
        #expect(GitHubRepository.parse(text) == nil)
    }
}

@Suite struct ContextEditingTests {
    @Test func splitsLinesAndDropsEmptyOnes() {
        #expect(ContextEditing.lines("Read\n  Grep \n\nBash(git *)\n") == ["Read", "Grep", "Bash(git *)"])
    }

    @Test func firstRepositoryBecomesTheWorkingOne() {
        let first = ContextEditing.adding(RepositoryRef(github: "a/b"), to: [])
        #expect(first.map(\.working) == [true])
        let second = ContextEditing.adding(RepositoryRef(path: "~/x"), to: first)
        #expect(second.map(\.working) == [true, false])
    }

    @Test func addingADuplicateChangesNothing() {
        let repositories = [RepositoryRef(github: "a/b", working: true)]
        #expect(ContextEditing.adding(RepositoryRef(github: "a/b"), to: repositories) == repositories)
    }

    @Test func atMostOneWorkingRepository() {
        let repositories = [RepositoryRef(github: "a/b", working: true), RepositoryRef(github: "c/d")]
        let moved = ContextEditing.togglingWorking("gh:c/d", in: repositories)
        #expect(moved.map(\.working) == [false, true])
        let cleared = ContextEditing.togglingWorking("gh:c/d", in: moved)
        #expect(cleared.map(\.working) == [false, false])
    }

    @Test func summaryNamesWorkingRepositoryTopicsAndHost() {
        let context = ContextItem(
            name: "Team", host: "h7pc3m2a",
            repositories: [RepositoryRef(github: "example/feed", working: true), RepositoryRef(github: "example/x")],
            knowledge: [.random(), .random()])
        #expect(
            ContextEditing.summary(of: context, hostNames: ["h7pc3m2a": "Studio"]) == "example/feed · 2 topics · Studio"
        )
        #expect(ContextEditing.summary(of: context, hostNames: [:]) == "example/feed · 2 topics · h7pc3m2a")
    }

    @Test func summaryOfAnEmptyContext() {
        #expect(ContextEditing.summary(of: ContextItem(name: "New"), hostNames: [:]) == "Nothing set yet")
        let one = ContextItem(name: "One", knowledge: [.random()])
        #expect(ContextEditing.summary(of: one, hostNames: [:]) == "1 topic")
    }
}
