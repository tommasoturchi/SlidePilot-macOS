//
//  NotesDocument.swift
//  SlidePilot
//
//  Created by Pascal Braband on 24.05.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa

class NotesDocument: NSObject {
    
    private(set) var contents: [NSAttributedString] = [NSAttributedString]()
    
    /** The notes of whole columns in a deck with stacks, by the index of the column's first page. */
    private(set) var columnNotes: [Int: NSAttributedString] = [:]
    
    private(set) var url: URL?
    var isDocumentEdited: Bool {
        didSet {
            if isDocumentEdited {
                DocumentController.didEditNotes(sender: self)
            }
        }
    }
    
    
    /**
     Initializes the document with the contents of the file at the given URL.
     
     - returns:
     `nil` if loading the file failed.
     */
    init?(contentsOf fileURL: URL, pageCount: Int) {
        self.url = fileURL
        self.isDocumentEdited = false
        super.init()
        
        // Load contents
        if !load(fileURL: fileURL) {
            return nil
        }
        // Fill up contents if necessary (if not enough notes were loaded)
        fillContents(to: pageCount)
    }
    
    
    /**
     Intializes an empty notes document.
     */
    init(pageCount: Int) {
        self.url = nil
        self.isDocumentEdited = false
        
        super.init()
        
        fillContents(to: pageCount)
    }
    
    
    /**
     Sets the notes for a specified page.
     
     - returns:
     `true` if setting value was successfull, otherwise `false`.
     */
    func set(notes: NSAttributedString, on pageIndex: Int) -> Bool {
        guard 0 <= pageIndex, pageIndex < contents.count else { return false }
        contents[pageIndex] = notes
        
        // New unsaved changes
        isDocumentEdited = true
        
        return true
    }
    
    
    /**
     Sets the notes of a whole column.
     
     - parameters:
        - pageIndex: The index of the column's first page.
     
     - returns:
     `true` if setting value was successfull, otherwise `false`.
     */
    func set(columnNotes notes: NSAttributedString, forColumnStartingAt pageIndex: Int) -> Bool {
        guard 0 <= pageIndex, pageIndex < contents.count else { return false }
        columnNotes[pageIndex] = notes.length > 0 ? notes : nil
        
        // New unsaved changes
        isDocumentEdited = true
        
        return true
    }
    
    
    /**
     Load the contents of the file at the given URL into `content`.
     
     - returns:
     `true` if loading was successfull, otherwise `false`.
     */
    private func load(fileURL: URL) -> Bool {
        // Load file
        guard let fileContents = try? NSAttributedString(url: fileURL, options: [:], documentAttributes: nil) else { return false }
        
        // Split contents page wise, and into the notes of columns
        let sections = NotesDocument.sections(of: fileContents)
        contents = sections.pages
        columnNotes = sections.columnNotes
        
        return true
    }
    
    
    /**
     Saves the `contents` to the file at the specified path
     */
    func save(to fileURL: URL) -> Bool {
        let output = NSMutableAttributedString(attributedString: NotesDocument.fileContents(pages: contents, columnNotes: columnNotes, columnName: { page in
            SlideMapController.map.columnName(ofPage: page)
        }))
        
        // Save notes with black font color
        output.setFontColor(.black)
        
        guard let outputData = output.rtf(from: NSRange(location: 0, length: output.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.html]) else { return false }
        do {
            try outputData.write(to: fileURL)
            self.url = fileURL
        } catch _ {
            return false
        }
        
        // All changes were saved
        isDocumentEdited = false
        
        return true
    }
    
    
    /**
     Saves the `contents` to the file specified in the `url` property.
     */
    func save() -> Bool {
        guard self.url != nil else { return false }
        return save(to: self.url!)
    }
    
    
    /** Fills the `contents` array with empty `NSAttributed`, until the `targetCount` is reached. */
    func fillContents(to targetCount: Int) {
        while contents.count < targetCount {
            contents.append(NSAttributedString(string: ""))
        }
    }
    
    
    
    
    // MARK: - File Format
    
    /** Starts the notes of a page, followed by the page number. */
    static let pageSeparator = "#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-"
    
    /** Starts the notes of a column, followed by the name of the column. The notes belong to the column, which starts at the next page. */
    static let columnSeparator = "#SLIDEPILOT-NOTES-COLUMN-SEPARATOR#-Column-"
    
