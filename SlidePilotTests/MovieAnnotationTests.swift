//
//  MovieAnnotationTests.swift
//  SlidePilotTests
//
//  The fixtures come from SlidePilot (by mark-vis). autostart-movie.pdf is made by pdflatex from Beamer's
//  \movie[autostart,loop], \movie[repeat] and a plain \movie. The movie stored in embedded-movie.pdf holds test bytes, not a video.
//

import XCTest
import PDFKit
@testable import SlidePilot

class MovieAnnotationTests: XCTestCase {

    private func fixture(_ name: String) throws -> PDFDocument {
        let url = try XCTUnwrap(Bundle(for: MovieAnnotationTests.self).url(forResource: name, withExtension: "pdf"))
        return try XCTUnwrap(PDFDocument(url: url))
    }


    func testLinkedMoviesAreFoundNextToThePDF() throws {
        let document = try fixture("linked-movie")
        let media = document.media(onPage: 0)

        XCTAssertEqual(media.count, 2)
        XCTAssertEqual(media.first?.bounds, CGRect(x: 10, y: 20, width: 100, height: 100))

        let folder = try XCTUnwrap(document.documentURL).deletingLastPathComponent()
        XCTAssertEqual(media.first?.url.standardizedFileURL, folder.appendingPathComponent("movie with spaces.mp4").standardizedFileURL)
        XCTAssertEqual(media.last?.url.standardizedFileURL, folder.appendingPathComponent("second.mp4").standardizedFileURL)

        XCTAssertFalse(media.contains(where: { $0.autoplay || $0.loops }))
    }


    func testMoviesStoredInThePDFAreExtractedOnce() throws {
        let document = try fixture("embedded-movie")
        let first = try XCTUnwrap(document.media(onPage: 0).first)
        let second = try XCTUnwrap(document.media(onPage: 0).first)

        XCTAssertEqual(first.url, second.url)
        XCTAssertEqual(first.url.pathExtension, "mp4")
        XCTAssertEqual(try Data(contentsOf: first.url), Data("movie-bytes".utf8))
    }


    func testExtractedMoviesAreRemovedWithTheirDocument() throws {
        let embedded = try fixture("embedded-movie")
        let movie = try XCTUnwrap(embedded.media(onPage: 0).first)
        XCTAssertTrue(FileManager.default.fileExists(atPath: movie.url.path))

        _ = try fixture("linked-movie").media(onPage: 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: movie.url.path))
    }


    func testBeamerAutostartAndLoopOptions() throws {
        let media = try fixture("autostart-movie").media(onPage: 0)

        XCTAssertEqual(media.map({ $0.autoplay }), [true, false, false])
        XCTAssertEqual(media.map({ $0.loops }), [true, true, false])
    }


    func testPagesWithoutMoviesHaveNoMedia() throws {
        XCTAssertTrue(try fixture("beamer-overlays").media(onPage: 0).isEmpty)
    }
}
