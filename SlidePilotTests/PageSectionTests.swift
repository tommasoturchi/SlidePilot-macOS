//
//  PageSectionTests.swift
//  SlidePilotTests
//
//  Links are found by translating between a point on the whole PDF page and a point in the shown section of the page, e.g. the slide half of a page with notes on the second screen.
//

import XCTest
import PDFKit
@testable import SlidePilot

class PageSectionTests: XCTestCase {

    private let modes: [PDFPageView.DisplayMode] = [.full, .leftHalf, .rightHalf, .topHalf, .bottomHalf]


    private func notesPage() throws -> PDFPage {
        let url = try XCTUnwrap(Bundle(for: PageSectionTests.self).url(forResource: "beamer-notes-right", withExtension: "pdf"))
        return try XCTUnwrap(PDFDocument(url: url)?.page(at: 0))
    }


    func testCenterOfSectionIsCenterOfShownPart() throws {
        let page = try notesPage()
        for mode in modes {
            let section = mode.getBounds(for: page)
            let relative = page.relativePointInSection(for: NSPoint(x: section.midX, y: section.midY), displayMode: mode)
            XCTAssertEqual(relative.x, 0.5, accuracy: 0.0001, "\(mode)")
            XCTAssertEqual(relative.y, 0.5, accuracy: 0.0001, "\(mode)")
        }
    }


    func testPointsTranslateBackToTheSamePlace() throws {
        let page = try notesPage()
        for mode in modes {
            for relative in [NSPoint(x: 0.1, y: 0.2), NSPoint(x: 0.75, y: 0.9), NSPoint(x: 0, y: 1)] {
                let onPage = page.pointFromRelativeInSection(for: relative, displayMode: mode)
                XCTAssertTrue(mode.getBounds(for: page).insetBy(dx: -0.001, dy: -0.001).contains(onPage), "\(mode)")

                let back = page.relativePointInSection(for: onPage, displayMode: mode)
                XCTAssertEqual(back.x, relative.x, accuracy: 0.0001, "\(mode)")
                XCTAssertEqual(back.y, relative.y, accuracy: 0.0001, "\(mode)")
            }
        }
    }


    func testOtherHalfIsOutsideTheShownPart() throws {
        let page = try notesPage()
        let notesHalf = PDFPageView.DisplayMode.rightHalf.getBounds(for: page)
        let relative = page.relativeBoundsInSection(for: notesHalf, displayMode: .leftHalf)
        XCTAssertGreaterThanOrEqual(relative.minX, 1 - 0.0001)
    }
}
