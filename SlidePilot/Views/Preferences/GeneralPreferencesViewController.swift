//
//  GeneralPreferencesViewController.swift
//  SlidePilot
//
//  Created by Pascal Braband on 23.06.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa
import Preferences

class GeneralPreferencesViewController: NSViewController, PreferencePane {

    let preferencePaneIdentifier = Preferences.PaneIdentifier.general
    let preferencePaneTitle = NSLocalizedString("General", comment: "Title for general preferences.")
    let toolbarItemIcon = NSImage(named: "GeneralIcon")!

    override var nibName: NSNib.Name? { "GeneralPreferences" }
    
    
    // MARK: - UI Elements
    @IBOutlet weak var awakeCheckBox: NSButton!
    @IBOutlet weak var crossfadeSlidesCheckBox: NSButton!
    @IBOutlet weak var slideInDirectionCheckBox: NSButton!
    @IBOutlet weak var saveDrawingsCheckBox: NSButton!
    @IBOutlet weak var usePageLabelsCheckBox: NSButton!
    @IBOutlet weak var arrowKeysLinearCheckBox: NSButton!
    @IBOutlet weak var navigationHintLabel: NSTextField!
    
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // The hint about page labels wraps onto several lines
        navigationHintLabel.cell?.wraps = true
        navigationHintLabel.lineBreakMode = .byWordWrapping
        navigationHintLabel.maximumNumberOfLines = 0
        navigationHintLabel.preferredMaxLayoutWidth = 360.0
    }
    
    override func viewDidAppear() {
        // UI Elements with preferences
        awakeCheckBox.state = PreferencesController.isSleepDisabled ? .on : .off
        crossfadeSlidesCheckBox.state = PreferencesController.crossfadeSlides ? .on : .off
        slideInDirectionCheckBox.state = PreferencesController.slideInNavigationDirection ? .on : .off
        saveDrawingsCheckBox.state = PreferencesController.saveDrawings ? .on : .off
        usePageLabelsCheckBox.state = PreferencesController.usePageLabelsForNavigation ? .on : .off
        arrowKeysLinearCheckBox.state = PreferencesController.arrowKeysMoveLinearly ? .on : .off
    }
    
    
    @IBAction func awakeCheckBoxPressed(_ sender: NSButton) {
        PreferencesController.setSleepDisabled(sender.state == .on)
    }
    
    
    @IBAction func crossfadeSlidesCheckBoxPressed(_ sender: NSButton) {
        PreferencesController.setCrossfadeSlides(sender.state == .on, sender: sender)
    }
    
    
    @IBAction func slideInDirectionCheckBoxPressed(_ sender: NSButton) {
        PreferencesController.setSlideInNavigationDirection(sender.state == .on, sender: sender)
    }
    
    
    @IBAction func saveDrawingsCheckBoxPressed(_ sender: NSButton) {
        PreferencesController.setSaveDrawings(sender.state == .on, sender: sender)
    }
    
    
    @IBAction func usePageLabelsCheckBoxPressed(_ sender: NSButton) {
        PreferencesController.setUsePageLabelsForNavigation(sender.state == .on, sender: sender)
    }
    
    
    @IBAction func arrowKeysLinearCheckBoxPressed(_ sender: NSButton) {
        PreferencesController.setArrowKeysMoveLinearly(sender.state == .on, sender: sender)
    }
}
