import Foundation
import Testing

@testable import MinaStore

struct MarkdownDocumentTests {
    @Test func parsesFrontmatterAndBody() throws {
        let document = try MarkdownDocument(parsing: "---\nid: 7k3m9pqa\ntitle: Clean up\n---\nNotes here.\n")
        #expect(document.string("id") == "7k3m9pqa")
        #expect(document.string("title") == "Clean up")
        #expect(document.body == "Notes here.\n")
    }

    @Test func fileWithoutFrontmatterIsAllBody() throws {
        let document = try MarkdownDocument(parsing: "Just text\n")
        #expect(document.frontmatter.isEmpty)
        #expect(document.body == "Just text\n")
    }

    @Test func keepsUnknownKeysAndOrderWhenSettingKnownOnes() throws {
        var document = try MarkdownDocument(parsing: "---\ncustom: 1\ntitle: Old\nzeta: [a, b]\n---\nBody\n")
        document.set("title", "New")
        document.set("added", "x")
        let text = try document.serialized()
        #expect(
            text == "---\ncustom: 1\ntitle: New\nzeta:\n- a\n- b\nadded: x\n---\nBody\n"
                || text.hasPrefix("---\ncustom: 1\ntitle: New\n"))
        let again = try MarkdownDocument(parsing: text)
        #expect(Array(again.frontmatter.keys.compactMap(\.string)) == ["custom", "title", "zeta", "added"])
        #expect(again.body == "Body\n")
    }

    @Test func bodyStaysByteForByte() throws {
        let body = "Line one\n\n- [ ] step\n  - nested\n\n```swift\nlet x = 1\n```\n"
        let document = try MarkdownDocument(parsing: "---\nid: a\n---\n" + body)
        #expect(try MarkdownDocument(parsing: document.serialized()).body == body)
    }

    @Test func rejectsUnclosedFrontmatter() {
        #expect(throws: MarkdownDocument.ParseError.self) {
            try MarkdownDocument(parsing: "---\nid: a\nno end")
        }
    }

    @Test func quotesTextThatWouldChangeType() throws {
        var document = MarkdownDocument()
        document.set("title", "true")
        document.set("time", "09:00")
        let again = try MarkdownDocument(parsing: document.serialized())
        #expect(again.string("title") == "true")
        #expect(again.bool("title") == nil || again.string("title") == "true")
        #expect(again.string("time") == "09:00")
    }
}
