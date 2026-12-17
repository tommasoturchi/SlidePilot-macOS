//
//  SlideStructureMenu.swift
//  SlidePilot
//

import Cocoa

/**
 The context menu of a thumbnail, which changes the structure of the slides by hand: stack slides below the previous column, merge pages into the steps of one slide, or split them again.
 
 The structure set by hand is stored next to the PDF.
 */
enum SlideStructureMenu {
    
    /** The menu for a cell of the overview, with the pages of its steps. */
    static func menu(forCell pages: [Int]) -> NSMenu? {
        let map = SlideMapController.map
        guard let first = pages.first, let position = map.position(ofPage: first) else { return nil }
        
        let menu = NSMenu()
        menu.autoenablesItems = false
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Stack Under Previous Column", comment: "Menu item, which moves a slide below the slides of the previous column."),
                                    isEnabled: position.cell == 0 && position.column > 0) {
            SlideMapController.setManualRole(.cell, forPages: [first], sender: nil)
        })
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Move to New Column", comment: "Menu item, which makes a slide of a stack a column of its own."),
                                    isEnabled: position.cell > 0) {
            SlideMapController.setManualRole(.column, forPages: [first], sender: nil)
        })
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Merge with Previous Slide", comment: "Menu item, which makes the pages of a slide steps of the previous slide."),
                                    isEnabled: first > 0) {
            SlideMapController.setManualRole(.step, forPages: [first], sender: nil)
        })
        
        // Split steps into slides of the same stack, or into columns if the slide isn't part of a stack
        let splitRole: SlideMap.Role = map.columns[position.column].count > 1 ? .cell : .column
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Split Steps into Slides", comment: "Menu item, which makes every step of a slide a slide of its own."),
                                    isEnabled: pages.count > 1) {
            SlideMapController.setManualRole(splitRole, forPages: Array(pages.dropFirst()), sender: nil)
        })
        
        addResetItems(to: menu, pages: pages)
        return menu
    }
    
    
    /** The menu for a page of the list of thumbnails. */
    static func menu(forPage page: Int) -> NSMenu? {
        let map = SlideMapController.map
        guard page >= 0, page < map.pageCount else { return nil }
        let role = map.roles[page]
        
        let menu = NSMenu()
        menu.autoenablesItems = false
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Stack Under Previous Slide", comment: "Menu item, which moves a page below the previous slide."),
                                    isEnabled: page > 0 && role != .cell) {
            SlideMapController.setManualRole(.cell, forPages: [page], sender: nil)
        })
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Merge with Previous Slide", comment: "Menu item, which makes the pages of a slide steps of the previous slide."),
                                    isEnabled: page > 0 && role != .step) {
            SlideMapController.setManualRole(.step, forPages: [page], sender: nil)
        })
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Make Separate Slide", comment: "Menu item, which makes a page a column of its own."),
                                    isEnabled: page > 0 && role != .column) {
            SlideMapController.setManualRole(.column, forPages: [page], sender: nil)
        })
        
        addResetItems(to: menu, pages: [page])
        return menu
    }
    
    
    private static func addResetItems(to menu: NSMenu, pages: [Int]) {
        menu.addItem(NSMenuItem.separator())
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Use Page Labels for This Slide", comment: "Menu item, which removes the structure set by hand from a slide."),
                                    isEnabled: pages.contains { SlideMapController.manualRoles[$0] != nil }) {
            SlideMapController.setManualRole(nil, forPages: pages, sender: nil)
        })
        
        menu.addItem(ActionMenuItem(title: NSLocalizedString("Reset Structure Set by Hand", comment: "Menu item, which removes the whole structure set by hand."),
                                    isEnabled: SlideMapController.hasManualStructure) {
            SlideMapController.resetManualStructure(sender: nil)
        })
    }
}




/** A menu item, which performs a closure. */
class ActionMenuItem: NSMenuItem {
    
    private let handler: () -> Void
    
    init(title: String, isEnabled: Bool = true, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(performHandler), keyEquivalent: "")
        self.target = self
        self.isEnabled = isEnabled
    }
    
    
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    
    @objc private func performHandler() {
        handler()
    }
}
