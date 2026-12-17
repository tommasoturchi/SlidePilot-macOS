//
//  SlideMap.swift
//  SlidePilot
//

import Foundation

/**
 The two-dimensional structure of a deck, as in reveal.js.
 
 - A **column** is a main slide. Columns run from left to right.
 - A **cell** is a slide within a column. Cells stack downwards, and every column has at least one.
 - A **step** is one PDF page within a cell, e.g. a build step or Beamer overlay. Every cell has at least one.
 
 The order of the pages in the file stays the linear order, and everything keyed by page (notes, drawings, layout) keeps using the physical page index.
 */
struct SlideMap: Equatable {
    
    /** How a page relates to the page before it. Together, the roles of all pages describe the whole structure. */
    enum Role: String, Codable, Equatable {
        /** The page starts a new column. The first page always does. */
        case column
        /** The page starts a new cell below the cell of the previous page, in the same column. */
        case cell
        /** The page is the next step of the cell of the previous page. */
        case step
    }
    
    
    /** The position of a page in the map. All values are 0-based. */
    struct Position: Equatable, Hashable {
        var column: Int
        var cell: Int
        var step: Int
    }
    
    
    /** The page indices of each step, by column and cell: `columns[column][cell][step]`. */
    let columns: [[[Int]]]
    
    /** The label of each page. */
    let labels: [String]
    
    /** The role of each page. */
    let roles: [Role]
    
    /** The position of each page. */
    private let positions: [Position]
    
    
    /**
     Creates the map described by the roles of the pages.
     
     - parameters:
        - labels: The label of each page.
        - roles: The role of each page. Missing roles count as `.column`, and the first page always starts a column.
     */
    init(labels: [String], roles: [Role]) {
        var columns = [[[Int]]]()
        var positions = [Position]()
        var normalizedRoles = [Role]()
        
        for page in labels.indices {
            let role: Role = (page == 0 || page >= roles.count) ? .column : roles[page]
            switch role {
            case .column:
                columns.append([[page]])
            case .cell:
                columns[columns.count - 1].append([page])
            case .step:
                let column = columns.count - 1
                columns[column][columns[column].count - 1].append(page)
            }
            
            let column = columns.count - 1
            let cell = columns[column].count - 1
            positions.append(Position(column: column, cell: cell, step: columns[column][cell].count - 1))
            normalizedRoles.append(role)
        }
        
        self.columns = columns
        self.labels = labels
        self.roles = normalizedRoles
        self.positions = positions
    }
    
    
    /** Creates the map of a deck from the labels of its pages. */
    init(labels: [String]) {
        self.init(labels: labels, roles: SlideLabel.roles(for: labels))
    }
    
    
    /** A map in which every page is a column of its own, labelled with its page number. */
    static func linear(pageCount: Int) -> SlideMap {
        return SlideMap(labels: (0..<max(0, pageCount)).map { "\($0 + 1)" }, roles: [])
    }
    
    
    
    // MARK: - Lookup
    
    var pageCount: Int {
        return labels.count
    }
    
    
    /** Whether at least one column has more than one cell. Only then the arrow keys move in two dimensions. */
    var isTwoDimensional: Bool {
        return columns.contains { $0.count > 1 }
    }
    
    
    /** The position of a page, or `nil` if there is no such page. */
    func position(ofPage page: Int) -> Position? {
        guard positions.indices.contains(page) else { return nil }
        return positions[page]
    }
    
    
    /** The page at a position, or `nil` if there is no such position. */
    func page(at position: Position) -> Int? {
        guard columns.indices.contains(position.column),
              columns[position.column].indices.contains(position.cell),
              columns[position.column][position.cell].indices.contains(position.step) else { return nil }
        return columns[position.column][position.cell][position.step]
    }
    
    
    /** The pages of the cell, which contains the given page. */
    func cell(containing page: Int) -> [Int] {
        guard let position = position(ofPage: page) else { return [] }
        return columns[position.column][position.cell]
    }
    
    
    /** The name of the column, which contains a page: the main number of its first label (4 for a column starting at 4a), or else the label itself (e.g. Backup). */
    func columnName(ofPage page: Int) -> String? {
        guard let position = position(ofPage: page), let first = columns[position.column].first?.first else { return nil }
        let label = labels[first]
        return SlideLabel(label).mainNumber.map { String($0) } ?? label
    }
    
    
    /** The first page of the next column, which is where the next column starts. */
    func nextColumnStart(after page: Int) -> Int? {
        guard let position = position(ofPage: page) else { return nil }
        return self.page(at: Position(column: position.column + 1, cell: 0, step: 0))
    }
    
    
    /**
     Describes the structure with the labels of the pages: columns in brackets, cells separated by `/` and steps by `+`.
     
     For example `[1] [2+2+2] [3] [4a / 4b] [5]`.
     */
    var structureDescription: String {
        return columns.map { column in
            "[" + column.map { cell in cell.map { labels[$0] }.joined(separator: "+") }.joined(separator: " / ") + "]"
        }.joined(separator: " ")
    }
    
    
    
