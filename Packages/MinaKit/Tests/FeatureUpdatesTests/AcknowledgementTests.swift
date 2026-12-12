import Testing

@testable import FeatureUpdates

struct AcknowledgementTests {
    @Test func listsEveryBundledDependencyWithItsLicense() {
        #expect(Acknowledgement.all.map(\.name) == ["SwiftTerm", "MCP Swift SDK", "Yams"])
        #expect(Acknowledgement.swiftTerm.notice.contains("Miguel de Icaza"))
        #expect(Acknowledgement.yams.notice.contains("JP Simard"))
        #expect(Acknowledgement.mcpSwiftSDK.notice.contains("Apache License"))
    }

    @Test func reflowsHardWrappedParagraphsButKeepsCopyrightLines() {
        let text = """
            Copyright (c) 2019 A
            Copyright (c) 2020 B
              (https://b.example)

            Permission is hereby
            granted.
            """
        #expect(
            Acknowledgement.reflowed(text)
                == "Copyright (c) 2019 A\nCopyright (c) 2020 B (https://b.example)\n\nPermission is hereby granted.")
    }
}

struct ReleaseNotesTests {
    @Test func splitsHeadingsBulletsAndParagraphs() {
        #expect(
            ReleaseNotes.lines(of: "## New\n- One\n* Two\n\nThanks")
                == [.heading("New"), .bullet("One"), .bullet("Two"), .paragraph("Thanks")])
    }
}
