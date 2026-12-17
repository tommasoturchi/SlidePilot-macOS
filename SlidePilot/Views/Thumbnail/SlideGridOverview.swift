//
//  SlideGridOverview.swift
//  SlidePilot
//

import Cocoa
import PDFKit

/**
 The overview of a deck with stacks of slides: columns from left to right, the cells of a column from top to bottom. The steps of a cell are collapsed into one thumbnail, which shows the last step and the number of steps.
 
 Clicking a thumbnail shows its slide. Typing a label (e.g. `4b`) or a page number highlights a slide, and Return shows it. Right-clicking a thumbnail changes the structure by hand.
 */
class SlideGridOverview: NSView {
    
    private(set) var searchField: NSTextField!
    private var headerView: NSView!
    private var scrollView: NSScrollView!
    private var gridView: FlippedView!
    
    /** One view per cell, by column. */
    private var cellViews = [[GridCellView]]()
    private var laneViews = [NSView]()
    
    /** The cell highlighted by the search field. */
    private var highlightedPage: Int?
    
    private let margin: CGFloat = 30.0
    private let columnSpacing: CGFloat = 24.0
    private let cellSpacing: CGFloat = 16.0
    private let labelHeight: CGFloat = 20.0
    
    private let backgroundColor = NSColor(white: 0.1, alpha: 1.0)
    
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    private func setup() {
        wantsLayer = true
        layer?.backgroundColor = backgroundColor.cgColor
        if #available(OSX 10.14, *) {
            appearance = NSAppearance(named: .darkAqua)
        }
        
        // Header with the search field
        headerView = NSView(frame: .zero)
        headerView.translatesAutoresizingMaskIntoConstraints = false
        headerView.wantsLayer = true
        headerView.layer?.backgroundColor = NSColor.black.cgColor
        addSubview(headerView)
        
        let titleLabel = NSTextField(labelWithString: NSLocalizedString("Slide Overview", comment: "Title of the overview of all slides."))
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = NSFont.systemFont(ofSize: 14.0, weight: .semibold)
        titleLabel.textColor = .white
        headerView.addSubview(titleLabel)
        
        let hintLabel = NSTextField(labelWithString: NSLocalizedString("Slide Overview Hint", comment: "Explains how to use the overview of all slides."))
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        hintLabel.font = NSFont.systemFont(ofSize: 12.0)
        hintLabel.textColor = NSColor(white: 0.6, alpha: 1.0)
        hintLabel.lineBreakMode = .byTruncatingTail
        hintLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        headerView.addSubview(hintLabel)
        
        searchField = NSTextField(frame: .zero)
        searchField.translatesAutoresizingMaskIntoConstraints = false
        searchField.isBezeled = true
        searchField.bezelStyle = .roundedBezel
        searchField.alignment = .right
        searchField.placeholderString = NSLocalizedString("Go to Slide Placeholder", comment: "Placeholder for the field, where a slide label or page number is typed.")
        searchField.delegate = self
        headerView.addSubview(searchField)
        
