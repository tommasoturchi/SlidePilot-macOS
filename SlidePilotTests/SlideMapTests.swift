//
//  SlideMapTests.swift
//  SlidePilotTests
//

import XCTest
@testable import SlidePilot

class SlideMapTests: XCTestCase {
    
    /** The structure read from comma-separated labels: columns in brackets, cells separated by `/`, steps by `+`. */
    private func structure(_ labels: String) -> String {
        return SlideMap(labels: labels.components(separatedBy: ", ")).structureDescription
    }
    
    
    
    // MARK: - Classifier
    
    func testOverlaysAreStepsOfOneSlide() {
        XCTAssertEqual(structure("1, 2, 2, 2, 3"), "[1] [2+2+2] [3]")
    }
    
    
    func testLetterSubIndicesStackBelowTheirColumn() {
        XCTAssertEqual(structure("1, 2, 3, 4a, 4b, 5, 6"), "[1] [2] [3] [4a / 4b] [5] [6]")
    }
    
    
    func testNumberSubIndicesStackBelowTheirColumn() {
        XCTAssertEqual(structure("1, 2, 3, 4-1, 4-2, 5, 6"), "[1] [2] [3] [4-1 / 4-2] [5] [6]")
    }
    
    
    func testRepeatedMainNumberIsAStep() {
        XCTAssertEqual(structure("1, 2, 3, 4, 4, 5"), "[1] [2] [3] [4+4] [5]")
    }
    
    
    func testMixedLabels() {
        XCTAssertEqual(structure("i, ii, 1, 2, 2, 3, 3a, 3b, 3b, 4-1, 4-2, 5, 41, A-1, A-2, 2"),
                       "[i] [ii] [1] [2+2] [3 / 3a / 3b+3b] [4-1 / 4-2] [5] [41] [A-1] [A-2] [2]")
    }
    
    
    func testColumnWithHeadOrStartingAtSubIndex() {
        XCTAssertEqual(structure("3, 4, 4a, 4b, 5"), "[3] [4 / 4a / 4b] [5]")
        XCTAssertEqual(structure("3, 4a, 4b, 5"), "[3] [4a / 4b] [5]")
    }
    
    
    func testAllSubIndexForms() {
        XCTAssertEqual(structure("4, 4a, 4-b, 4.c, 4-1, 4.2"), "[4 / 4a / 4-b / 4.c / 4-1 / 4.2]")
    }
    
    
    func testOnlyConsecutivePagesGroup() {
        // A label that appears again later, e.g. a recap or Beamer's \againframe, starts a new column
        XCTAssertEqual(structure("4a, 4b, 5, 4b"), "[4a / 4b] [5] [4b]")
        XCTAssertEqual(structure("2, 3, 2"), "[2] [3] [2]")
    }
    
    
    func testSubIndexOfAnotherMainNumberStartsAColumn() {
        XCTAssertEqual(structure("3, 4a, 3b"), "[3] [4a] [3b]")
    }
    
    
    func testSectionNumberingYieldsAGrid() {
        XCTAssertEqual(structure("1-1, 1-2, 2-1, 2-2, 2-3"), "[1-1 / 1-2] [2-1 / 2-2 / 2-3]")
    }
    
    
    func testOtherLabelsAreColumnsOfTheirOwn() {
        XCTAssertEqual(structure("Backup, Backup, Appendix, A-1, B"), "[Backup+Backup] [Appendix] [A-1] [B]")
    }
    
    
    func testLabelParsing() {
        XCTAssertEqual(SlideLabel("4"), .main(4))
        XCTAssertEqual(SlideLabel("41"), .main(41))
        XCTAssertEqual(SlideLabel("4a"), .sub(main: 4))
        XCTAssertEqual(SlideLabel("4ab"), .sub(main: 4))
        XCTAssertEqual(SlideLabel("4-a"), .sub(main: 4))
        XCTAssertEqual(SlideLabel("4.A"), .sub(main: 4))
        XCTAssertEqual(SlideLabel("4-1"), .sub(main: 4))
        XCTAssertEqual(SlideLabel("4.1"), .sub(main: 4))
        XCTAssertEqual(SlideLabel("i"), .other)
        XCTAssertEqual(SlideLabel("A-1"), .other)
        XCTAssertEqual(SlideLabel("Backup"), .other)
        XCTAssertEqual(SlideLabel("4-"), .other)
        XCTAssertEqual(SlideLabel("41a1"), .other)
        XCTAssertEqual(SlideLabel("4 a"), .other)
        XCTAssertEqual(SlideLabel(""), .other)
    }
    
    
    
    // MARK: - Map
    
