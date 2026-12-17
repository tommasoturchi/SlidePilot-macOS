//
//  PDFLoader.swift
//  SlidePilot
//
//  Based on the auto reload of SlidePilot by mark-vis.
//

import Foundation
import PDFKit

/**
 Loads a PDF only if it is complete, so that a reload never shows a file which is still being written, or which a failed build left broken.
 */
enum PDFLoader {

    /**
     Loads the document at the URL only if it is a complete PDF, which didn't change while it was loaded. Returns `nil` for anything else, e.g. a file which is half written, truncated by a failed build, empty, missing, locked or without pages.
     */
    static func loadCompleteDocument(at url: URL) -> PDFDocument? {
        guard let versionBefore = FileObserver.Version(of: url),
              isCompletePDF(at: url),
              let document = PDFDocument(url: url),
              !document.isLocked,
              document.pageCount > 0,
              document.page(at: document.pageCount - 1) != nil,
              FileObserver.Version(of: url) == versionBefore else { return nil }
        return document
    }


    /** Checks for the PDF header at the start of the file and the end of file marker at its end, as Skim does. */
    static func isCompletePDF(at url: URL) -> Bool {
        let window: UInt64 = 1024
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }

            let size = try handle.seekToEnd()
            guard size > 16 else { return false }

            try handle.seek(toOffset: 0)
            let head = try handle.read(upToCount: Int(window)) ?? Data()
            try handle.seek(toOffset: size > window ? size - window : 0)
            let tail = try handle.read(upToCount: Int(window)) ?? Data()

            return head.range(of: Data("%PDF-".utf8)) != nil && tail.range(of: Data("%%EOF".utf8)) != nil
        } catch {
            return false
        }
    }
}
