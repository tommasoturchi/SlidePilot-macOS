//
//  NotesTextView.swift
//  SlidePilot
//
//  Created by Pascal Braband on 24.05.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa

class NotesTextView: NSTextView {
    
    var responderDelegate: TextViewResponderDelegate?
    
    /** Which notes the view shows and edits. */
    enum Kind {
        /** The notes of the current slide. */
        case slide
        /** The notes of the current column, in a deck with stacks. */
        case column
    }
    
    var kind: Kind = .slide {
        didSet {
            reloadContent()
        }
    }
    
    /** The page, whose notes are edited: the page of the slide's notes, or the first page of the column. Fixed while a page is shown, so that typing keeps editing the same notes. */
    private(set) var editedPage: Int?
    
    /** Shown while there are no notes. */
    var placeholder: String? {
        didSet {
            needsDisplay = true
        }
    }
    
    /** Whether the view changes the font size of all notes, when the text should get bigger or smaller. */
    var changesFontSize = true
    
    /** Called after the view changed the font size of all notes. */
    var fontSizeDidChange: ((CGFloat) -> Void)?
    
    /** The view, whose font is used for typing into empty notes, so that all notes look the same. */
    weak var fontSource: NSTextView?
    
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    func setup() {
        self.isRichText = true
        self.importsGraphics = false
        self.allowsUndo = true
        
        // Subscribe to changes (where content should be changed)
        DocumentController.subscribeNewNotes(target: self, action: #selector(didCreateNewNotes(_:)))
        DocumentController.subscribeDidOpenNotes(target: self, action: #selector(didOpenNotes(_:)))
        PageController.subscribe(target: self, action: #selector(pageDidChange(_:)))
        SlideMapController.subscribe(target: self, action: #selector(pageDidChange(_:)))
        
        // Subscribe to format changes
        TextFormatController.subscribeIncreaseFontSize(target: self, action: #selector(didIncreaseFontSize(_:)))
        TextFormatController.subscribeDecreaseFontSize(target: self, action: #selector(didDecreaseFontSize(_:)))
        
        reloadContent()
    }
    
    
    override func didChangeText() {
        super.didChangeText()
        
        // Show or hide the placeholder
        needsDisplay = true
        
        guard let page = editedPage else { return }
        let notes = self.attributedString().copy() as! NSAttributedString
        switch kind {
        case .slide:
            _ = DocumentController.notesDocument?.set(notes: notes, on: page)
        case .column:
            _ = DocumentController.notesDocument?.set(columnNotes: notes, forColumnStartingAt: page)
        }
    }
    
    
    func reloadContent() {
        // Reset undo manager
        self.undoManager?.removeAllActions()
        
        // Reload the contents in the textview with the current page and the current notes document
        // Restore font color and size
        let previousColor = self.textColor
        //let previousFont = self.font
        
        guard let notesDocument = DocumentController.notesDocument,
            PageController.currentPage < notesDocument.contents.count else {
            editedPage = nil
            return
        }
        
        // In a deck with stacks, the steps of a slide share its notes, and a column can have notes of its own
        let map = SlideMapController.map
        let notes: NSAttributedString
        switch kind {
        case .slide:
            editedPage = notesDocument.notesPage(forPage: PageController.currentPage, in: map)
            notes = notesDocument.contents[editedPage!]
        case .column:
            editedPage = NotesDocument.columnNotesPage(forPage: PageController.currentPage, in: map)
            notes = editedPage.flatMap { notesDocument.columnNotes[$0] } ?? NSAttributedString()
        }
        self.textStorage?.setAttributedString(notes)
        
        if notes.length == 0, let font = fontSource?.font {
            self.font = font
        }
        
        self.textColor = previousColor
        //self.font = previousFont
        
        needsDisplay = true
    }
    
    
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        guard let placeholder = placeholder, string.isEmpty else { return }
        let attributes: [NSAttributedString.Key: Any] = [.font: font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize),
                                                         .foregroundColor: NSColor(white: 1.0, alpha: 0.35)]
        let origin = NSPoint(x: textContainerOrigin.x + (textContainer?.lineFragmentPadding ?? 0), y: textContainerOrigin.y)
        (placeholder as NSString).draw(at: origin, withAttributes: attributes)
    }
    
    
    @objc func didCreateNewNotes(_ notification: Notification) {
        reloadContent()
    }
    
    
    @objc func didOpenNotes(_ notification: Notification) {
        reloadContent()
    }
    
    
    @objc func pageDidChange(_ notification: Notification) {
        reloadContent()
    }
    
    
    
    
    // MARK: - Modify
    
    func increaseFontSize() {
        guard let currentFontSize = self.font?.pointSize else { return }
        setFontSize(currentFontSize + 1.0)
    }
    
    
    func decreaseFontSize() {
        guard let currentFontSize = self.font?.pointSize else { return }
        setFontSize(currentFontSize - 1.0)
    }
    
    
    func setFontSize(_ fontSize: CGFloat) {
        self.font = NSFont.systemFont(ofSize: fontSize)
        DocumentController.notesDocument?.setFontSize(to: fontSize)
        fontSizeDidChange?(fontSize)
    }
    
    
    
    
    // MARK: - Controllers
    
    @objc func didIncreaseFontSize(_ notification: Notification) {
        guard changesFontSize else { return }
        increaseFontSize()
    }
    
    
    @objc func didDecreaseFontSize(_ notification: Notification) {
        guard changesFontSize else { return }
        decreaseFontSize()
    }
    
    
    
    
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 && event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
            self.window?.makeFirstResponder(nil)
        } else {
            super.keyDown(with: event)
        }
    }
    

    override func becomeFirstResponder() -> Bool {
        let shouldBecomeFirstResponder = super.becomeFirstResponder()
        if shouldBecomeFirstResponder {
            responderDelegate?.didBecomeFirstResponder()
        }
        return shouldBecomeFirstResponder
    }


    override func resignFirstResponder() -> Bool {
        let shouldResignFirstResponder = super.resignFirstResponder()
        if shouldResignFirstResponder {
            responderDelegate?.didResignFirstResponder()
        }
        return shouldResignFirstResponder
    }
}




protocol TextViewResponderDelegate {
    func didBecomeFirstResponder()
    func didResignFirstResponder()
}
