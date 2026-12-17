//
//  NotesEditorTests.swift
//  SlidePilotTests
//

import XCTest
import PDFKit
@testable import SlidePilot

class NotesEditorTests: XCTestCase {
    
    private var notes: NotesDocument!
    
    /** The tests run in the app, so the presenter's own preference is restored afterwards. */
    private let usePageLabelsKey = PreferencesController.Keys.usePageLabelsForNavigation.rawValue
    private var storedUsePageLabels: Any?
    
    
    override func setUpWithError() throws {
        storedUsePageLabels = UserDefaults.standard.object(forKey: usePageLabelsKey)
        PreferencesController.setUsePageLabelsForNavigation(true, sender: self)
    }
    
    
    override func tearDownWithError() throws {
        UserDefaults.standard.set(storedUsePageLabels, forKey: usePageLabelsKey)
        let placeholder = PDFDocument()
        placeholder.insert(PDFPage(), at: 0)
        DocumentController.setDocument(placeholder, sender: self)
        DocumentController.createNewNotesDocument(sender: self)
    }
    
    
    /** Opens a fixture with empty notes. */
    private func open(_ name: String) throws {
        let url = try XCTUnwrap(Bundle(for: NotesEditorTests.self).url(forResource: name, withExtension: "pdf"))
        let document = try XCTUnwrap(PDFDocument(url: url))
        DocumentController.setDocument(document, sender: self)
        notes = NotesDocument(pageCount: document.pageCount)
        DocumentController.didOpenNotes(document: notes, sender: self)
        PageController.selectPage(at: 0, sender: self)
    }
    
    
    private func type(_ string: String, into textView: NSTextView) {
        textView.insertText(string, replacementRange: NSRange(location: (textView.string as NSString).length, length: 0))
    }
    
    
    func testStepsShareTheNotesOfTheirSlide() throws {
        // [i] [ii] [1] [2+2] [3 / 3a / 3b+3b] ..., with 2 on pages 3 and 4, and 3b on pages 7 and 8
        try open("pagelabels-mixed")
        _ = notes.set(notes: NSAttributedString(string: "shared"), on: 3)
        
        PageController.selectPage(at: 4, sender: self)
        let textView = NotesTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        XCTAssertEqual(textView.string, "shared")
        
        type("!", into: textView)
        XCTAssertEqual(notes.contents[3].string, "shared!")
        XCTAssertEqual(notes.contents[4].string, "")
    }
    
    
    func testClearingTheNotesOfAStepKeepsEditingThatStep() throws {
        try open("pagelabels-mixed")
        _ = notes.set(notes: NSAttributedString(string: "shared"), on: 3)
        _ = notes.set(notes: NSAttributedString(string: "own"), on: 4)
        
        PageController.selectPage(at: 4, sender: self)
        let textView = NotesTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        XCTAssertEqual(textView.string, "own")
        
        textView.insertText("", replacementRange: NSRange(location: 0, length: 3))
        type("new", into: textView)
        XCTAssertEqual(notes.contents[4].string, "new")
        XCTAssertEqual(notes.contents[3].string, "shared")
    }
    
    
    func testColumnNotesAreShownOnEverySlideOfTheColumn() throws {
        try open("pagelabels-mixed")
        let editor = NotesEditor(frame: NSRect(x: 0, y: 0, width: 400, height: 400))
        
        // 3b, in the column starting at 3 on page 5
        PageController.selectPage(at: 7, sender: self)
        XCTAssertFalse(editor.columnScrollView.isHidden)
        XCTAssertEqual(editor.columnCaption.stringValue, String(format: NSLocalizedString("Column Notes Caption", comment: ""), "3"))
        XCTAssertEqual(editor.slideCaption.stringValue, String(format: NSLocalizedString("Shared Step Notes Caption", comment: ""), "3b"))
        
        type("method", into: editor.columnNotesTextView)
        XCTAssertEqual(notes.columnNotes[5]?.string, "method")
        
        PageController.selectPage(at: 6, sender: self)
        XCTAssertEqual(editor.columnNotesTextView.string, "method")
        XCTAssertEqual(notes.presentedNotes(forPage: 6, in: SlideMapController.map).string, "method")
        
        // 4-1 starts another column
        PageController.selectPage(at: 9, sender: self)
        XCTAssertEqual(editor.columnNotesTextView.string, "")
        XCTAssertEqual(editor.columnCaption.stringValue, String(format: NSLocalizedString("Column Notes Caption", comment: ""), "4"))
        XCTAssertEqual(editor.slideCaption.stringValue, String(format: NSLocalizedString("Slide Notes Caption", comment: ""), "4-1"))
    }
    
    
    func testDecksWithoutStacksOnlyShowTheNotesOfThePage() throws {
        // [1] [2+2+2] [3]
        try open("beamer-overlays")
        let editor = NotesEditor(frame: NSRect(x: 0, y: 0, width: 400, height: 400))
        _ = notes.set(notes: NSAttributedString(string: "two"), on: 1)
        
        PageController.selectPage(at: 2, sender: self)
        XCTAssertTrue(editor.columnScrollView.isHidden)
        XCTAssertTrue(editor.columnCaption.isHidden)
        XCTAssertTrue(editor.slideCaption.isHidden)
        XCTAssertEqual(editor.notesTextView.string, "")
        
        type("step", into: editor.notesTextView)
        XCTAssertEqual(notes.contents[2].string, "step")
        XCTAssertEqual(notes.contents[1].string, "two")
    }
}
