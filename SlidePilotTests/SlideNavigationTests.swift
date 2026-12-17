//
//  SlideNavigationTests.swift
//  SlidePilotTests
//

import XCTest
@testable import SlidePilot

class SlideNavigationTests: XCTestCase {
    
    /** [1] [2+2+2] [3] [4a / 4b] [5], with the pages 0 to 7. */
    private let map = SlideMap(labels: ["1", "2", "2", "2", "3", "4a", "4b", "5"])
    
    private let one = 0, twoStep1 = 1, twoStep2 = 2, twoStep3 = 3, three = 4, fourA = 5, fourB = 6, five = 7
    
    
    private func target(_ command: NavigationCommand, from page: Int) -> Int? {
        return map.target(of: command, from: page, twoDimensional: map.isTwoDimensional)
    }
    
    
    func testTheMapHasStacks() {
        XCTAssertEqual(map.structureDescription, "[1] [2+2+2] [3] [4a / 4b] [5]")
        XCTAssertTrue(map.isTwoDimensional)
    }
    
    
    func testFromTheFirstStepOfTwo() {
        XCTAssertEqual(target(.right(skipSteps: false), from: twoStep1), twoStep2)
        XCTAssertEqual(target(.right(skipSteps: true), from: twoStep1), three)
    }
    
    
    func testFromThree() {
        XCTAssertEqual(target(.left(skipSteps: false), from: three), twoStep3)
        XCTAssertNil(target(.down(skipSteps: false), from: three))
    }
    
    
    func testFromFourA() {
        XCTAssertEqual(target(.down(skipSteps: false), from: fourA), fourB)
        XCTAssertEqual(target(.right(skipSteps: false), from: fourA), five)
        XCTAssertEqual(target(.next, from: fourA), fourB)
    }
    
    
    func testFromFourB() {
        XCTAssertEqual(target(.up(skipSteps: false), from: fourB), fourA)
        XCTAssertEqual(target(.left(skipSteps: false), from: fourB), three)
        XCTAssertEqual(target(.next, from: fourB), five)
    }
    
    
    func testStepsOfACell() {
        // Down and up go through the steps before leaving the cell
        XCTAssertEqual(target(.down(skipSteps: false), from: twoStep1), twoStep2)
        XCTAssertEqual(target(.up(skipSteps: false), from: twoStep3), twoStep2)
        XCTAssertEqual(target(.left(skipSteps: false), from: twoStep2), twoStep1)
        
        // Left from the first step goes to the last step of the previous column
        XCTAssertEqual(target(.left(skipSteps: false), from: twoStep1), one)
        XCTAssertEqual(target(.left(skipSteps: true), from: twoStep3), one)
        
        // Without a cell below or above, even skipping steps doesn't move
        XCTAssertNil(target(.down(skipSteps: true), from: twoStep1))
        XCTAssertNil(target(.up(skipSteps: true), from: twoStep3))
    }
    
    
    func testEdgesOfColumnsAndDeck() {
        XCTAssertNil(target(.up(skipSteps: false), from: fourA))
        XCTAssertNil(target(.down(skipSteps: false), from: fourB))
        XCTAssertNil(target(.left(skipSteps: false), from: one))
        XCTAssertNil(target(.right(skipSteps: false), from: five))
        XCTAssertNil(target(.next, from: five))
        XCTAssertNil(target(.previous, from: one))
    }
    
    
    func testFileOrderAndEnds() {
        XCTAssertEqual(target(.previous, from: fourB), fourA)
        XCTAssertEqual(target(.previous, from: three), twoStep3)
        XCTAssertEqual(target(.first, from: fourB), one)
        XCTAssertEqual(target(.last, from: one), five)
        XCTAssertNil(target(.first, from: one))
        XCTAssertNil(target(.last, from: five))
    }
    
    
    func testRightFromALowerCellGoesToTheTopOfTheNextColumn() {
        let map = SlideMap(labels: ["1", "1a", "1b", "2", "2a"])
        XCTAssertEqual(map.target(of: .right(skipSteps: false), from: 2, twoDimensional: true), 3)
        XCTAssertEqual(map.target(of: .left(skipSteps: false), from: 4, twoDimensional: true), 0)
    }
    
    
    func testSkippingStepsOfALowerCell() {
        // [3 / 3a+3a+3a / 3b]
        let map = SlideMap(labels: ["3", "3a", "3a", "3a", "3b"])
        XCTAssertEqual(map.target(of: .down(skipSteps: true), from: 1, twoDimensional: true), 4)
        XCTAssertEqual(map.target(of: .down(skipSteps: false), from: 1, twoDimensional: true), 2)
        XCTAssertEqual(map.target(of: .up(skipSteps: false), from: 4, twoDimensional: true), 3)
        XCTAssertEqual(map.target(of: .up(skipSteps: true), from: 2, twoDimensional: true), 0)
    }
    
    
    /** On any deck without stacks, every key lands on the same page as moving in file order. */
    func testDecksWithoutStacksMoveLinearly() {
        let decks = [["1", "2", "2", "2", "3"],
                     ["i", "ii", "1", "2", "2", "Backup"],
                     ["1", "2", "3", "4", "4", "5"],
                     SlideMap.linear(pageCount: 6).labels]
        let arrows: [(NavigationCommand, Int)] = [(.right(skipSteps: false), 1), (.down(skipSteps: false), 1),
                                                  (.right(skipSteps: true), 1), (.down(skipSteps: true), 1),
                                                  (.left(skipSteps: false), -1), (.up(skipSteps: false), -1),
                                                  (.left(skipSteps: true), -1), (.up(skipSteps: true), -1),
                                                  (.next, 1), (.previous, -1)]
        
        for labels in decks {
            let map = SlideMap(labels: labels)
            XCTAssertFalse(map.isTwoDimensional)
            for page in 0..<map.pageCount {
                for (command, offset) in arrows {
                    let linear = page + offset
                    let expected: Int? = (linear >= 0 && linear < map.pageCount) ? linear : nil
                    XCTAssertEqual(map.target(of: command, from: page, twoDimensional: map.isTwoDimensional), expected,
                                   "\(command) from page \(page) of \(labels)")
                }
            }
        }
    }
    
    
    func testArrowsInFileOrder() {
        XCTAssertEqual(NavigationCommand.right(skipSteps: true).linear, .next)
        XCTAssertEqual(NavigationCommand.down(skipSteps: false).linear, .next)
        XCTAssertEqual(NavigationCommand.left(skipSteps: false).linear, .previous)
        XCTAssertEqual(NavigationCommand.up(skipSteps: true).linear, .previous)
        XCTAssertEqual(NavigationCommand.last.linear, .last)
        // With linear arrow keys, the deck with stacks moves in file order too
        XCTAssertEqual(map.target(of: .down(skipSteps: false), from: three, twoDimensional: false), fourA)
    }
}
