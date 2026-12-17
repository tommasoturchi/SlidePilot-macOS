//
//  PageLabels.swift
//  SlidePilot
//

import Foundation
import PDFKit

/** One range of a PDF's `/PageLabels` number tree: the pages from `start` on are labelled `prefix` + the number in `style`. */
struct PageLabelRange: Equatable {
    
    enum Style: String {
        case decimal = "D"
        case upperRoman = "R"
        case lowerRoman = "r"
        case upperLetters = "A"
        case lowerLetters = "a"
    }
    
    /** The (logical) page index where the range starts. */
    var start: Int
    /** The numbering style, or `nil` for labels which only consist of the prefix. */
    var style: Style?
    var prefix: String = ""
    /** The number of the first page of the range. */
    var firstNumber: Int = 1
    
    
    func label(at index: Int) -> String {
        guard let style = style else { return prefix }
        return prefix + PageLabelRange.format(firstNumber + index - start, style: style)
    }
    
    
    static func format(_ number: Int, style: Style) -> String {
        // Numbers below 1 cannot be written as roman numerals or letters
        guard number >= 1 else { return "\(number)" }
        
        switch style {
        case .decimal:
            return "\(number)"
        case .upperRoman:
            return roman(number)
        case .lowerRoman:
            return roman(number).lowercased()
        case .upperLetters:
            return letters(number)
        case .lowerLetters:
            return letters(number).lowercased()
        }
    }
    
    
    private static func roman(_ number: Int) -> String {
        let numerals: [(Int, String)] = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"),
                                         (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var remainder = number
        var result = ""
        for (value, numeral) in numerals {
            while remainder >= value {
                result += numeral
                remainder -= value
            }
        }
        return result
    }
    
    
    /** A to Z for the first 26 numbers, then AA to ZZ, then AAA to ZZZ, and so on. */
    private static func letters(_ number: Int) -> String {
        let letter = Character(UnicodeScalar(UInt8(65 + (number - 1) % 26)))
        return String(repeating: letter, count: (number - 1) / 26 + 1)
    }
}




/** The page labels of a PDF, as written in the `/PageLabels` number tree of its catalog. */
struct PageLabelTree: Equatable {
    
    /** The ranges, sorted by their start. */
    let ranges: [PageLabelRange]
    
    /** The largest key of the tree. */
    var largestKey: Int? {
        return ranges.last?.start
    }
    
    
    init(ranges: [PageLabelRange]) {
        self.ranges = ranges.sorted { $0.start < $1.start }
    }
    
    
    /** The label at a (logical) page index, or `nil` if no range covers it. */
    func label(at index: Int) -> String? {
        guard let range = ranges.last(where: { $0.start <= index }) else { return nil }
        return range.label(at: index)
    }
    
    
    /**
     Labels the physical pages of a document with notes on a second screen.
     
     Beamer's `show notes on second screen` writes a label for each logical page, the slides and their notes alternately, while every physical page shows a slide next to its notes. If the tree counts more pages than the document has, physical page `i` is resolved at logical index `2i`. Otherwise it is resolved at `i`.
     */
    func labelsForSlidesWithNotes(pageCount: Int) -> [String?] {
        let countsLogicalPages = (largestKey ?? 0) >= pageCount
        return (0..<pageCount).map { label(at: countsLogicalPages ? 2 * $0 : $0) }
    }
    
    
    
    // MARK: - Reading
    
    /** Reads the tree of a PDF document, `nil` if the document has no page labels. */
    init?(document: CGPDFDocument) {
        guard let catalog = document.catalog else { return nil }
        var root: CGPDFDictionaryRef?
        guard CGPDFDictionaryGetDictionary(catalog, "PageLabels", &root), let tree = root else { return nil }
        
        var ranges = [PageLabelRange]()
        PageLabelTree.collect(node: tree, into: &ranges, depth: 0)
        guard !ranges.isEmpty else { return nil }
        self.init(ranges: ranges)
    }
    
    
    /** Walks a node of the number tree: leaves have `/Nums`, intermediate nodes have `/Kids`. */
    private static func collect(node: CGPDFDictionaryRef, into ranges: inout [PageLabelRange], depth: Int) {
        // Protect against malformed trees, which reference their own ancestors
        guard depth < 32 else { return }
        
        var nums: CGPDFArrayRef?
        if CGPDFDictionaryGetArray(node, "Nums", &nums), let nums = nums {
            let count = CGPDFArrayGetCount(nums)
            var index = 0
            while index + 1 < count {
                var key: CGPDFInteger = 0
                var value: CGPDFDictionaryRef?
                if CGPDFArrayGetInteger(nums, index, &key),
                   CGPDFArrayGetDictionary(nums, index + 1, &value),
                   let labelDictionary = value {
                    ranges.append(range(start: Int(key), dictionary: labelDictionary))
                }
                index += 2
            }
        }
        
        var kids: CGPDFArrayRef?
        if CGPDFDictionaryGetArray(node, "Kids", &kids), let kids = kids {
            for index in 0..<CGPDFArrayGetCount(kids) {
                var kid: CGPDFDictionaryRef?
                if CGPDFArrayGetDictionary(kids, index, &kid), let kid = kid {
                    collect(node: kid, into: &ranges, depth: depth + 1)
                }
            }
        }
    }
    
    
    private static func range(start: Int, dictionary: CGPDFDictionaryRef) -> PageLabelRange {
        var range = PageLabelRange(start: start, style: nil)
        
        var styleName: UnsafePointer<Int8>?
        if CGPDFDictionaryGetName(dictionary, "S", &styleName), let styleName = styleName {
            range.style = PageLabelRange.Style(rawValue: String(cString: styleName))
        }
        
        var prefix: CGPDFStringRef?
        if CGPDFDictionaryGetString(dictionary, "P", &prefix), let prefix = prefix,
           let text = CGPDFStringCopyTextString(prefix) {
            range.prefix = text as String
        }
        
        var firstNumber: CGPDFInteger = 1
        if CGPDFDictionaryGetInteger(dictionary, "St", &firstNumber) {
            range.firstNumber = Int(firstNumber)
        }
        
        return range
    }
}




extension PDFDocument {
    
    /**
     The label of each page, as the presenter sees it on the slides.
     
     PDFKit resolves the labels, and pages without a label get their 1-based page number. With notes on a second screen, the labels are read from the document's label tree instead, because PDFKit applies the labels of the logical pages (slides and notes alternately) to the physical pages.
     
     - parameters:
        - slidesWithNotes: Whether every page shows a slide together with its notes, i.e. the notes are split off the pages.
     */
    func slideLabels(slidesWithNotes: Bool) -> [String] {
        let pageNumbers = (0..<pageCount).map { "\($0 + 1)" }
        
        var labels: [String?]
        if slidesWithNotes {
            if let cgDocument = documentRef, let tree = PageLabelTree(document: cgDocument) {
                labels = tree.labelsForSlidesWithNotes(pageCount: pageCount)
            } else {
                labels = []
            }
        } else {
            labels = (0..<pageCount).map { page(at: $0)?.label }
        }
        
        return pageNumbers.indices.map { index in
            guard index < labels.count, let label = labels[index], !label.isEmpty else { return pageNumbers[index] }
            return label
        }
    }
}
