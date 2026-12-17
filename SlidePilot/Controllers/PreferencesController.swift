//
//  PreferencesController.swift
//  SlidePilot
//
//  Created by Pascal Braband on 23.06.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa

class PreferencesController {
    
    enum Keys: String {
        case isSleepDisabled = "isSleepDisabled"
        case layoutPadding = "layoutPadding"
        case timeSize = "timeSize"
        case layoutConfiguration = "layoutConfiguration"
        case crossfadeSlides = "crossfadeSlides"
        case saveDrawings = "saveDrawings"
        case usePageLabelsForNavigation = "usePageLabelsForNavigation"
        case arrowKeysMoveLinearly = "arrowKeysMoveLinearly"
        case slideInNavigationDirection = "slideInNavigationDirection"
    }
    
    
    /**
     This method applies the default preferences (from `UserDefaults`). This method should be called on app start.
     */
    public static func applyDefaults() {
        UserDefaults.standard.register(defaults: [Keys.isSleepDisabled.rawValue: true,
                                                  Keys.usePageLabelsForNavigation.rawValue: true])
        applySleep()
    }



    // MARK: - Sleeping

    private static let awakeManager = AwakeManager()

    /** Whether the display should stay on (no display sleep, no screen saver) while presenting. */
    public static var isSleepDisabled: Bool {
        return UserDefaults.standard.bool(forKey: Keys.isSleepDisabled.rawValue)
    }

    /** Whether a presentation is open, i.e. the presentation window is shown. */
    private static var isPresenting = false


    /** Sets whether the display should stay on while presenting. */
    public static func setSleepDisabled(_ disabled: Bool) {
        UserDefaults.standard.set(disabled, forKey: Keys.isSleepDisabled.rawValue)
        applySleep()
    }


    /** Tells whether a presentation is open, so that the display is only kept on while presenting. */
    public static func setPresenting(_ presenting: Bool) {
        isPresenting = presenting
        applySleep()
    }


    /**
     Keeps the display on while a presentation is open and the preference is enabled, and lets it sleep otherwise.
     */
    public static func applySleep() {
        if isSleepDisabled && isPresenting {
            awakeManager.disableScreenSleep()
        } else {
            awakeManager.enableScreenSleep()
        }
    }
    
    
    
    
    // MARK: - Layout
    
    enum LayoutPadding: Int, Codable {
        case none = 0
        case small = 15
        case normal = 30
    }
    
    public static var layoutPadding: LayoutPadding {
        if let userDefaultsPadding = UserDefaults.standard.object(forKey: Keys.layoutPadding.rawValue) as? Int,
           let layoutPadding = LayoutPadding(rawValue: userDefaultsPadding) {
            return layoutPadding
        } else {
            return .normal
        }
    }
    
    enum TimeSize: Int, Codable {
        case hidden, small, normal
    }
    
    public static var timeSize: TimeSize {
        if let userDefaultsSize = UserDefaults.standard.object(forKey: Keys.timeSize.rawValue) as? Int,
           let timeSize = TimeSize(rawValue: userDefaultsSize) {
            return timeSize
        } else {
            return .normal
        }
    }
    
    
    /** Changes the layout padding and sends notification, that this property changed. */
    public static func setLayoutPadding(_ padding: LayoutPadding, sender: Any) {
        UserDefaults.standard.set(padding.rawValue, forKey: Keys.layoutPadding.rawValue)
        NotificationCenter.default.post(name: .didChangeLayoutPadding, object: sender)
    }
    
    
    /** Changes the time size and sends notification, that this property changed. */
    public static func setTimeSize(_ size: TimeSize, sender: Any) {
        UserDefaults.standard.set(size.rawValue, forKey: Keys.timeSize.rawValue)
        NotificationCenter.default.post(name: .didChangeTimeSize, object: sender)
    }
    
    
    
    // MARK: - Other
    
