@testable import MarkdownView
import Testing

struct MarkdownRenderTemplateTests {
    @MainActor
    @Test("Prepared templates recreate local code and table controls")
    func preparedTemplatesRecreateLocalControls() throws {
        let content = MarkdownContent(markdown: """
        # Prepared document

        A paragraph with **emphasis** and [a link](https://example.com).

        ```swift
        let value = 42
        ```

        | Name | Value |
        | --- | ---: |
        | Answer | 42 |
        """)
        let source = MarkdownTextView()
        source.setContentImmediately(content)
        let template = try #require(source.currentRenderTemplate)
        let sourceControlIDs = source.contextViews.map(ObjectIdentifier.init)
        let expectedText = source.textLabelView.attributedText.string

        let target = MarkdownTextView()
        target.setContentImmediately(content, using: template)

        #expect(target.currentRenderTemplate === template)
        #expect(target.textLabelView.attributedText.string == expectedText)
        let sourceSize = source.boundingSize(for: 420)
        let targetSize = target.boundingSize(for: 420)
        #expect(abs(sourceSize.width - targetSize.width) < 0.001)
        #expect(abs(sourceSize.height - targetSize.height) < 0.001)
        #expect(target.contextViews.count == 2)
        #expect(target.contextViews.map(ObjectIdentifier.init) != sourceControlIDs)
        #expect(target.contextViews[0] is CodeView)
        #expect(target.contextViews[1] is TableView)
    }

    @MainActor
    @Test("Prepared templates do not retain source controls")
    func preparedTemplatesDoNotRetainSourceControls() throws {
        let content = MarkdownContent(markdown: """
        ```swift
        let value = 42
        ```
        """)
        let source = MarkdownTextView()
        source.setContentImmediately(content)
        let template = try #require(source.currentRenderTemplate)

        #expect(template.retainedContextViewCount == 0)
    }

    @MainActor
    @Test("An incompatible prepared template falls back to a full render")
    func incompatibleTemplateFallsBackToFullRender() throws {
        let firstContent = MarkdownContent(markdown: "First")
        let source = MarkdownTextView()
        source.setContentImmediately(firstContent)
        let firstTemplate = try #require(source.currentRenderTemplate)

        let secondContent = MarkdownContent(markdown: "Second")
        let target = MarkdownTextView()
        target.setContentImmediately(secondContent, using: firstTemplate)

        #expect(target.textLabelView.attributedText.string == "Second\n")
        #expect(target.currentRenderTemplate !== firstTemplate)
        #expect(target.currentRenderTemplate?.isCompatible(
            with: secondContent,
            theme: target.theme
        ) == true)
    }

    @MainActor
    @Test("Immediate replacement preserves its throttle subscriptions")
    func immediateReplacementPreservesThrottleSubscriptions() async throws {
        let view = MarkdownTextView()
        let subscriptionIDs = Set(view.cancellables.map(ObjectIdentifier.init))
        let pending = MarkdownContent(markdown: "Pending")
        let immediate = MarkdownContent(markdown: "Immediate")

        view.setContent(pending)
        view.setContentImmediately(immediate)
        try await Task.sleep(for: .milliseconds(100))

        #expect(Set(view.cancellables.map(ObjectIdentifier.init)) == subscriptionIDs)
        #expect(view.content === immediate)
        #expect(view.textLabelView.attributedText.string == "Immediate\n")
    }

    @MainActor
    @Test("View-relative drawing content does not produce a template")
    func viewRelativeDrawingContentDoesNotProduceTemplate() {
        let view = MarkdownTextView()
        view.setContentImmediately(MarkdownContent(markdown: """
        > A quotation

        ---
        """))

        #expect(view.currentRenderTemplate == nil)
    }
}
