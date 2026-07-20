//
//  MarkdownTextView+Private.swift
//  MarkdownView
//
//  Created by 秋星桥 on 7/9/25.
//

import Combine
import Foundation
import Litext

extension MarkdownTextView {
    func resetCombine() {
        cancellables.forEach { $0.cancel() }
        cancellables.removeAll()

        NotificationCenter.default
            .publisher(for: CodeHighlighter.highlightDidUpdateNotification)
            .sink { [weak self] _ in
                guard let self else { return }
                use(content)
            }
            .store(in: &cancellables)
    }

    func setupCombine() {
        resetCombine()
        if let throttleInterval {
            contentSubject
                .throttle(for: .seconds(throttleInterval), scheduler: DispatchQueue.main, latest: true)
                .sink { [weak self] update in self?.apply(update) }
                .store(in: &cancellables)
        } else {
            contentSubject
                .sink { [weak self] update in self?.apply(update) }
                .store(in: &cancellables)
        }
    }

    private func apply(_ update: MarkdownContentUpdate) {
        guard update.generation == contentGeneration else { return }
        use(update.content)
    }

    func use(
        _ content: MarkdownContent,
        renderTemplate: MarkdownRenderTemplate? = nil
    ) {
        assert(Thread.isMainThread)
        self.content = content
        // due to a bug in model gemini-flash
        // there might be a large of unknown empty whitespace inside the table
        // thus we hereby call the autoreleasepool to avoid large memory consumption
        autoreleasepool { updateTextExecute(using: renderTemplate) }

        #if canImport(UIKit)
            layoutIfNeeded()
        #elseif canImport(AppKit)
            layoutSubtreeIfNeeded()
        #endif
    }
}
