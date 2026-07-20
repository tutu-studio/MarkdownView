import Foundation
import MarkdownParser

/// Immutable rendered Markdown structure that can be applied to multiple text
/// views while each view obtains its own interactive code and table controls.
@MainActor
public final class MarkdownRenderTemplate {
    fileprivate struct CodeAttachment {
        let language: String
        let content: String
        let highlightMap: CodeHighlighter.HighlightMap
        let renderedText: NSAttributedString
    }

    fileprivate struct TableAttachment {
        let contents: [[NSAttributedString]]
        let columnAlignments: [RawTableColumnAlignment]
    }

    fileprivate enum Attachment {
        case code(CodeAttachment)
        case table(TableAttachment)
    }

    fileprivate struct Placement {
        let range: NSRange
        let attachment: Attachment
    }

    private let content: MarkdownContent
    private let theme: MarkdownTheme
    fileprivate let document: NSAttributedString
    fileprivate let placements: [Placement]

    /// Approximate retained size suitable for bounded cache accounting.
    public let estimatedByteCount: Int

    var retainedContextViewCount: Int {
        var count = 0
        document.enumerateAttribute(
            .contextView,
            in: NSRange(location: 0, length: document.length)
        ) { value, _, _ in
            if value is PlatformView { count += 1 }
        }
        return count
    }

    init?(
        content: MarkdownContent,
        theme: MarkdownTheme,
        artifacts: TextBuilder.BuildResult
    ) {
        guard content.blocks.allSatisfy(Self.supportsTemplates) else { return nil }

        let document = artifacts.document.mutableCopy() as! NSMutableAttributedString
        var placements: [Placement] = []
        document.enumerateAttribute(
            .contextView,
            in: NSRange(location: 0, length: document.length)
        ) { value, range, _ in
            if let codeView = value as? CodeView {
                placements.append(Placement(
                    range: range,
                    attachment: .code(CodeAttachment(
                        language: codeView.language,
                        content: codeView.content,
                        highlightMap: codeView.highlightMap,
                        renderedText: codeView.textView.attributedText.copy() as! NSAttributedString
                    ))
                ))
                document.removeAttribute(.contextView, range: range)
            } else if let tableView = value as? TableView {
                placements.append(Placement(
                    range: range,
                    attachment: .table(TableAttachment(
                        contents: tableView.contents,
                        columnAlignments: tableView.columnAlignments
                    ))
                ))
                document.removeAttribute(.contextView, range: range)
            }
        }

        guard placements.count == artifacts.subviews.count else { return nil }
        self.content = content
        self.theme = theme
        self.document = document.copy() as! NSAttributedString
        self.placements = placements
        estimatedByteCount = max(
            1,
            self.document.length * 8
                + placements.reduce(into: 0) { size, placement in
                    switch placement.attachment {
                    case let .code(code):
                        size += code.content.utf8.count * 4 + code.renderedText.length * 8
                    case let .table(table):
                        size += table.contents.flatMap { $0 }.reduce(0) { $0 + $1.length * 8 }
                    }
                }
        )
    }

    /// Returns whether this template was prepared for exactly this content and theme.
    public func isCompatible(
        with content: MarkdownContent,
        theme: MarkdownTheme
    ) -> Bool {
        self.content === content && self.theme == theme
    }

    func build(
        content: MarkdownContent,
        theme: MarkdownTheme,
        viewProvider: ReusableViewProvider
    ) -> TextBuilder.BuildResult? {
        guard isCompatible(with: content, theme: theme) else { return nil }

        let document = document.mutableCopy() as! NSMutableAttributedString
        var subviews: [PlatformView] = []
        subviews.reserveCapacity(placements.count)

        for placement in placements {
            let contextView: PlatformView
            switch placement.attachment {
            case let .code(code):
                let codeView = viewProvider.acquireCodeView()
                let highlightKey = CodeHighlighter.current.key(
                    for: code.content,
                    language: code.language
                )
                let resolvedHighlightMap = content.highlightMaps[highlightKey]
                    ?? CodeHighlighter.current.cachedHighlightMap(for: highlightKey)
                    ?? code.highlightMap
                if resolvedHighlightMap == code.highlightMap {
                    codeView.setPreparedContent(
                        code.content,
                        language: code.language,
                        highlightMap: code.highlightMap,
                        renderedText: code.renderedText,
                        theme: theme
                    )
                } else {
                    codeView.theme = theme
                    codeView.language = code.language
                    codeView.highlightMap = resolvedHighlightMap
                    codeView.content = code.content
                }
                contextView = codeView
            case let .table(table):
                let tableView = viewProvider.acquireTableView()
                tableView.setTheme(theme)
                tableView.setContents(
                    table.contents,
                    columnAlignments: table.columnAlignments
                )
                contextView = tableView
            }
            document.addAttribute(
                .contextView,
                value: contextView,
                range: placement.range
            )
            subviews.append(contextView)
        }

        return TextBuilder.BuildResult(document: document, subviews: subviews)
    }

    private static func supportsTemplates(_ block: MarkdownBlockNode) -> Bool {
        switch block {
        case .thematicBreak, .blockquote:
            return false
        default:
            return block.children.allSatisfy(supportsTemplates)
        }
    }
}
