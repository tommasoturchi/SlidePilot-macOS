//
//  SlideMapController.swift
//  SlidePilot
//

import Foundation
import PDFKit

/**
 Keeps the two-dimensional map of the open document.
 
 The structure comes from the structure set by hand (stored next to the PDF), then from the page labels, and otherwise every page is a column of its own. The map is rebuilt when a document is (re)loaded, when the notes are split off the pages or not anymore, and when the preferences change.
 */
class SlideMapController {
    
    /** The map of the open document. */
    public private(set) static var map = SlideMap.linear(pageCount: 0)
    
    /** The roles of the pages, as read from the labels (also while labels aren't used for navigation). */
    private static var labelRoles = [SlideMap.Role]()
    
    /** The roles set by hand, by page index. */
    public private(set) static var manualRoles = [Int: SlideMap.Role]()
    
    
    /** Whether the arrow keys move in two dimensions, i.e. at least one column of the map has more than one cell. */
    public static var isTwoDimensional: Bool {
        return map.isTwoDimensional
    }
    
    
    /** Whether a structure was set by hand. */
    public static var hasManualStructure: Bool {
        return !manualRoles.isEmpty
    }
    
    
    
    // MARK: - Building
    
    /** Loads the structure set by hand for a newly (re)loaded document and builds its map. */
    public static func documentDidLoad(sender: Any?) {
        // A changed PDF doesn't match the stored overrides anymore, so they are ignored
        manualRoles = DocumentController.document?.documentURL.flatMap { SlideMapOverrides.load(forDocumentAt: $0)?.roles } ?? [:]
        rebuild(sender: sender)
    }
    
    
    /**
     Rebuilds the map for the current document, display mode and preferences, and sends a notification that it changed.
     
     Called before the notifications about the document or notes position are sent, so that their subscribers see the new map.
     */
    public static func rebuild(sender: Any?) {
        let labels = DocumentController.document?.slideLabels(slidesWithNotes: DisplayController.notesPosition != .none) ?? []
        labelRoles = SlideLabel.roles(for: labels)
        map = SlideMap(labels: labels, roles: SlideMapOverrides.apply(manualRoles, to: baseRoles))
        NotificationCenter.default.post(name: .didChangeSlideMap, object: sender)
    }
    
    
    /** The roles without the structure set by hand: from the labels, or every page a column if labels aren't used. */
    private static var baseRoles: [SlideMap.Role] {
        return PreferencesController.usePageLabelsForNavigation ? labelRoles : labelRoles.map { _ in .column }
    }
    
    
    
    // MARK: - Navigation
    
    /** The page a command leads to from the given page, or `nil` if it doesn't move. */
    public static func target(of command: NavigationCommand, from page: Int) -> Int? {
        return map.target(of: command, from: page, twoDimensional: isTwoDimensional)
    }
    
    
    /** The page a presenter means by a label (e.g. `4b`) or a page number. In a two-dimensional deck, labels win over page numbers. */
    public static func page(matching query: String) -> Int? {
        return map.page(matching: query, preferLabels: isTwoDimensional)
    }
    
    
    /** Describes the position of a page, e.g. `4b · Column 6/11 · Cell 2/2 · Step 1/3 · Page 7 of 20`. */
    public static func readout(forPage page: Int) -> String {
        guard let position = map.position(ofPage: page) else { return "" }
        let column = map.columns[position.column]
        return String(format: NSLocalizedString("Slide Position Readout", comment: "Position of the current page in the 2D map: label, column, cell, step and page."),
                      map.labels[page],
                      position.column + 1, map.columns.count,
                      position.cell + 1, column.count,
                      position.step + 1, column[position.cell].count,
                      page + 1, map.pageCount)
    }
    
    
    
    // MARK: - Structure Set by Hand
    
    /**
     Sets the role of pages by hand and stores it next to the PDF.
     
     - parameters:
        - role: The new role, or `nil` to use the role read from the labels again.
        - pages: The page indices. The first page always starts a column.
     */
    public static func setManualRole(_ role: SlideMap.Role?, forPages pages: [Int], sender: Any?) {
        let base = baseRoles
        for page in pages where page > 0 && page < map.pageCount {
            // Leave out roles, which neither the labels nor the current preferences would change, so that the file stays small
            if let role = role, role != labelRoles[page] || role != base[page] {
                manualRoles[page] = role
            } else {
                manualRoles.removeValue(forKey: page)
            }
        }
        saveManualRoles()
        rebuild(sender: sender)
    }
    
    
    /** Removes the whole structure set by hand. */
    public static func resetManualStructure(sender: Any?) {
        manualRoles.removeAll()
        saveManualRoles()
        rebuild(sender: sender)
    }
    
    
    private static func saveManualRoles() {
        guard let documentURL = DocumentController.document?.documentURL else { return }
        SlideMapOverrides.save(manualRoles, forDocumentAt: documentURL)
    }
    
    
    
    // MARK: - Subscribe
    
    /** Subscribes a target to all `.didChangeSlideMap` notifications sent by `SlideMapController`. */
    public static func subscribe(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeSlideMap, object: nil)
    }
    
    
    /** Unsubscribes a target from all notifications sent by `SlideMapController`. */
    public static func unsubscribe(target: Any) {
        NotificationCenter.default.removeObserver(target, name: .didChangeSlideMap, object: nil)
    }
}




extension Notification.Name {
    static let didChangeSlideMap = Notification.Name("didChangeSlideMap")
}