        addConstraints([
            headerView.topAnchor.constraint(equalTo: topAnchor),
            headerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 40.0),
            titleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: margin),
            titleLabel.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            hintLabel.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 16.0),
            hintLabel.firstBaselineAnchor.constraint(equalTo: titleLabel.firstBaselineAnchor),
            hintLabel.trailingAnchor.constraint(lessThanOrEqualTo: searchField.leadingAnchor, constant: -16.0),
            searchField.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -margin),
            searchField.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            searchField.widthAnchor.constraint(equalToConstant: 130.0)])
        
        // Scrollable grid
        scrollView = NSScrollView(frame: .zero)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        addSubview(scrollView)
        addConstraints([
            scrollView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)])
        
        gridView = FlippedView(frame: .zero)
        scrollView.documentView = gridView
        
        PageController.subscribe(target: self, action: #selector(pageDidChange(_:)))
        SlideMapController.subscribe(target: self, action: #selector(structureDidChange(_:)))
        DocumentController.subscribeDidOpenDocument(target: self, action: #selector(structureDidChange(_:)))
        DocumentController.subscribeDidUpdateDrawings(target: self, action: #selector(drawingsDidChange(_:)))
        DisplayController.subscribeNotesPosition(target: self, action: #selector(structureDidChange(_:)))
        
        reload()
    }
    
    
    override var acceptsFirstResponder: Bool {
        return true
    }
    
    
    
    // MARK: - Grid
    
    /** Creates the thumbnails for the current structure. */
    func reload() {
        cellViews.flatMap { $0 }.forEach { $0.removeFromSuperview() }
        laneViews.forEach { $0.removeFromSuperview() }
        cellViews.removeAll()
        laneViews.removeAll()
        
        let map = SlideMapController.map
        let mode = DisplayController.notesPosition.displayModeForPresentation()
        
        for column in map.columns {
            // A lane behind the cells of a stack shows that they belong together
            let lane = NSView(frame: .zero)
            lane.wantsLayer = true
            lane.layer?.backgroundColor = NSColor(white: 1.0, alpha: column.count > 1 ? 0.06 : 0.0).cgColor
            lane.layer?.cornerRadius = 8.0
            gridView.addSubview(lane)
            laneViews.append(lane)
            
            var views = [GridCellView]()
            for pages in column {
                let cellView = GridCellView(pages: pages, labels: map.labels, mode: mode)
                gridView.addSubview(cellView)
                views.append(cellView)
            }
            cellViews.append(views)
        }
        
        layoutGrid()
        updateSelection(scrollVisible: true)
        needsScrollToCurrent = true
    }
    
    
    /** Whether the current slide should be scrolled into view, once the grid has its size. */
    private var needsScrollToCurrent = true
    
    
    override func layout() {
        super.layout()
        layoutGrid()
        
        if needsScrollToCurrent, scrollView.contentSize.width > 0 {
            needsScrollToCurrent = false
            updateSelection(scrollVisible: true)
        }
    }
    
    
    private func layoutGrid() {
        guard let document = DocumentController.document, let firstPage = document.page(at: 0) else {
            gridView.frame = .zero
            return
        }
        
        // Thumbnails have the shape of the slides
        let bounds = DisplayController.notesPosition.displayModeForPresentation().getBounds(for: firstPage)
        let isRotated = firstPage.rotation == 90 || firstPage.rotation == 270
        let aspectRatio = isRotated ? bounds.height / max(bounds.width, 1) : bounds.width / max(bounds.height, 1)
        
        // About six columns fit next to each other
        let visibleWidth = scrollView.contentSize.width
        let thumbnailWidth = min(260.0, max(120.0, (visibleWidth - 2 * margin) / 6.0 - columnSpacing))
        let thumbnailHeight = thumbnailWidth / max(aspectRatio, 0.1)
        let cellHeight = thumbnailHeight + labelHeight
        
        var maxHeight: CGFloat = 0
        for (columnIndex, column) in cellViews.enumerated() {
            let x = margin + CGFloat(columnIndex) * (thumbnailWidth + columnSpacing)
            for (cellIndex, cellView) in column.enumerated() {
                cellView.frame = NSRect(x: x, y: margin + CGFloat(cellIndex) * (cellHeight + cellSpacing), width: thumbnailWidth, height: cellHeight)
            }
            let columnHeight = CGFloat(column.count) * (cellHeight + cellSpacing) - cellSpacing
            laneViews[columnIndex].frame = NSRect(x: x, y: margin, width: thumbnailWidth, height: columnHeight).insetBy(dx: -8, dy: -8)
            maxHeight = max(maxHeight, columnHeight)
        }
        
        let width = 2 * margin + CGFloat(cellViews.count) * (thumbnailWidth + columnSpacing) - columnSpacing
        gridView.frame = NSRect(x: 0, y: 0, width: max(width, visibleWidth), height: max(2 * margin + maxHeight, scrollView.contentSize.height))
    }
    
    
    /**
     Highlights the cell of the current page, and the cell found by the search field.
     
     - parameters:
        - scrollVisible: Whether to scroll the cell into view.
        - preferHighlight: Whether to scroll to the cell found by the search field, instead of the current cell.
     */
    private func updateSelection(scrollVisible: Bool, preferHighlight: Bool = false) {
        let currentPage = PageController.currentPage
        let map = SlideMapController.map
        
        for cellView in cellViews.flatMap({ $0 }) {
            let isCurrent = cellView.pages.contains(currentPage)
            cellView.currentStep = isCurrent ? cellView.pages.firstIndex(of: currentPage) : nil
            cellView.isHighlighted = highlightedPage.map { cellView.pages.contains($0) } ?? false
        }
        
        let scrollTarget = preferHighlight ? (highlightedPage ?? currentPage) : currentPage
        guard scrollVisible, let position = map.position(ofPage: scrollTarget),
              cellViews.indices.contains(position.column), cellViews[position.column].indices.contains(position.cell) else { return }
        gridView.scrollToVisible(cellViews[position.column][position.cell].frame.insetBy(dx: -margin / 2, dy: -margin / 2))
    }
    
    
    
    // MARK: - Control Handlers
    
    @objc private func pageDidChange(_ notification: Notification) {
        updateSelection(scrollVisible: true)
    }
    
    
    @objc private func structureDidChange(_ notification: Notification) {
        reload()
    }
    
    
    @objc private func drawingsDidChange(_ notification: Notification) {
        cellViews.flatMap { $0 }.forEach { $0.updateDrawing() }
    }
    
    
    override func keyDown(with event: NSEvent) {
        // Typing a label or number starts the search, other keys navigate as usual
        guard event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
              let input = event.characters, let first = input.first, first.isLetter || first.isNumber else {
            super.keyDown(with: event)
            return
        }
        
        window?.makeFirstResponder(searchField)
        searchField.stringValue = input
        searchField.currentEditor()?.selectedRange = NSRange(location: input.count, length: 0)
        searchStringEntered(input)
    }
    
    
    private func searchStringEntered(_ searchString: String) {
        highlightedPage = SlideMapController.page(matching: searchString)
        updateSelection(scrollVisible: true, preferHighlight: true)
    }
}




extension SlideGridOverview: NSTextFieldDelegate {
    
    func controlTextDidChange(_ obj: Notification) {
        guard (obj.object as? NSTextField) == searchField else { return }
        searchStringEntered(searchField.stringValue)
    }
    
    
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) {
            // Show the highlighted slide, and select the text so that the next label can be typed right away
            guard let page = highlightedPage else { return false }
            PageController.selectPage(at: page, sender: self)
            textView.selectAll(nil)
            return true
        } else if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            DisplayController.setDisplayNavigator(false, sender: self)
            return true
        }
        return false
    }
}




