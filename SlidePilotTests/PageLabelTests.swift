//
//  PageLabelTests.swift
//  SlidePilotTests
//

import XCTest
import PDFKit
@testable import SlidePilot

class PageLabelTests: XCTestCase {
    
    // MARK: - Formatting
    
    func testNumberStyles() {
        XCTAssertEqual(PageLabelRange.format(7, style: .decimal), "7")
        XCTAssertEqual(PageLabelRange.format(4, style: .upperRoman), "IV")
        XCTAssertEqual(PageLabelRange.format(1994, style: .upperRoman), "MCMXCIV")
        XCTAssertEqual(PageLabelRange.format(9, style: .lowerRoman), "ix")
        XCTAssertEqual(PageLabelRange.format(1, style: .upperLetters), "A")
        XCTAssertEqual(PageLabelRange.format(26, style: .upperLetters), "Z")
        XCTAssertEqual(PageLabelRange.format(27, style: .upperLetters), "AA")
        XCTAssertEqual(PageLabelRange.format(52, style: .upperLetters), "ZZ")
        XCTAssertEqual(PageLabelRange.format(53, style: .upperLetters), "AAA")
        XCTAssertEqual(PageLabelRange.format(28, style: .lowerLetters), "bb")
        XCTAssertEqual(PageLabelRange.format(0, style: .lowerLetters), "0")
    }
    
    
    func testRangesResolveLabels() {
        // As written by: qpdf --set-page-labels 1:D 4:a/1/4 6:D/5
        let tree = PageLabelTree(ranges: [PageLabelRange(start: 3, style: .lowerLetters, prefix: "4"),
                                          PageLabelRange(start: 0, style: .decimal),
                                          PageLabelRange(start: 5, style: .decimal, firstNumber: 5)])
        XCTAssertEqual((0..<7).map { tree.label(at: $0) }, ["1", "2", "3", "4a", "4b", "5", "6"])
        XCTAssertEqual(PageLabelRange(start: 0, style: nil, prefix: "Title").label(at: 3), "Title")
    }
    
    
    func testIndicesBeforeTheFirstRangeHaveNoLabel() {
        let tree = PageLabelTree(ranges: [PageLabelRange(start: 2, style: .decimal)])
        XCTAssertNil(tree.label(at: 1))
        XCTAssertEqual(tree.label(at: 2), "1")
    }
    
    
    func testNotesOnSecondScreenCountLogicalPages() {
        // Beamer labels the slides and their notes alternately
        let tree = PageLabelTree(ranges: [PageLabelRange(start: 0, style: nil, prefix: "1"), PageLabelRange(start: 1, style: .decimal),
                                          PageLabelRange(start: 2, style: nil, prefix: "2"), PageLabelRange(start: 3, style: .decimal, firstNumber: 2),
                                          PageLabelRange(start: 4, style: nil, prefix: "2"), PageLabelRange(start: 5, style: .decimal, firstNumber: 3),
                                          PageLabelRange(start: 6, style: nil, prefix: "2"), PageLabelRange(start: 7, style: .decimal, firstNumber: 4),
                                          PageLabelRange(start: 8, style: nil, prefix: "3"), PageLabelRange(start: 9, style: .decimal, firstNumber: 5)])
        XCTAssertEqual(tree.labelsForSlidesWithNotes(pageCount: 5), ["1", "2", "2", "2", "3"])
        
        // A tree, which counts physical pages, is resolved at the page indices
        let physical = PageLabelTree(ranges: [PageLabelRange(start: 0, style: .decimal), PageLabelRange(start: 2, style: .lowerRoman)])
        XCTAssertEqual(physical.labelsForSlidesWithNotes(pageCount: 4), ["1", "2", "i", "ii"])
    }
    
    
    
    // MARK: - Fixtures
    
    private func fixture(_ name: String) throws -> PDFDocument {
        let url = try XCTUnwrap(Bundle(for: PageLabelTests.self).url(forResource: name, withExtension: "pdf"), "Missing fixture \(name).pdf")
        return try XCTUnwrap(PDFDocument(url: url))
    }
    
    
    private func structure(of name: String, slidesWithNotes: Bool = false) throws -> String {
        return SlideMap(labels: try fixture(name).slideLabels(slidesWithNotes: slidesWithNotes)).structureDescription
    }
    
    
    func testLaTeXWithHyperref() throws {
        // \renewcommand{\thepage}{4\alph{page}}
        XCTAssertEqual(try structure(of: "hyperref-alph"), "[1] [2] [3] [4a / 4b] [5] [6]")
    }
    
    
    func testTypst() throws {
        // numbering: "4a" and counter(page).update(1), one range per page
        XCTAssertEqual(try structure(of: "typst-labels"), "[1] [2] [3] [4a / 4b] [5] [6]")
    }
    
    
    func testLabelRanges() throws {
        XCTAssertEqual(try structure(of: "pagelabels-ranges"), "[1] [2] [3] [4a / 4b] [5] [6]")
    }
    
    
    func testMixedLabels() throws {
        XCTAssertEqual(try structure(of: "pagelabels-mixed"), "[i] [ii] [1] [2+2] [3 / 3a / 3b+3b] [4-1 / 4-2] [5] [41] [A-1] [A-2] [2]")
    }
    
    
    func testBeamerOverlays() throws {
        XCTAssertEqual(try structure(of: "beamer-overlays"), "[1] [2+2+2] [3]")
    }
    
    
    func testBeamerStacks() throws {
        // The stack environment described in the README
        XCTAssertEqual(try structure(of: "beamer-stack"), "[1] [2+2] [3] [4 / 4a / 4b+4b] [5]")
    }
    
    
    func testBeamerNotesOnSecondScreen() throws {
        // PDFKit applies the labels of the logical pages (slides and notes alternately) to the physical pages
        let document = try fixture("beamer-notes-right")
        XCTAssertEqual(document.slideLabels(slidesWithNotes: false), ["1", "1", "2", "2", "2"])
        XCTAssertEqual(document.slideLabels(slidesWithNotes: true), ["1", "2", "2", "2", "3"])
        XCTAssertEqual(try structure(of: "beamer-notes-right", slidesWithNotes: true), "[1] [2+2+2] [3]")
    }
    
    
    func testPagesWithoutLabelsUsePageNumbers() {
        let document = PDFDocument()
        for index in 0..<3 {
            document.insert(PDFPage(), at: index)
        }
        XCTAssertEqual(document.slideLabels(slidesWithNotes: false), ["1", "2", "3"])
        XCTAssertEqual(document.slideLabels(slidesWithNotes: true), ["1", "2", "3"])
        XCTAssertFalse(SlideMap(labels: document.slideLabels(slidesWithNotes: false)).isTwoDimensional)
    }
}
