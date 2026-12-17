//
//  SlideNavigation.swift
//  SlidePilot
//

import Foundation

/** A request to move to another page. */
enum NavigationCommand: Equatable {
    
    /** The next page in file order, e.g. Space, Return, Page Down or a clicker. */
    case next
    /** The previous page in file order, e.g. Page Up, Backspace or a clicker. */
    case previous
    /** The first page. */
    case first
    /** The last page. */
    case last
    
    /** The next step, otherwise the next column. With `skipSteps` the remaining steps of the current cell are skipped. */
    case right(skipSteps: Bool)
    /** The previous step, otherwise the previous column. With `skipSteps` the remaining steps of the current cell are skipped. */
    case left(skipSteps: Bool)
    /** The next step, otherwise the next cell of the column. With `skipSteps` the remaining steps of the current cell are skipped. */
    case down(skipSteps: Bool)
    /** The previous step, otherwise the previous cell of the column. With `skipSteps` the remaining steps of the current cell are skipped. */
    case up(skipSteps: Bool)
    
    
    /** The command in file order, which the arrow keys perform in a deck without stacks. */
    var linear: NavigationCommand {
        switch self {
        case .right, .down:
            return .next
        case .left, .up:
            return .previous
        default:
            return self
        }
    }
    
    
    /** The direction a move with this command goes in the two-dimensional map. */
    var direction: NavigationDirection {
        switch self {
        case .right:
            return .right
        case .left:
            return .left
        case .down:
            return .down
        case .up:
            return .up
        case .next, .previous, .first, .last:
            return .none
        }
    }
}




/** The direction of a move in the two-dimensional map, e.g. to slide the next page in from that side. */
enum NavigationDirection: String {
    case none, left, right, up, down
    
    var isVertical: Bool {
        return self == .up || self == .down
    }
}




extension SlideMap {
    
    /**
     The page a command leads to.
     
     - parameters:
        - command: The navigation command.
        - page: The current page.
        - twoDimensional: Whether the arrow keys move in two dimensions. Otherwise they move in file order.
     
     - returns:
     The page to show, or `nil` if the command doesn't move, e.g. at the bottom of a column or at the end of the deck.
     */
    func target(of command: NavigationCommand, from page: Int, twoDimensional: Bool) -> Int? {
        guard pageCount > 0 else { return nil }
        let command = twoDimensional ? command : command.linear
        let target: Int?
        
        switch command {
        case .next:
            target = page + 1
        case .previous:
            target = page - 1
        case .first:
            target = 0
        case .last:
            target = pageCount - 1
        case .right(let skipSteps):
            target = targetRight(from: page, skipSteps: skipSteps)
        case .left(let skipSteps):
            target = targetLeft(from: page, skipSteps: skipSteps)
        case .down(let skipSteps):
            target = targetDown(from: page, skipSteps: skipSteps)
        case .up(let skipSteps):
            target = targetUp(from: page, skipSteps: skipSteps)
        }
        
        guard let result = target, result >= 0, result < pageCount, result != page else { return nil }
        return result
    }
    
    
    /** The next step of the current cell if one remains, otherwise the first step of the next column's top cell. */
    private func targetRight(from page: Int, skipSteps: Bool) -> Int? {
        guard let position = position(ofPage: page) else { return nil }
        if !skipSteps, let nextStep = self.page(at: Position(column: position.column, cell: position.cell, step: position.step + 1)) {
            return nextStep
        }
        return self.page(at: Position(column: position.column + 1, cell: 0, step: 0))
    }
    
    
    /** The previous step of the current cell if there is one, otherwise the last step of the previous column's top cell. */
    private func targetLeft(from page: Int, skipSteps: Bool) -> Int? {
        guard let position = position(ofPage: page) else { return nil }
        if !skipSteps, position.step > 0 {
            return self.page(at: Position(column: position.column, cell: position.cell, step: position.step - 1))
        }
        guard position.column > 0 else { return nil }
        return columns[position.column - 1][0].last
    }
    
    
    /** The next step if one remains, otherwise the first step of the next cell. Nothing at the bottom of a column. */
    private func targetDown(from page: Int, skipSteps: Bool) -> Int? {
        guard let position = position(ofPage: page) else { return nil }
        if !skipSteps, let nextStep = self.page(at: Position(column: position.column, cell: position.cell, step: position.step + 1)) {
            return nextStep
        }
        return self.page(at: Position(column: position.column, cell: position.cell + 1, step: 0))
    }
    
    
    /** The previous step if there is one, otherwise the last step of the previous cell. Nothing at the top of a column. */
    private func targetUp(from page: Int, skipSteps: Bool) -> Int? {
        guard let position = position(ofPage: page) else { return nil }
        if !skipSteps, position.step > 0 {
            return self.page(at: Position(column: position.column, cell: position.cell, step: position.step - 1))
        }
        guard position.cell > 0 else { return nil }
        return columns[position.column][position.cell - 1].last
    }
}