/** A view with its origin at the top left, so that the grid grows downwards. */
class FlippedView: NSView {
    override var isFlipped: Bool {
        return true
    }
}




/** A cell of the overview: the thumbnail of its last step, its label and the number of steps. */
class GridCellView: NSView {
    
    let pages: [Int]
    
    private var pageView: PDFPageView!
    private var canvas: CanvasView!
    private var label: NSTextField!
    private var stepBadge: NSTextField!
    private var border: NSView!
    
    /** The step shown on the audience screen, if this is the current cell. */
    var currentStep: Int? {
        didSet {
            guard currentStep != oldValue else { return }
            updateAppearance()
        }
    }
    
    /** Whether the cell was found by the search field. */
    var isHighlighted: Bool = false {
        didSet {
            guard isHighlighted != oldValue else { return }
            updateAppearance()
        }
    }
    
    private let currentColor = NSColor(red: 238.0/255.0, green: 175.0/255.0, blue: 25.0/255.0, alpha: 1.0)
    private let highlightColor = NSColor(red: 52.0/255.0, green: 149.0/255.0, blue: 242.0/255.0, alpha: 1.0)
    
    
    init(pages: [Int], labels: [String], mode: PDFPageView.DisplayMode) {
        self.pages = pages
        super.init(frame: .zero)
        
        let displayedPage = pages.last ?? 0
        
        pageView = PDFPageView(frame: .zero)
        pageView.areLinksEnabled = false
        pageView.isMediaEnabled = false
        pageView.imageScaling = .scaleProportionallyUpOrDown
        pageView.setDocument(DocumentController.document, mode: mode, at: displayedPage)
        addSubview(pageView)
        
        canvas = CanvasView(drawing: Drawing())
        canvas.allowsDrawing = false
        addSubview(canvas)
        updateDrawing()
        
        border = NSView(frame: .zero)
        border.wantsLayer = true
        border.layer?.cornerRadius = 3.0
        addSubview(border)
        
        label = NSTextField(labelWithString: labels.indices.contains(pages.first ?? -1) ? labels[pages.first!] : "")
        label.font = NSFont.systemFont(ofSize: 12.0, weight: .medium)
        label.textColor = .white
        label.lineBreakMode = .byTruncatingTail
        addSubview(label)
        
        stepBadge = NSTextField(labelWithString: "")
        stepBadge.font = NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .regular)
        stepBadge.textColor = NSColor(white: 0.7, alpha: 1.0)
        stepBadge.alignment = .right
        addSubview(stepBadge)
        