    func testPositionsAndPagesMatch() {
        let map = SlideMap(labels: ["1", "2", "2", "2", "3", "4a", "4b", "5"])
        XCTAssertEqual(map.position(ofPage: 2), SlideMap.Position(column: 1, cell: 0, step: 1))
        XCTAssertEqual(map.position(ofPage: 6), SlideMap.Position(column: 3, cell: 1, step: 0))
        XCTAssertNil(map.position(ofPage: 8))
        for page in 0..<map.pageCount {
            XCTAssertEqual(map.page(at: map.position(ofPage: page)!), page)
        }
        XCTAssertNil(map.page(at: SlideMap.Position(column: 3, cell: 2, step: 0)))
        XCTAssertEqual(map.cell(containing: 3), [1, 2, 3])
        XCTAssertEqual(map.nextColumnStart(after: 1), 4)
        XCTAssertEqual(map.nextColumnStart(after: 6), 7)
        XCTAssertNil(map.nextColumnStart(after: 7))
    }
    
    
    func testOnlyStacksMakeADeckTwoDimensional() {
        XCTAssertFalse(SlideMap(labels: ["1", "2", "2", "2", "3"]).isTwoDimensional)
        XCTAssertFalse(SlideMap.linear(pageCount: 5).isTwoDimensional)
        XCTAssertTrue(SlideMap(labels: ["1", "2a", "2b"]).isTwoDimensional)
    }
    
    
    func testLinearMap() {
        XCTAssertEqual(SlideMap.linear(pageCount: 3).structureDescription, "[1] [2] [3]")
        XCTAssertEqual(SlideMap.linear(pageCount: 0).pageCount, 0)
    }
    
    
    func testRolesDescribeTheStructure() {
        let map = SlideMap(labels: ["a", "b", "c", "d", "e"], roles: [.step, .cell, .step, .column, .cell])
        // The first page always starts a column
        XCTAssertEqual(map.structureDescription, "[a / b+c] [d / e]")
        XCTAssertEqual(map.roles.first, .column)
    }
    
    
    func testFindingPagesByLabelOrNumber() {
        let map = SlideMap(labels: ["1", "2", "2", "3", "4a", "4b", "5"])
        
        // Labels win in decks with stacks
        XCTAssertEqual(map.page(matching: "5", preferLabels: true), 6)
        XCTAssertEqual(map.page(matching: "4b", preferLabels: true), 5)
        XCTAssertEqual(map.page(matching: " 4B ", preferLabels: true), 5)
        XCTAssertEqual(map.page(matching: "2", preferLabels: true), 1)
        XCTAssertEqual(map.page(matching: "7", preferLabels: true), 6)
        
        // Numbers are page numbers otherwise
        XCTAssertEqual(map.page(matching: "5", preferLabels: false), 4)
        XCTAssertEqual(map.page(matching: "4b", preferLabels: false), 5)
        XCTAssertNil(map.page(matching: "9", preferLabels: false))
        XCTAssertNil(map.page(matching: "x", preferLabels: false))
        XCTAssertNil(map.page(matching: "", preferLabels: true))
    }
    
    
    
    // MARK: - Structure Set by Hand
    
    func testOverridesReplaceTheRolesOfTheLabels() {
        let labels = ["1", "2", "3", "4"]
        let roles = SlideMapOverrides.apply([1: .step, 3: .cell, 0: .cell, 9: .cell], to: SlideLabel.roles(for: labels))
        XCTAssertEqual(SlideMap(labels: labels, roles: roles).structureDescription, "[1+2] [3 / 4]")
    }
    
    
    func testSidecarIsLoadedOnlyForTheSamePDF() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        
        let pdf = directory.appendingPathComponent("Talk.pdf")
        try Data("first version".utf8).write(to: pdf)
        
        XCTAssertNil(SlideMapOverrides.load(forDocumentAt: pdf))
        XCTAssertTrue(SlideMapOverrides.save([2: .cell, 3: .step], forDocumentAt: pdf))
        XCTAssertEqual(SlideMapOverrides.url(forDocumentAt: pdf).lastPathComponent, "Talk-slidemap.json")
        XCTAssertEqual(SlideMapOverrides.load(forDocumentAt: pdf)?.roles, [2: .cell, 3: .step])
        
        // A changed PDF ignores the overrides made for the old one
        try Data("second, longer version".utf8).write(to: pdf)
        XCTAssertNil(SlideMapOverrides.load(forDocumentAt: pdf))
        
        // Saving no overrides removes the file
        XCTAssertTrue(SlideMapOverrides.save([:], forDocumentAt: pdf))
        XCTAssertFalse(FileManager.default.fileExists(atPath: SlideMapOverrides.url(forDocumentAt: pdf).path))
    }
    
    
    func testSidecarFormat() throws {
        let json = """
        {"version": 1, "pdf": {"size": 12, "modified": 1700000000.5}, "pages": {"4": "cell", "5": "step", "x": "column"}}
        """
        let overrides = try JSONDecoder().decode(SlideMapOverrides.self, from: Data(json.utf8))
        XCTAssertEqual(overrides.roles, [4: .cell, 5: .step])
        XCTAssertTrue(overrides.pdf.matches(SlideMapOverrides.PDFFingerprint(size: 12, modified: 1700000000.5)))
        XCTAssertFalse(overrides.pdf.matches(SlideMapOverrides.PDFFingerprint(size: 12, modified: 1700000001.5)))
    }
}
