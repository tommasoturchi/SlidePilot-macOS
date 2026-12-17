//
//  NavigationKeyTests.swift
//  SlidePilotTests
//

import XCTest
import PDFKit
@testable import SlidePilot

class NavigationKeyTests: XCTestCase {
    
    private var window: NavigationWindow!
    
    /** The tests run in the app, so the presenter's own preferences are restored afterwards. */
    private let preferenceKeys = [PreferencesController.Keys.usePageLabelsForNavigation.rawValue,
                                  PreferencesController.Keys.arrowKeysMoveLinearly.rawValue]
    private var storedPreferences = [String: Any]()
    
    
    override func setUpWithError() throws {
        for key in preferenceKeys {
            storedPreferences[key] = UserDefaults.standard.object(forKey: key)
        }
        PreferencesController.setUsePageLabelsForNavigation(true, sender: self)
        PreferencesController.setArrowKeysMoveLinearly(false, sender: self)
        window = NavigationWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 200), styleMask: [.titled], backing: .buffered, defer: true)
    }
    
    
    override func tearDownWithError() throws {
        for key in preferenceKeys {
            UserDefaults.standard.set(storedPreferences[key], forKey: key)
        }
        let placeholder = PDFDocument()
        placeholder.insert(PDFPage(), at: 0)
        DocumentController.setDocument(placeholder, sender: self)
        window = nil
    }
    
    
    private func open(_ name: String) throws {
        let url = try XCTUnwrap(Bundle(for: NavigationKeyTests.self).url(forResource: name, withExtension: "pdf"))
        DocumentController.setDocument(try XCTUnwrap(PDFDocument(url: url)), sender: self)
        PageController.selectPage(at: 0, sender: self)
    }
    
    
    /** Presses a key and returns the page shown afterwards. */
    @discardableResult
    private func press(_ keyCode: UInt16, _ characters: String, from page: Int? = nil, modifiers: NSEvent.ModifierFlags = []) -> Int {
        if let page = page {
            PageController.selectPage(at: page, sender: self)
        }
        let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: window.windowNumber,
                                     context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode)!
        window.keyDown(with: event)
        return PageController.currentPage
    }
    
    private let right: (UInt16, String) = (124, String(UnicodeScalar(NSRightArrowFunctionKey)!))
    private let left: (UInt16, String) = (123, String(UnicodeScalar(NSLeftArrowFunctionKey)!))
    private let down: (UInt16, String) = (125, String(UnicodeScalar(NSDownArrowFunctionKey)!))
    private let up: (UInt16, String) = (126, String(UnicodeScalar(NSUpArrowFunctionKey)!))
    private let pageDown: (UInt16, String) = (121, String(UnicodeScalar(NSPageDownFunctionKey)!))
    private let pageUp: (UInt16, String) = (116, String(UnicodeScalar(NSPageUpFunctionKey)!))
    private let home: (UInt16, String) = (115, String(UnicodeScalar(NSHomeFunctionKey)!))
    private let end: (UInt16, String) = (119, String(UnicodeScalar(NSEndFunctionKey)!))
    private let space: (UInt16, String) = (49, " ")
    private let returnKey: (UInt16, String) = (36, "\r")
    private let backspace: (UInt16, String) = (51, String(UnicodeScalar(NSDeleteCharacter)!))
    
    
    func testKeysInADeckWithStacks() throws {
        // [1] [2] [3] [4a / 4b] [5] [6], with 4a on page 3
        try open("typst-labels")
        
        XCTAssertEqual(press(down.0, down.1, from: 3), 4)
        XCTAssertEqual(press(down.0, down.1, from: 4), 4)
        XCTAssertEqual(press(up.0, up.1, from: 4), 3)
        XCTAssertEqual(press(right.0, right.1, from: 4), 5)
        XCTAssertEqual(press(left.0, left.1, from: 4), 2)
        XCTAssertEqual(press(down.0, down.1, from: 2), 2)
        
        // In file order
        XCTAssertEqual(press(space.0, space.1, from: 3), 4)
        XCTAssertEqual(press(returnKey.0, returnKey.1, from: 4), 5)
        XCTAssertEqual(press(pageDown.0, pageDown.1, from: 2), 3)
        XCTAssertEqual(press(backspace.0, backspace.1, from: 5), 4)
        XCTAssertEqual(press(pageUp.0, pageUp.1, from: 3), 2)
        XCTAssertEqual(press(home.0, home.1, from: 4), 0)
        XCTAssertEqual(press(end.0, end.1, from: 1), 6)
    }
    
    
    func testShiftSkipsTheRemainingSteps() throws {
        // [i] [ii] [1] [2+2] [3 / 3a / 3b+3b] ..., with 2 on pages 3 and 4, 3 on page 5, 3a on page 6 and 3b on pages 7 and 8
        try open("pagelabels-mixed")
        XCTAssertEqual(press(right.0, right.1, from: 3), 4)
        XCTAssertEqual(press(right.0, right.1, from: 3, modifiers: .shift), 5)
        XCTAssertEqual(press(up.0, up.1, from: 8, modifiers: .shift), 6)
        XCTAssertEqual(press(down.0, down.1, from: 7), 8)
    }
    
    
    func testArrowKeysCanMoveLinearly() throws {
        try open("typst-labels")
        PreferencesController.setArrowKeysMoveLinearly(true, sender: self)
        
        XCTAssertEqual(press(down.0, down.1, from: 4), 5)
        XCTAssertEqual(press(right.0, right.1, from: 3), 4)
        XCTAssertEqual(press(up.0, up.1, from: 5), 4)
        XCTAssertEqual(press(left.0, left.1, from: 2), 1)
    }
    
    
    /** On a deck without stacks, every key lands on the same page as before. */
    func testKeysInADeckWithoutStacks() throws {
        // [1] [2+2+2] [3]
        try open("beamer-overlays")
        
        for (key, offset) in [(right, 1), (down, 1), (pageDown, 1), (left, -1), (up, -1), (pageUp, -1)] {
            for page in 0..<5 {
                for modifiers in [NSEvent.ModifierFlags(), .shift] {
                    let expected = min(4, max(0, page + offset))
                    XCTAssertEqual(press(key.0, key.1, from: page, modifiers: modifiers), expected, "Key \(key.0) from page \(page)")
                }
            }
        }
    }
}
