#if !os(macOS)
    import SwiftUI

    /// The Markdown editor on iOS: plain text for now, with the same interface as the Mac's styled editor.
    public struct MarkdownEditor: View {
        @Binding var text: String

        public init(text: Binding<String>, fontSize: CGFloat = 17) {
            _text = text
        }

        public var body: some View {
            TextEditor(text: $text)
                .font(.body)
                .scrollContentBackground(.hidden)
        }
    }
#endif
