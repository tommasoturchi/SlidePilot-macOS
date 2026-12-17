//
//  Notification-Name+Extension.swift
//  SlidePilot
//
//  Created by Pascal Braband on 24.04.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Foundation

class PageController {
    
    public private(set) static var currentPage = 0
    
    /** Stores the previously selected page. This is not necessarily the current page - 1, because jumps are possible. */
    public private(set) static var previousPage = 0
    
    public private(set) static var isPageSwitchingEnabled = true
    
    
    /** Enables/disables being able to switch pages. */
    public static func enablePageSwitching(_ isEnabled: Bool, sender: Any?) {
        isPageSwitchingEnabled = isEnabled
        NotificationCenter.default.post(name: .didChangePageSwitchingEnabled, object: sender)
    }
    
    
    
    /** Sends a notification, that the next page was selected. */
    public static func nextPage(sender: Any?) {
        selectPage(at: currentPage+1, sender: sender)
    }
    
    
    /** Sends a notification, that the previous page was selected. */
    public static func previousPage(sender: Any?) {
        selectPage(at: currentPage-1, sender: sender)
    }
    
    
    /**
     Moves according to a navigation command, e.g. a key press.
     
     In a deck with stacks of slides, the arrow keys move in two dimensions, otherwise every command moves in file order. At the bottom or top of a column, a notification lets the presenter display show that there is nothing below or above.
     */
    public static func navigate(_ command: NavigationCommand, sender: Any?) {
        // Only continue if page switching is enabled
        guard isPageSwitchingEnabled else { return }
        
        let map = SlideMapController.map
        let isTwoDimensional = SlideMapController.isTwoDimensional
        
        guard let target = SlideMapController.target(of: command, from: currentPage) else {
            if isTwoDimensional, command.direction.isVertical {
                NotificationCenter.default.post(name: .didHitNavigationEdge, object: sender, userInfo: [NavigationDirection.userInfoKey: command.direction])
            }
            return
        }
        
        // Moves between the steps of a cell don't have a direction, they build up the same slide
        let movesToOtherCell = map.cell(containing: target) != map.cell(containing: currentPage)
        let direction = isTwoDimensional && movesToOtherCell ? command.direction : .none
        selectPage(at: target, direction: direction, sender: sender)
    }
    
    
    /** Sends a notification, that the page was changed. With the corresponding page as user info. */
    public static func selectPage(at index: Int, sender: Any?) {
        selectPage(at: index, direction: .none, sender: sender)
    }
    
    
    /**
     Sends a notification, that the page was changed.
     
     - parameters:
        - direction: The direction of the move in the two-dimensional map, sent as user info, e.g. for transitions.
     */
    public static func selectPage(at index: Int, direction: NavigationDirection, sender: Any?) {
        // Only continue if page switching is enabled
        guard isPageSwitchingEnabled else { return }
        
        if isValidIndex(index) {
            previousPage = currentPage
            currentPage = index
            NotificationCenter.default.post(name: .didSelectPage, object: sender, userInfo: [NavigationDirection.userInfoKey: direction])
        }
    }
    
    
    /** Selects the previous page and sends a notification, that the page was changed. */
    public static func selectPreviousPage(sender: Any?) {
        selectPage(at: previousPage, sender: sender)
    }


    /**
     Shows the current page again after the document was reloaded, or the last page if the new document is too short.

     The page views start at the first page of a new document, so this also works while page switching is disabled.
     */
    public static func restoreCurrentPage(sender: Any?) {
        let lastPage = max(0, DocumentController.pageCount - 1)
        currentPage = min(currentPage, lastPage)
        previousPage = min(previousPage, lastPage)
        NotificationCenter.default.post(name: .didSelectPage, object: sender)
    }


    private static func isValidIndex(_ index: Int) -> Bool {
        return index >= 0 && index < DocumentController.pageCount
    }
    
    
    /** Subscribes a target to all `.didSelectPage` notifications sent by `PageController`. */
    public static func subscribe(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didSelectPage, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangePageSwitchingEnabled` notification sent by `PageController`. */
    public static func subscribePageSwitchingEnabled(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangePageSwitchingEnabled, object: nil)
    }
    
    
    /** Subscribes a target to all `.didHitNavigationEdge` notifications sent by `PageController`, i.e. when there is nothing below or above in a column. */
    public static func subscribeNavigationEdge(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didHitNavigationEdge, object: nil)
    }
    
    
    /** Unsubscribes a target from all notifications sent by `PageController`. */
    public static func unsubscribe(target: Any) {
        NotificationCenter.default.removeObserver(target, name: .didSelectPage, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangePageSwitchingEnabled, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didHitNavigationEdge, object: nil)
    }
}




extension Notification.Name {
    static let didSelectPage = Notification.Name("didSelectPage")
    static let didChangePageSwitchingEnabled = Notification.Name("didChangePageSwitchingEnabled")
    static let didHitNavigationEdge = Notification.Name("didHitNavigationEdge")
}




extension NavigationDirection {
    /** The key of the direction in the user info of `.didSelectPage` and `.didHitNavigationEdge` notifications. */
    static let userInfoKey = "direction"
    
    /** The direction sent with a notification, `.none` if there is none. */
    init(notification: Notification) {
        self = notification.userInfo?[NavigationDirection.userInfoKey] as? NavigationDirection ?? .none
    }
}
