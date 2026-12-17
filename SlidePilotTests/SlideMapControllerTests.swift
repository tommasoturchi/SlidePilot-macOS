//
//  SlideMapControllerTests.swift
//  SlidePilotTests
//

import XCTest
import PDFKit
@testable import SlidePilot

class SlideMapControllerTests: XCTestCase {
    
    private var directory: URL?
    
    /** The tests run in the app, so the presenter's own preference is restored afterwards. */
    private let usePageLabelsKey = PreferencesController.Keys.usePageLabelsForNavigation.rawValue
    private var storedUsePageLabels: Any?
    
    
    override func setUpWithError() throws {
        storedUsePageLabels = UserDefaults.standard.object(forKey: usePageLabelsKey)
        PreferencesController.setUsePageLabelsForNavigation(true, sender: self)
    }
    
    
    override func tearDownWithError() throws {
        UserDefaults.standard.set(storedUsePageLabels, forKey: usePageLabelsKey)
        DisplayController.setNotesPosition(.none, sender: self)
        PageController.enablePageSwitching(true, sender: self)
        // Leave no document behind, which refers to a removed file (with a page, which the render cache needs)
        let placeholder = PDFDocument()
        placeholder.insert(PDFPage(), at: 0)
        DocumentController.setDocument(placeholder, sender: self)
        if let directory = directory {
            try FileManager.default.removeItem(at: directory)
        }
    }
    
    
    private func fixtureURL(_ name: String) throws -> URL {
        return try XCTUnwrap(Bundle(for: SlideMapControllerTests.self).url(forResource: name, withExtension: "pdf"))
    }
    
    
    private func open(_ url: URL) throws {
        DocumentController.setDocument(try XCTUnwrap(PDFDocument(url: url)), sender: self)
        PageController.selectPage(at: 0, sender: self)
    }
    
    
    func testArrowKeysFollowTheStructureOfTheOpenDocument() throws {
        // [1] [2] [3] [4a / 4b] [5] [6]
        try open(try fixtureURL("typst-labels"))
        XCTAssertTrue(SlideMapController.isTwoDimensional)
        
        PageController.selectPage(at: 3, sender: self)
        PageController.navigate(.down(skipSteps: false), sender: self)
        XCTAssertEqual(PageController.currentPage, 4)
        
        // Nothing below 4b: the page stays, and the presenter display is told
        let edge = expectation(forNotification: .didHitNavigationEdge, object: nil) { notification in
            NavigationDirection(notification: notification) == .down
        }
        PageController.navigate(.down(skipSteps: false), sender: self)
        wait(for: [edge], timeout: 1)
        XCTAssertEqual(PageController.currentPage, 4)
        
        let moveRight = expectation(forNotification: .didSelectPage, object: nil) { notification in
            NavigationDirection(notification: notification) == .right
        }
        PageController.navigate(.right(skipSteps: false), sender: self)
        wait(for: [moveRight], timeout: 1)
        XCTAssertEqual(PageController.currentPage, 5)
        
        XCTAssertEqual(SlideMapController.page(matching: "4b"), 4)
        XCTAssertEqual(SlideMapController.page(matching: "5"), 5)
        XCTAssertEqual(SlideMapController.readout(forPage: 4), String(format: NSLocalizedString("Slide Position Readout", comment: ""), "4b", 4, 6, 2, 2, 1, 1, 5, 7))
    }
    
    
    func testDecksWithoutStacksKeepMovingLinearly() throws {
        // [1] [2+2+2] [3]
        try open(try fixtureURL("beamer-overlays"))
        XCTAssertFalse(SlideMapController.isTwoDimensional)
        
        PageController.navigate(.down(skipSteps: false), sender: self)
        PageController.navigate(.right(skipSteps: true), sender: self)
        XCTAssertEqual(PageController.currentPage, 2)
        PageController.navigate(.up(skipSteps: false), sender: self)
        XCTAssertEqual(PageController.currentPage, 1)
        PageController.navigate(.last, sender: self)
        XCTAssertEqual(PageController.currentPage, 4)
        PageController.navigate(.first, sender: self)
        XCTAssertEqual(PageController.currentPage, 0)
    }
    
    
    func testNotesOnSecondScreenAreLabelledLikeTheSlides() throws {
        try open(try fixtureURL("beamer-notes-right"))
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1+1] [2+2+2]")
        
        DisplayController.setNotesPosition(.right, sender: self)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1] [2+2+2] [3]")
        
        DisplayController.setNotesPosition(.none, sender: self)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1+1] [2+2+2]")
    }
    
    
    func testStructureSetByHandIsStoredNextToThePDF() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        self.directory = directory
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let pdf = directory.appendingPathComponent("Overlays.pdf")
        try FileManager.default.copyItem(at: try fixtureURL("beamer-overlays"), to: pdf)
        let sidecar = directory.appendingPathComponent("Overlays-slidemap.json")
        
        // [1] [2+2+2] [3] gets 3 stacked below 2
        try open(pdf)
        SlideMapController.setManualRole(.cell, forPages: [4], sender: self)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1] [2+2+2 / 3]")
        XCTAssertTrue(SlideMapController.isTwoDimensional)
        XCTAssertTrue(FileManager.default.fileExists(atPath: sidecar.path))
        
        // Opening the PDF again reads the structure set by hand
        try open(pdf)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1] [2+2+2 / 3]")
        
        // Splitting the steps, and using the labels again
        SlideMapController.setManualRole(.column, forPages: [2, 3], sender: self)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1] [2] [2] [2 / 3]")
        SlideMapController.setManualRole(nil, forPages: [2, 3], sender: self)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1] [2+2+2 / 3]")
        
        SlideMapController.resetManualStructure(sender: self)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1] [2+2+2] [3]")
        XCTAssertFalse(FileManager.default.fileExists(atPath: sidecar.path))
    }
    
    
    func testPageLabelsCanBeIgnored() throws {
        try open(try fixtureURL("typst-labels"))
        XCTAssertTrue(SlideMapController.isTwoDimensional)
        
        PreferencesController.setUsePageLabelsForNavigation(false, sender: self)
        XCTAssertFalse(SlideMapController.isTwoDimensional)
        XCTAssertEqual(SlideMapController.map.structureDescription, "[1] [2] [3] [4a] [4b] [5] [6]")
    }
}