    // MARK: - Finding Pages
    
    /**
     Finds the page a presenter means by a label (e.g. `4b`) or a page number.
     
     - parameters:
        - query: The label or page number.
        - preferLabels: Whether a label wins over a page number, when the query is both. Otherwise a number is always a page number.
     
     - returns:
     The first page with the label (the first step of its cell), or the page with the number. `nil` if nothing matches.
     */
    func page(matching query: String, preferLabels: Bool) -> Int? {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return nil }
        
        let pageNumber: Int? = {
            guard let number = Int(query), number >= 1, number <= pageCount else { return nil }
            return number - 1
        }()
        let labelledPage = labels.firstIndex(of: query)
            ?? labels.firstIndex(where: { $0.compare(query, options: [.caseInsensitive, .widthInsensitive]) == .orderedSame })
        
        if preferLabels {
            return labelledPage ?? pageNumber
        } else if Int(query) != nil {
            return pageNumber
        } else {
            return labelledPage
        }
    }
}




/** Reads the structure of a deck from the labels of its pages. */
enum SlideLabel: Equatable {
    
    /** A main slide, e.g. `4`. */
    case main(Int)
    /** A slide below a main slide, e.g. `4a`, `4-a`, `4-1` or `4.1`. */
    case sub(main: Int)
    /** Any other label, e.g. `i`, `A-1` or `Backup`. Such a page starts a column of its own. */
    case other
    
    
    /** Main number, followed by a sub-index of letters or digits (4a, 4-a, 4-1, 4.1). */
    private static let subIndexPattern = try! NSRegularExpression(pattern: "^(\\d+)(?:[-.]?([A-Za-z]+)|[-.](\\d+))$")
    
    /** Only digits, a main slide. */
    private static let mainPattern = try! NSRegularExpression(pattern: "^(\\d+)$")
    
    
    init(_ label: String) {
        let label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if let main = SlideLabel.mainNumber(of: label, matching: SlideLabel.mainPattern) {
            self = .main(main)
        } else if let main = SlideLabel.mainNumber(of: label, matching: SlideLabel.subIndexPattern) {
            self = .sub(main: main)
        } else {
            self = .other
        }
    }
    
    
    private static func mainNumber(of label: String, matching pattern: NSRegularExpression) -> Int? {
        guard let match = pattern.firstMatch(in: label, range: NSRange(label.startIndex..., in: label)),
              let mainRange = Range(match.range(at: 1), in: label) else { return nil }
        return Int(label[mainRange])
    }
    
    
    /** The main number of the column, which this label starts or belongs to. */
    var mainNumber: Int? {
        switch self {
        case .main(let main), .sub(let main):
            return main
        case .other:
            return nil
        }
    }
    
    
    /**
     Classifies the pages of a deck by their labels.
     
     Walking the pages in order:
     1. A page with the same label as the previous page is the next step of the current cell.
     2. A page with a sub-index, whose main number is the one of the current column, starts a new cell in that column.
     3. Any other page starts a new column.
     
     Only consecutive pages group, so a label that appears again later (e.g. a recap) starts a new column. The sub-index itself is never decoded, the order of the pages already sorts the cells.
     */
    static func roles(for labels: [String]) -> [SlideMap.Role] {
        var roles = [SlideMap.Role]()
        var currentColumnMain: Int?
        
        for (page, label) in labels.enumerated() {
            let parsed = SlideLabel(label)
            
            if page > 0, normalized(label) == normalized(labels[page - 1]) {
                roles.append(.step)
            } else if page > 0, case .sub(let main) = parsed, main == currentColumnMain {
                roles.append(.cell)
            } else {
                roles.append(.column)
                currentColumnMain = parsed.mainNumber
            }
        }
        
        return roles
    }
    
    
    private static func normalized(_ label: String) -> String {
        return label.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
