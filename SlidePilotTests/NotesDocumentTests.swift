//
//  NotesDocumentTests.swift
//  SlidePilotTests
//

import XCTest
@testable import SlidePilot

class NotesDocumentTests: XCTestCase {
    
    /** [1] [2+2+2] [3 / 3a / 3b+3b] [4], with the pages 0 to 8. */
    private let map = SlideMap(labels: ["1", "2", "2", "2", "3", "3a", "3b", "3b", "4"])
    
    
    private func text(_ string: String) -> NSAttributedString {
        return NSAttributedString(string: string)
    }
    
    
    private func document(_ notes: [String]) -> NotesDocument {
        let document = NotesDocument(pageCount: notes.count)
        for (page, note) in notes.enumerated() {
            _ = document.set(notes: text(note), on: page)
        }
        return document
    }
    
    
    
    // MARK: - Steps and Columns
    
    func testStepsShareTheNotesOfTheirSlide() {
        let notes = document(["", "two", "", "", "three", "", "3b", "", ""])
        XCTAssertEqual(notes.notesPage(forPage: 1, in: map), 1)
        XCTAssertEqual(notes.notesPage(forPage: 2, in: map), 1)
        XCTAssertEqual(notes.notesPage(forPage: 3, in: map), 1)
        XCTAssertEqual(notes.notesPage(forPage: 5, in: map), 5)
        XCTAssertEqual(notes.notesPage(forPage: 7, in: map), 6)
    }
    
    
    func testStepsWithNotesOfTheirOwnKeepThem() {
        let notes = document(["", "two", "", "own", "", "", "", "  \n", ""])
        XCTAssertEqual(notes.notesPage(forPage: 3, in: map), 3)
        XCTAssertEqual(notes.notesPage(forPage: 2, in: map), 1)
        // White space doesn't count as notes
        XCTAssertEqual(notes.notesPage(forPage: 7, in: map), 6)
    }
    
    
    func testDecksWithoutStacksKeepTheNotesOfEveryPage() {
        let linear = SlideMap(labels: ["1", "2", "2", "3"])
        let notes = document(["", "two", "", ""])
        XCTAssertEqual(notes.notesPage(forPage: 2, in: linear), 2)
        XCTAssertNil(NotesDocument.columnNotesPage(forPage: 2, in: linear))
        XCTAssertEqual(notes.presentedNotes(forPage: 2, in: linear).string, "")
        XCTAssertEqual(notes.presentedNotes(forPage: 1, in: linear).string, "two")
    }
    
    
    func testColumnNotesBelongToTheFirstPageOfTheColumn() {
        XCTAssertEqual(NotesDocument.columnNotesPage(forPage: 0, in: map), 0)
        XCTAssertEqual(NotesDocument.columnNotesPage(forPage: 2, in: map), 1)
        XCTAssertEqual(NotesDocument.columnNotesPage(forPage: 4, in: map), 4)
        XCTAssertEqual(NotesDocument.columnNotesPage(forPage: 7, in: map), 4)
        XCTAssertEqual(NotesDocument.columnNotesPage(forPage: 8, in: map), 8)
        XCTAssertEqual(map.columnName(ofPage: 7), "3")
        XCTAssertEqual(SlideMap(labels: ["4a", "4b", "Backup"]).columnName(ofPage: 1), "4")
        XCTAssertEqual(SlideMap(labels: ["4a", "4b", "Backup"]).columnName(ofPage: 2), "Backup")
    }
    
    
    func testPresentedNotesStartWithTheNotesOfTheColumn() {
        let notes = document(["", "", "", "", "method", "", "model", "", ""])
        XCTAssertTrue(notes.set(columnNotes: text("about the method"), forColumnStartingAt: 4))
        XCTAssertEqual(notes.presentedNotes(forPage: 7, in: map).string, "about the method\n\nmodel")
        XCTAssertEqual(notes.presentedNotes(forPage: 5, in: map).string, "about the method")
        XCTAssertEqual(notes.presentedNotes(forPage: 8, in: map).string, "")
        
        // Empty notes remove the notes of the column
        XCTAssertTrue(notes.set(columnNotes: text(""), forColumnStartingAt: 4))
        XCTAssertNil(notes.columnNotes[4])
        XCTAssertFalse(notes.set(columnNotes: text("x"), forColumnStartingAt: 9))
    }
    
    
    
    // MARK: - File Format
    
    func testColumnNotesComeRightBeforeTheirFirstPage() {
        let pages = ["one", "two", "", "", "three"].map(text)
        let contents = NotesDocument.fileContents(pages: pages, columnNotes: [0: text("first column"), 4: text("third column")], columnName: { $0 == 4 ? "3" : "1" })
        let expected = ["#SLIDEPILOT-NOTES-COLUMN-SEPARATOR#-Column-1",
                        "first column",
                        "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-1",
                        "one",
                        "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-2",
                        "two",
                        "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-3",
                        "",
                        "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-4",
                        "",
                        "#SLIDEPILOT-NOTES-COLUMN-SEPARATOR#-Column-3",
                        "third column",
                        "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-5",
                        "three",
                        ""]
        XCTAssertEqual(contents.string, expected.joined(separator: "\n"))
        
        let sections = NotesDocument.sections(of: contents)
        XCTAssertEqual(sections.pages.map { $0.string }, ["one", "two", "", "", "three"])
        XCTAssertEqual(sections.columnNotes.mapValues { $0.string }, [0: "first column", 4: "third column"])
    }
    
    
    func testFilesWithoutColumnNotesAreReadAsBefore() {
        let contents = NotesDocument.fileContents(pages: ["one", "", "three\nmore"].map(text), columnNotes: [:], columnName: { _ in nil })
        let sectionsBefore = contents.components(separatedByExpression: "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-[0-9]*\n").map { $0.string }
        XCTAssertEqual(sectionsBefore, ["one", "", "three\nmore"])
        XCTAssertEqual(NotesDocument.sections(of: contents).pages.map { $0.string }, sectionsBefore)
        XCTAssertTrue(NotesDocument.sections(of: contents).columnNotes.isEmpty)
    }
    
    
    func testOlderVersionsKeepThePagesInOrder() {
        // Older versions only split at the sections of pages, so the notes of a column end up in the previous page's notes
        let contents = NotesDocument.fileContents(pages: ["one", "two", "three"].map(text), columnNotes: [1: text("column")], columnName: { _ in "2" })
        let pages = contents.components(separatedByExpression: "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-[0-9]*\n").map { $0.string }
        XCTAssertEqual(pages, ["one\n#SLIDEPILOT-NOTES-COLUMN-SEPARATOR#-Column-2\ncolumn", "two", "three"])
    }
    
    
    func testSectionsWithoutLineBreaks() {
        // Edited by hand: sections right after each other
        let contents = text("#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-1\n#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-2\ntwo")
        XCTAssertEqual(NotesDocument.sections(of: contents).pages.map { $0.string }, ["", "two"])
    }
    
    
    func testNotesSurviveSavingAsRTF() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Talk-Notes.rtf")
        
        let notes = document(["one", "two", "", "", "three"])
        _ = notes.set(columnNotes: text("about two"), forColumnStartingAt: 1)
        XCTAssertTrue(notes.save(to: url))
        
        let loaded = try XCTUnwrap(NotesDocument(contentsOf: url, pageCount: 5))
        XCTAssertEqual(loaded.contents.map { $0.string }, ["one", "two", "", "", "three"])
        XCTAssertEqual(loaded.columnNotes.mapValues { $0.string }, [1: "about two"])
    }
}