    public static var crossfadeSlides: Bool {
        return UserDefaults.standard.bool(forKey: Keys.crossfadeSlides.rawValue)
    }
    
    
    public static func setCrossfadeSlides(_ enable: Bool, sender: Any) {
        UserDefaults.standard.set(enable, forKey: Keys.crossfadeSlides.rawValue)
        NotificationCenter.default.post(name: .didChangeCrossfadeSlides, object: sender)
    }
    
    
    public static var saveDrawings: Bool {
        return UserDefaults.standard.bool(forKey: Keys.saveDrawings.rawValue)
    }
    
    
    public static func setSaveDrawings(_ enable: Bool, sender: Any) {
        UserDefaults.standard.set(enable, forKey: Keys.saveDrawings.rawValue)
        // Delete all drawings, if should not save drawings
        if !enable {
            DocumentController.deleteDrawings(sender: sender)
        }
        NotificationCenter.default.post(name: .didChangeSaveDrawings, object: sender)
    }
    
    
    
    
    // MARK: - Navigation
    
    /** Whether the structure of the slides (stacks and steps) is read from the page labels. On by default. */
    public static var usePageLabelsForNavigation: Bool {
        return UserDefaults.standard.object(forKey: Keys.usePageLabelsForNavigation.rawValue) as? Bool ?? true
    }
    
    
    public static func setUsePageLabelsForNavigation(_ enable: Bool, sender: Any) {
        UserDefaults.standard.set(enable, forKey: Keys.usePageLabelsForNavigation.rawValue)
        SlideMapController.rebuild(sender: sender)
    }
    
    
    /** Whether the arrow keys move in file order even in decks with stacks, e.g. for clickers that send arrow keys. Off by default. */
    public static var arrowKeysMoveLinearly: Bool {
        return UserDefaults.standard.bool(forKey: Keys.arrowKeysMoveLinearly.rawValue)
    }
    
    
    public static func setArrowKeysMoveLinearly(_ enable: Bool, sender: Any) {
        UserDefaults.standard.set(enable, forKey: Keys.arrowKeysMoveLinearly.rawValue)
    }
    
    
    /** Whether the presentation slides the next slide in from the side it lies on in the two-dimensional map. Off by default. */
    public static var slideInNavigationDirection: Bool {
        return UserDefaults.standard.bool(forKey: Keys.slideInNavigationDirection.rawValue)
    }
    
    
    public static func setSlideInNavigationDirection(_ enable: Bool, sender: Any) {
        UserDefaults.standard.set(enable, forKey: Keys.slideInNavigationDirection.rawValue)
    }
    
    
    
    
    // MARK: - Subscribe
    
    /** Subscribes a target to all `.didChangeDisplayWhiteCurtain` notifications sent by `DisplayController`. */
    public static func subscribeLayoutPadding(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeLayoutPadding, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeTimeSize` notifications sent by `DisplayController`. */
    public static func subscribeTimeSize(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeTimeSize, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeCrossfadeSlides` notifications sent by `DisplayController`. */
    public static func subscribeCrossfadeSlides(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeCrossfadeSlides, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeSaveDrawings` notifications sent by `DisplayController`. */
    public static func subscribeSaveDrawings(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeSaveDrawings, object: nil)
    }
    
    
    
    
    // MARK: - Unsubscribe
    
    /** Unsubscribes a target from all notifications sent by `PreferencesController`. */
    public static func unsubscribe(target: Any) {
        NotificationCenter.default.removeObserver(target, name: .didChangeLayoutPadding, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeTimeSize, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeCrossfadeSlides, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeSaveDrawings, object: nil)
    }

}




extension Notification.Name {
    static let didChangeLayoutPadding = Notification.Name("didChangeLayoutPadding")
    static let didChangeTimeSize = Notification.Name("didChangeTimeSize")
    static let didChangeCrossfadeSlides = Notification.Name("didChangeCrossfadeSlides")
    static let didChangeSaveDrawings = Notification.Name("didChangeSaveDrawings")
}
