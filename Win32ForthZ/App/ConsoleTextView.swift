//
//  ConsoleTextView.swift
//  Win32ForthZ
//
//  Public domain.
//
//  AppKit console editor with a protected engine-output prefix,
//  Return commits the line, Up/Down recall history.
//

import SwiftUI
import AppKit

struct ConsoleTextView: NSViewRepresentable {
    @Binding var text: String
    @FocusState.Binding var isFocused: Bool
    @Binding var pinCaretRequest: Int
    /// First UTF-16 index the user may edit (engine output is before this).
    var editableStartUTF16: Int
    var onReturnPressed: () -> Bool
    var onHistoryUp: () -> Void = {}
    var onHistoryDown: () -> Void = {}
    var onTextViewReady: (NSTextView) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor

        let textView = NSTextView()
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: scrollView.contentSize.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(
            width: scrollView.contentSize.width,
            height: .greatestFiniteMagnitude
        )
        scrollView.documentView = textView

        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.textColor = .textColor
        textView.backgroundColor = .textBackgroundColor
        textView.drawsBackground = true
        textView.string = text
        let end = (text as NSString).length
        textView.setSelectedRange(NSRange(location: end, length: 0))

        context.coordinator.textView = textView
        onTextViewReady(textView)
        DispatchQueue.main.async {
            scrollView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        context.coordinator.parent = self

        var shouldScroll = false
        var pinOnScroll = false
        let needsPinCaret = context.coordinator.lastHandledPinCaretRequest != pinCaretRequest
        if needsPinCaret {
            context.coordinator.lastHandledPinCaretRequest = pinCaretRequest
        }

        if textView.string != text {
            let oldString = textView.string
            let selected = textView.selectedRange()
            let end = (text as NSString).length
            let oldEnd = (oldString as NSString).length
            let isPrefixAppend = text.hasPrefix(oldString) && end > oldEnd

            context.coordinator.isProgrammaticUpdate = true
            if isPrefixAppend {
                let suffix = (text as NSString).substring(from: oldEnd)
                if let storage = textView.textStorage {
                    storage.beginEditing()
                    storage.replaceCharacters(in: NSRange(location: oldEnd, length: 0), with: suffix)
                    storage.endEditing()
                } else {
                    textView.string = text
                }
            } else {
                textView.string = text
            }
            context.coordinator.isProgrammaticUpdate = false

            if needsPinCaret || isPrefixAppend || selected.location >= oldEnd {
                textView.setSelectedRange(NSRange(location: end, length: 0))
                shouldScroll = true
                pinOnScroll = true
            } else if selected.location <= end {
                textView.setSelectedRange(selected)
                shouldScroll = true
            } else {
                textView.setSelectedRange(NSRange(location: end, length: 0))
                shouldScroll = true
                pinOnScroll = true
            }
            Self.resizeTextViewToFitContent(textView)
        } else if needsPinCaret {
            let end = (text as NSString).length
            textView.setSelectedRange(NSRange(location: end, length: 0))
            shouldScroll = true
            pinOnScroll = true
            Self.resizeTextViewToFitContent(textView)
        }

        if shouldScroll {
            Self.scheduleScrollToInsertionPoint(in: textView, pinCaret: pinOnScroll)
        }

        if isFocused, let window = scrollView.window, window.firstResponder !== textView {
            window.makeFirstResponder(textView)
        }
    }

    static func scheduleScrollToInsertionPoint(in textView: NSTextView, pinCaret: Bool = true) {
        scrollToEndNow(in: textView, pinCaret: pinCaret)
        DispatchQueue.main.async {
            scrollToEndNow(in: textView, pinCaret: pinCaret)
        }
    }

    static func scrollToEndNow(in textView: NSTextView, pinCaret: Bool = true) {
        resizeTextViewToFitContent(textView)
        if pinCaret {
            let end = (textView.string as NSString).length
            if end > 0 {
                textView.setSelectedRange(NSRange(location: end, length: 0))
            }
        }
        scrollToShowInsertionPoint(in: textView)
    }