    private static let sectionPattern = try! NSRegularExpression(pattern: "(#SLIDEPILOT-NOTES-PAGE-SEPARATOR#-Page-[0-9]*\n)|(#SLIDEPILOT-NOTES-COLUMN-SEPARATOR#[^\n]*\n)")
    
    
    /**
     Splits the text of a notes file into the notes of the pages and of the columns.
     
     Every page has a section, in the order of the pages. In a deck with stacks, the notes of a column are in a section right before the section of the column's first page. Older versions of SlidePilot only know the sections of pages, so they keep the pages in order and show the notes of a column as part of the previous page's notes.
     */
    static func sections(of text: NSAttributedString) -> (pages: [NSAttributedString], columnNotes: [Int: NSAttributedString]) {
        let string = text.string as NSString
        let matches = sectionPattern.matches(in: text.string, range: NSRange(location: 0, length: string.length))
        
        var pages = [NSAttributedString]()
        var columnNotes = [Int: NSAttributedString]()
        for (index, separator) in matches.enumerated() {
            let start = separator.range.location + separator.range.length
            let end = index + 1 < matches.count ? matches[index + 1].range.location : string.length
            var range = NSRange(location: start, length: end - start)
            
            // Remove the line break, which ends every section
            if range.length > 0, string.substring(with: NSRange(location: range.location + range.length - 1, length: 1)) == "\n" {
                range.length -= 1
            }
            
            let section = text.attributedSubstring(from: range)
            if separator.range(at: 1).location != NSNotFound {
                pages.append(section)
            } else if section.length > 0 {
                columnNotes[pages.count] = section
            }
        }
        
        return (pages, columnNotes)
    }
    
    
    /**
     Joins the notes of the pages and of the columns into the text of a notes file.
     
     - parameters:
        - columnName: The name of the column, which starts at a page, written next to the column's notes for people editing the file.
     */
    static func fileContents(pages: [NSAttributedString], columnNotes: [Int: NSAttributedString], columnName: (Int) -> String?) -> NSAttributedString {
        let output = NSMutableAttributedString()
        for (i, pageContent) in pages.enumerated() {
            if let notes = columnNotes[i], notes.length > 0 {
                let name = (columnName(i) ?? "").components(separatedBy: .newlines).joined(separator: " ")
                output.append(NSAttributedString(string: columnSeparator + name + "\n"))
                output.append(notes)
                output.append(NSAttributedString(string: "\n"))
            }
            output.append(NSAttributedString(string: "\(pageSeparator)\(i+1)\n"))
            output.append(pageContent)
            output.append(NSAttributedString(string: "\n"))
        }
        return output
    }
    
    
    
    
    // MARK: - Slides with Steps and Stacks
    
    /**
     The page, whose notes are shown and edited on a page.
     
     In a deck with stacks, the steps of a slide share the notes of its first step, unless a step has notes of its own. Otherwise every page has its own notes.
     */
    func notesPage(forPage page: Int, in map: SlideMap) -> Int {
        guard map.isTwoDimensional,
              let first = map.cell(containing: page).first, first != page,
              contents.indices.contains(page), contents.indices.contains(first) else { return page }
        return NotesDocument.hasText(contents[page]) ? page : first
    }
    
    
    /** The first page of the column, which contains a page. The notes of the column are stored with it. `nil` in a deck without stacks. */
    static func columnNotesPage(forPage page: Int, in map: SlideMap) -> Int? {
        guard map.isTwoDimensional, let position = map.position(ofPage: page) else { return nil }
        return map.columns[position.column].first?.first
    }
    
    
    /** The notes shown on a page: the notes of its column, followed by the notes of its slide. */
    func presentedNotes(forPage page: Int, in map: SlideMap) -> NSAttributedString {
        let notesPage = self.notesPage(forPage: page, in: map)
        let slideNotes = contents.indices.contains(notesPage) ? contents[notesPage] : NSAttributedString()
        
        guard let columnPage = NotesDocument.columnNotesPage(forPage: page, in: map),
              let notes = columnNotes[columnPage], NotesDocument.hasText(notes) else { return slideNotes }
        
        let presented = NSMutableAttributedString(attributedString: notes)
        if NotesDocument.hasText(slideNotes) {
            presented.append(NSAttributedString(string: "\n\n"))
            presented.append(slideNotes)
        }
        return presented
    }
    
    
    /** Whether notes contain more than white space. */
    static func hasText(_ notes: NSAttributedString) -> Bool {
        return !notes.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    
    
    
    // MARK: Modify
    
    func setFontSize(to pointSize: CGFloat) {
        for (i, item) in contents.enumerated() {
            let mutable = NSMutableAttributedString(attributedString: item)
            mutable.setFont(NSFont.systemFont(ofSize: pointSize))
            contents[i] = mutable
        }
        for (page, item) in columnNotes {
            let mutable = NSMutableAttributedString(attributedString: item)
            mutable.setFont(NSFont.systemFont(ofSize: pointSize))
            columnNotes[page] = mutable
        }
        isDocumentEdited = true
    }
    
    
    func setFontColor(to color: NSColor) {
        for (i, item) in contents.enumerated() {
            let mutable = NSMutableAttributedString(attributedString: item)
            mutable.setFontColor(color)
            contents[i] = mutable
        }
        for (page, item) in columnNotes {
            let mutable = NSMutableAttributedString(attributedString: item)
            mutable.setFontColor(color)
            columnNotes[page] = mutable
        }
        isDocumentEdited = true
    }
}