        toolTip = pages.count > 1 ? String(format: NSLocalizedString("Pages Range", comment: "Tooltip naming the pages of a slide with several steps."), pages.first! + 1, pages.last! + 1)
                                  : String(format: NSLocalizedString("Page Number", comment: "Tooltip naming the page of a slide."), displayedPage + 1)
        
        updateAppearance()
        layoutContents()
    }
    
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    
    override var isFlipped: Bool {
        return true
    }
    
    
    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        layoutContents()
    }
    
    
    /** Clicks go to the cell, not to the thumbnail inside it. */
    override func hitTest(_ point: NSPoint) -> NSView? {
        // The point is in the coordinates of the superview
        return frame.contains(point) ? self : nil
    }
    
    
    private func layoutContents() {
        let labelHeight: CGFloat = 20.0
        let thumbnailFrame = NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - labelHeight)
        pageView.frame = thumbnailFrame
        canvas.frame = pageView.imageRect().offsetBy(dx: thumbnailFrame.minX, dy: thumbnailFrame.minY)
        border.frame = pageView.imageRect().offsetBy(dx: thumbnailFrame.minX, dy: thumbnailFrame.minY).insetBy(dx: -2, dy: -2)
        label.frame = NSRect(x: 0, y: bounds.height - labelHeight + 3, width: bounds.width * 0.6, height: labelHeight - 3)
        stepBadge.frame = NSRect(x: bounds.width * 0.4, y: bounds.height - labelHeight + 3, width: bounds.width * 0.6, height: labelHeight - 3)
    }
    
    
    func updateDrawing() {
        let page = pages.last ?? 0
        canvas.drawing = DocumentController.drawings[page] ?? Drawing()
    }
    
    
    private func updateAppearance() {
        if let step = currentStep {
            border.layer?.borderColor = currentColor.cgColor
            border.layer?.borderWidth = 3.0
            stepBadge.stringValue = pages.count > 1 ? String(format: NSLocalizedString("Step Count Current", comment: "Badge of the current slide with several steps, e.g. 2/3."), step + 1, pages.count) : ""
            stepBadge.textColor = currentColor
        } else if isHighlighted {
            border.layer?.borderColor = highlightColor.cgColor
            border.layer?.borderWidth = 3.0
            stepBadge.stringValue = pages.count > 1 ? String(format: NSLocalizedString("Step Count", comment: "Badge of a slide with several steps, e.g. 3 steps."), pages.count) : ""
            stepBadge.textColor = NSColor(white: 0.7, alpha: 1.0)
        } else {
            border.layer?.borderColor = NSColor(white: 0.45, alpha: 1.0).cgColor
            border.layer?.borderWidth = 1.0
            stepBadge.stringValue = pages.count > 1 ? String(format: NSLocalizedString("Step Count", comment: "Badge of a slide with several steps, e.g. 3 steps."), pages.count) : ""
            stepBadge.textColor = NSColor(white: 0.7, alpha: 1.0)
        }
    }
    
    
    override func mouseDown(with event: NSEvent) {
        // Show the first step, i.e. the slide from its beginning
        guard event.clickCount == 1, let first = pages.first else { return }
        PageController.selectPage(at: first, sender: self)
    }
    
    
    override func menu(for event: NSEvent) -> NSMenu? {
        return SlideStructureMenu.menu(forCell: pages)
    }
    
    
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
}
