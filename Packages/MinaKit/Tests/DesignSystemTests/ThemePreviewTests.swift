import Foundation
import Testing

/// `specs/design/themes.html` embeds a copy of `themes.json` so it opens without a server; this keeps the two equal.
struct ThemePreviewTests {
    @Test func previewEmbedsTheCurrentThemes() throws {
        let design = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../../specs/design").standardized
        let json = try Data(contentsOf: design.appending(path: "themes.json"))
        let html = try String(contentsOf: design.appending(path: "themes.html"), encoding: .utf8)
        let line = try #require(html.split(separator: "\n").first { $0.contains("const DATA = ") })
        let embedded = line.drop { $0 != "{" }.reversed().drop { $0 != "}" }.reversed()
        let expected = try JSONSerialization.jsonObject(with: json) as? NSDictionary
        let actual = try JSONSerialization.jsonObject(with: Data(String(embedded).utf8)) as? NSDictionary
        #expect(expected != nil && expected == actual, "Update the DATA line in themes.html after changing themes.json")
    }
}
