//
//  NavigationWindow.swift
//  SlidePilot
//
//  Created by Pascal Braband on 18.05.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa

class NavigationWindow: NSWindow {
    
    override func sendEvent(_ event: NSEvent) {
        // Video player controls use the arrow keys for seeking, so navigate the slides before they receive the keys
        if event.type == .keyDown,
           event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
           isNavigationKey(event),
           isVideoPlayerFocused() {
            keyDown(with: event)
            return
        }
        super.sendEvent(event)
    }
    
    
    private func isNavigationKey(_ event: NSEvent) -> Bool {
        return [123, 124, 125, 126].contains(event.keyCode) || event.specialKey == NSEvent.SpecialKey.pageUp || event.specialKey == NSEvent.SpecialKey.pageDown
    }
    
    
    private func isVideoPlayerFocused() -> Bool {
        var responder = firstResponder
        while let current = responder {
            if current is ConnectedPlayer { return true }
            responder = current.nextResponder
        }
        return false
    }
    
    
    override func keyDown(with event: NSEvent) {
        guard let command = navigationCommand(for: event) else {
            super.keyDown(with: event)
            return
        }
        
        PageController.navigate(command, sender: self)
        
        switch command {
        case .next, .right, .down:
            if let appDelegate = NSApp.delegate as? AppDelegate {
                appDelegate.startTimerIfNeeded()
            }
        default:
            break
        }
    }

    
    /**
     The navigation command of a key.
     
     The arrow keys move in two dimensions in a deck with stacks (with Shift, skipping the remaining steps of the slide), unless they should move linearly. Space, Return, Page Down and Page Up, Backspace always move in file order.
     */
    private func navigationCommand(for event: NSEvent) -> NavigationCommand? {
        let skipSteps = event.modifierFlags.contains(.shift)
        let moveLinearly = PreferencesController.arrowKeysMoveLinearly
        
        switch event.keyCode {
        case 124:
            return moveLinearly ? .next : .right(skipSteps: skipSteps)
        case 123:
            return moveLinearly ? .previous : .left(skipSteps: skipSteps)
        case 125:
            return moveLinearly ? .next : .down(skipSteps: skipSteps)
        case 126:
            return moveLinearly ? .previous : .up(skipSteps: skipSteps)
        default:
            break
        }
        
        if event.specialKey == .pageDown {
            return .next
        } else if event.specialKey == .pageUp {
            return .previous
        }
        
        // Other keys only navigate without modifiers. A focused video doesn't pass them on, as before.
        guard event.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return nil }
        
        switch event.specialKey {
        case .home?:
            return .first
        case .end?:
            return .last
        case .carriageReturn?, .enter?:
            return isVideoPlayerFocused() ? nil : .next
        case .delete?, .backspace?:
            return isVideoPlayerFocused() ? nil : .previous
        default:
            break
        }
        
        if event.charactersIgnoringModifiers == " ", !event.modifierFlags.contains(.shift) {
            return isVideoPlayerFocused() ? nil : .next
        }
        
        return nil
    }
}
