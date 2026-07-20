//
//  MarkdownTextView+Update.swift
//  MarkdownView
//
//  Created by 秋星桥 on 7/9/25.
//

import CoreText
import Litext

#if canImport(UIKit)
    import UIKit

    extension MarkdownTextView {
        func updateTextExecute(using renderTemplate: MarkdownRenderTemplate? = nil) {
            assert(Thread.isMainThread)

            var oldViews: Set<UIView> = .init()
            for view in contextViews {
                oldViews.insert(view)
                if let view = view as? CodeView {
                    viewProvider.stashCodeView(view)
                    continue
                }
                if let view = view as? TableView {
                    viewProvider.stashTableView(view)
                    continue
                }
                assertionFailure()
            }

            viewProvider.reorderViews(matching: contextViews)
            contextViews.removeAll()

            let artifacts: TextBuilder.BuildResult
            if let prepared = renderTemplate?.build(
                content: content,
                theme: theme,
                viewProvider: viewProvider
            ) {
                artifacts = prepared
                currentRenderTemplate = renderTemplate
            } else {
                artifacts = TextBuilder.build(view: self, viewProvider: viewProvider)
                currentRenderTemplate = MarkdownRenderTemplate(
                    content: content,
                    theme: theme,
                    artifacts: artifacts
                )
            }
            textLabelView.attributedText = artifacts.document
            contextViews = artifacts.subviews

            for view in artifacts.subviews {
                if let view = view as? CodeView {
                    view.textView.delegate = self
                }
                if let view = view as? TableView {
                    view.textSelectionDelegate = self
                }
            }

            for goneView in oldViews where !artifacts.subviews.contains(goneView) {
                goneView.removeFromSuperview()
            }

            textLabelView.setNeedsLayout()
            setNeedsLayout()

            textLabelView.setNeedsDisplay()
            setNeedsDisplay()
        }
    }

#elseif canImport(AppKit)
    import AppKit

    extension MarkdownTextView {
        func updateTextExecute(using renderTemplate: MarkdownRenderTemplate? = nil) {
            assert(Thread.isMainThread)

            var oldViews: Set<NSView> = .init()
            for view in contextViews {
                oldViews.insert(view)
                if let view = view as? CodeView {
                    viewProvider.stashCodeView(view)
                    continue
                }
                if let view = view as? TableView {
                    viewProvider.stashTableView(view)
                    continue
                }
                assertionFailure()
            }

            viewProvider.reorderViews(matching: contextViews)
            contextViews.removeAll()

            let artifacts: TextBuilder.BuildResult
            if let prepared = renderTemplate?.build(
                content: content,
                theme: theme,
                viewProvider: viewProvider
            ) {
                artifacts = prepared
                currentRenderTemplate = renderTemplate
            } else {
                artifacts = TextBuilder.build(view: self, viewProvider: viewProvider)
                currentRenderTemplate = MarkdownRenderTemplate(
                    content: content,
                    theme: theme,
                    artifacts: artifacts
                )
            }
            textLabelView.attributedText = artifacts.document
            contextViews = artifacts.subviews

            for view in artifacts.subviews {
                if let view = view as? CodeView {
                    view.textView.delegate = self
                }
                if let view = view as? TableView {
                    view.textSelectionDelegate = self
                }
            }

            for goneView in oldViews where !artifacts.subviews.contains(goneView) {
                goneView.removeFromSuperview()
            }

            textLabelView.needsLayout = true
            needsLayout = true

            textLabelView.needsDisplay = true
            needsDisplay = true
        }
    }
#endif
