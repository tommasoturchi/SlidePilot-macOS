//
//  NavigationStatusView.swift
//  SlidePilot
//

import Cocoa

/**
 Shows where the current page is in a deck with stacks of slides: a minimap of the columns and cells, and the position as text (label, column, cell, step and page).
 
 Hidden in decks without stacks, which keep the presenter display as before.
 */
class NavigationStatusView: NSView {
    
    private(set) var minimap: SlideMinimapView!
    private(set) var readoutLabel: NSTextField!
    
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    private func setup() {
        // The minimap takes its natural size, and shrinks when the deck doesn't fit into the space between timer and clock
        minimap = SlideMinimapView(frame: .zero)
        minimap.translatesAutoresizingMaskIntoConstraints = false
        minimap.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        minimap.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        minimap.setContentHuggingPriority(.defaultHigh, for: .vertical)
        minimap.onSelectPage = { [weak self] page in
            PageController.selectPage(at: page, sender: self)
        }
        addSubview(minimap)
        
        // The position takes one line, or two lines if the space is too narrow
        readoutLabel = NSTextField(labelWithString: "")
        readoutLabel.translatesAutoresizingMaskIntoConstraints = false
        readoutLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 13.0, weight: .regular)
        readoutLabel.textColor = NSColor(white: 0.75, alpha: 1.0)
        readoutLabel.alignment = .center
        readoutLabel.maximumNumberOfLines = 2
        readoutLabel.lineBreakMode = .byTruncatingTail
        readoutLabel.cell?.truncatesLastVisibleLine = true
        readoutLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(readoutLabel)
        
        addConstraints([
            minimap.topAnchor.constraint(equalTo: topAnchor),
            minimap.leadingAnchor.constraint(equalTo: leadingAnchor),
            minimap.trailingAnchor.constraint(equalTo: trailingAnchor),
            minimap.heightAnchor.constraint(greaterThanOrEqualToConstant: 8.0),
            readoutLabel.topAnchor.constraint(equalTo: minimap.bottomAnchor, constant: 6.0),
            readoutLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            readoutLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            readoutLabel.bottomAnchor.constraint(equalTo: bottomAnchor)])
        
        PageController.subscribe(target: self, action: #selector(update))
        SlideMapController.subscribe(target: self, action: #selector(update))
        DisplayController.subscribeNotesPosition(target: self, action: #selector(update))
        
        update()
    }
    
    
    @objc func update() {
        let map = SlideMapController.map
        isHidden = !SlideMapController.isTwoDimensional
        
        minimap.map = map
        minimap.currentPage = PageController.currentPage
        readout = SlideMapController.readout(forPage: PageController.currentPage)
        updateReadoutLines()
        
        // Draw the cells in the shape of the slides, as shown to the audience
        if let page = DocumentController.document?.page(at: 0) {
            let bounds = DisplayController.notesPosition.displayModeForPresentation().getBounds(for: page)
            let isRotated = page.rotation == 90 || page.rotation == 270
            let size = isRotated ? NSSize(width: bounds.height, height: bounds.width) : bounds.size
            if size.height > 0 {
                minimap.slideAspectRatio = size.width / size.height
            }
        }
    }
    
    
    /** The position of the current page in one line. */
    private var readout = ""
    
    private let readoutSeparator = " · "
    
    
    override func layout() {
        super.layout()
        updateReadoutLines()
    }
    
    
    /** Breaks the position into two lines at a separator, if it doesn't fit into one line. */
    private func updateReadoutLines() {
        var text = readout
        let font = readoutLabel.font ?? NSFont.systemFont(ofSize: 13.0)
        let width = (readout as NSString).size(withAttributes: [.font: font]).width
        if bounds.width > 0, width > bounds.width {
            var parts = readout.components(separatedBy: readoutSeparator)
            if parts.count > 1 {
                let firstLine = parts.prefix((parts.count + 1) / 2).joined(separator: readoutSeparator)
                parts.removeFirst((parts.count + 1) / 2)
                text = firstLine + "\n" + parts.joined(separator: readoutSeparator)
            }
        }
        if readoutLabel.stringValue != text {
            readoutLabel.stringValue = text
        }
    }
    
    
    /** Lets the presenter feel the edge of a column, when there is nothing below or above. */
    func bump(_ direction: NavigationDirection) {
        minimap.wantsLayer = true
        guard let layer = minimap.layer else { return }
        let distance: CGFloat = direction == .down ? -4.0 : 4.0
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.y")
        animation.values = [0, distance, -distance / 3, 0]
        animation.keyTimes = [0, 0.3, 0.7, 1]
        animation.duration = 0.3
        layer.add(animation, forKey: "bump")
    }
}