    private static func resizeTextViewToFitContent(_ textView: NSTextView) {
        guard let layoutManager = textView.layoutManager,
              let textContainer = textView.textContainer else { return }
        layoutManager.ensureLayout(for: textContainer)
        let usedRect = layoutManager.usedRect(for: textContainer)
        var contentBottom = usedRect.maxY
        let extraRect = layoutManager.extraLineFragmentRect
        if extraRect.height > 0, layoutManager.extraLineFragmentTextContainer === textContainer {
            contentBottom = max(contentBottom, extraRect.maxY)
        }
        let inset = textView.textContainerInset
        let targetHeight = max(contentBottom + inset.height * 2,
                               textView.enclosingScrollView?.contentSize.height ?? 0)
        var frame = textView.frame
        if abs(frame.size.height - targetHeight) > 0.5 {
            frame.size.height = targetHeight
            textView.frame = frame
        }
    }

    private static func scrollToShowInsertionPoint(in textView: NSTextView) {
        guard let layoutManager = textView.layoutManager,
              let textContainer = textView.textContainer,
              let scrollView = textView.enclosingScrollView else { return }
        layoutManager.ensureLayout(for: textContainer)
        let range = textView.selectedRange()
        let length = (textView.string as NSString).length
        if range.location >= length {
            var contentBottom = layoutManager.usedRect(for: textContainer).maxY
            let extraRect = layoutManager.extraLineFragmentRect
            if extraRect.height > 0, layoutManager.extraLineFragmentTextContainer === textContainer {
                contentBottom = max(contentBottom, extraRect.maxY)
            }
            let origin = textView.textContainerOrigin
            let inset = textView.textContainerInset
            let documentBottom = contentBottom + origin.y + inset.height
            let docHeight = max(documentBottom, textView.frame.maxY)
            let clipView = scrollView.contentView
            let targetY = max(0, docHeight - clipView.bounds.height)
            if abs(clipView.bounds.origin.y - targetY) > 0.5 {
                clipView.scroll(to: NSPoint(x: 0, y: targetY))
                scrollView.reflectScrolledClipView(clipView)
            }
        } else if length > 0 {
            textView.scrollRangeToVisible(NSRange(location: range.location, length: max(range.length, 1)))
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ConsoleTextView
        weak var textView: NSTextView?
        var isProgrammaticUpdate = false
        var lastHandledPinCaretRequest = 0

        init(parent: ConsoleTextView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isProgrammaticUpdate, let textView else { return }
            parent.text = textView.string
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
            let minLoc = min(max(0, parent.editableStartUTF16), (textView.string as NSString).length)
            if affectedCharRange.location < minLoc {
                return false
            }
            return true
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                return parent.onReturnPressed()
            }
            if commandSelector == #selector(NSResponder.moveUp(_:)) {
                parent.onHistoryUp()
                return true
            }
            if commandSelector == #selector(NSResponder.moveDown(_:)) {
                parent.onHistoryDown()
                return true
            }

            let minLoc = min(max(0, parent.editableStartUTF16), (textView.string as NSString).length)
            let sel = textView.selectedRange()
            let caretInInputLine = sel.length == 0 && sel.location >= minLoc
            if caretInInputLine {
                if commandSelector == #selector(NSResponder.moveLeft(_:))
                    || commandSelector == #selector(NSResponder.moveBackward(_:)) {
                    if sel.location <= minLoc {
                        return true
                    }
                    textView.setSelectedRange(NSRange(location: sel.location - 1, length: 0))
                    return true
                }
                if commandSelector == #selector(NSResponder.moveWordLeft(_:))
                    || commandSelector == #selector(NSResponder.moveWordBackward(_:))
                    || commandSelector == #selector(NSResponder.moveToBeginningOfLine(_:))
                    || commandSelector == #selector(NSResponder.moveToLeftEndOfLine(_:))
                    || commandSelector == #selector(NSResponder.moveToBeginningOfParagraph(_:))
                    || commandSelector == #selector(NSResponder.pageUp(_:))
                    || commandSelector == #selector(NSResponder.moveToBeginningOfDocument(_:)) {
                    textView.setSelectedRange(NSRange(location: minLoc, length: 0))
                    return true
                }
            }
            return false
        }
    }
}
