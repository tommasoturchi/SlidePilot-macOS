//
//  SlideArrangementView.swift
//  SlidePilot
//
//  Created by Pascal Braband on 23.03.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa
import PDFKit


class SlideArrangementView: NSView {
    
    var trackingDelegate: SlideTrackingDelegate?
    
    var splitView: SplitView?
    var leftContainer: NSView?
    var rightContainer: NSView?
    
    var currentSlideView: SlideView?
    var nextSlideView: SlideView?
    var notesSlideView: SlideView?
    
    /** Holds the preview of the next slide, and of the next column in a deck with stacks. */
    var nextSlidesView: NextSlidesView?
    var nextColumnSlideView: SlideView?
    
    var notesEditor: NotesEditor?
    
    var currentCanvasView: CanvasView?
    var nextCanvasView: CanvasView?
    var nextColumnCanvasView: CanvasView?
    
    var padding: CGFloat {
        return CGFloat(PreferencesController.layoutPadding.rawValue)
    }
    let distributionRatio: CGFloat = 0.6
    
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    
    // MARK: - UI Setup/Update
    
    func setup() {
        // Subscribe to page changes
        PageController.subscribe(target: self, action: #selector(pageDidChange(_:)))
        
        // Subscribe to document changes
        DocumentController.subscribeDidOpenDocument(target: self, action: #selector(documentDidChange(_:)))
        DocumentController.subscribeDidUpdateDrawings(target: self, action: #selector(drawingsDidChange(_:)))
        
        // Subscribe to display changes
        DisplayController.subscribeNotesPosition(target: self, action: #selector(notesPositionDidChange(_:)))
        DisplayController.subscribeLayoutConfiguration(target: self, action: #selector(layoutConfigurationDidChange(_:)))
        DisplayController.subscribeNotesMode(target: self, action: #selector(notesModeDidChange(_:)))
        DisplayController.subscribeDisplayDrawingTools(target: self, action: #selector(displayDrawingToolsDidChange(_:)))
        PreferencesController.subscribeLayoutPadding(target: self, action: #selector(layoutPaddingDidChange(_:)))
        
        // Subscribe to canvas changes
        CanvasController.subscribeClearCanvas(target: self, action: #selector(clearCanvas(_:)))
        CanvasController.subscribeCanvasBackgroundChanged(target: self, action: #selector(canvasBackgroundDidChange(_:)))
        
        // Subscribe to changes of the slide structure, and to moves beyond the edge of a column
        SlideMapController.subscribe(target: self, action: #selector(slideMapDidChange(_:)))
        PageController.subscribeNavigationEdge(target: self, action: #selector(didHitNavigationEdge(_:)))
        
        setupSplitView()
        
        // Setup View
        updateView()
    }
    
    
    private func updateView() {
        // Setup layout with/without next slide and with/without notes slide
        setupLayout(displayCurrent: DisplayController.isCurrentSlideDisplayed,
                    displayNext: DisplayController.isNextSlidePreviewDisplayed,
                    displayNotes: DisplayController.areNotesDisplayed,
                    displayDrawing: DisplayController.areDrawingToolsDisplayed,
                    notesMode: DisplayController.notesMode)
        
        // Setup notes position
        notesSlideView?.page?.setDisplayMode(DisplayController.notesPosition.displayModeForNotes())
        currentSlideView?.page?.setDisplayMode(DisplayController.notesPosition.displayModeForPresentation())
        nextSlideView?.page?.setDisplayMode(DisplayController.notesPosition.displayModeForPresentation())
        nextColumnSlideView?.page?.setDisplayMode(DisplayController.notesPosition.displayModeForPresentation())
        
        showSlide(at: PageController.currentPage)
    }
    
    
    
    
    // MARK: - UI Slides
    
    /** Updates slides and labels */
    private func updateSlides(for index: Int) {
        let map = SlideMapController.map
        let isTwoDimensional = SlideMapController.isTwoDimensional && index < map.pageCount
        
        // In a deck with stacks, the slides are named by their labels (e.g. 4b)
        let position = isTwoDimensional ? "\(map.labels[index]) · \(index+1) / \(DocumentController.pageCount)" : "\(index+1) / \(DocumentController.pageCount)"
        let currentSlideString = NSLocalizedString("Current Slide", comment: "Title for current slide.") + " " + position
        let notesSlideString = NSLocalizedString("Notes Slide", comment: "Title for notes slide.") + " " + position
        
        // Set current slide label
        currentSlideView?.label?.stringValue = currentSlideString
        
        // Set notes page
        if let notesPageView = notesSlideView?.page {
            notesPageView.setCurrentPage(index)
            notesSlideView?.label?.stringValue = notesSlideString
        }
        
        // Set notes editor title
        notesEditor?.label.stringValue = notesSlideString
        
        // Set next page
        if let nextPageView = nextSlideView?.page {
            if index + 1 < DocumentController.pageCount {
                nextPageView.setCurrentPage(index + 1)
                nextSlideView?.label?.stringValue = NSLocalizedString("Next Slide", comment: "Title for next slide") + (isTwoDimensional ? " \(map.labels[index+1])" : "")
            } else {
                // Show blank screen if last slide is currently displayed
                nextPageView.displayBlank()
                nextSlideView?.label?.stringValue = NSLocalizedString("Finished Presentation", comment: "Title for when no slide is left.")
            }
        }
        
        // Also preview where the next column starts, when that isn't the next page
        if isTwoDimensional, let nextColumnStart = map.nextColumnStart(after: index), nextColumnStart != index + 1 {
            nextColumnSlideView?.page?.setCurrentPage(nextColumnStart)
            nextColumnSlideView?.label?.stringValue = NSLocalizedString("Next Column", comment: "Title for the preview of the next column.") + " \(map.labels[nextColumnStart])"
            nextSlidesView?.showsNextColumn = true
        } else {
            nextSlidesView?.showsNextColumn = false
        }
        nextColumnCanvasView?.isHidden = !(nextSlidesView?.showsNextColumn ?? false)
        
        updateCanvas()
    }
    
    
    func showSlide(at index: Int) {
        guard 0 <= index, index < DocumentController.pageCount  else { return }
        guard let page = currentSlideView?.page else { return }
        page.setCurrentPage(index)
        updateSlides(for: page.currentPage)
    }
    
    
    func updateCanvas() {
        // Set canvas view for current and next page
        currentCanvasView?.drawing = DocumentController.drawings[PageController.currentPage] ?? Drawing(frame: DocumentController.document?.page(at: PageController.currentPage)?.bounds(for: .mediaBox) ?? .zero)
        nextCanvasView?.drawing = DocumentController.drawings[PageController.currentPage+1] ?? Drawing(frame: DocumentController.document?.page(at: PageController.currentPage)?.bounds(for: .mediaBox) ?? .zero)
        if let nextColumnPage = nextColumnSlideView?.page?.currentPage {
            nextColumnCanvasView?.drawing = DocumentController.drawings[nextColumnPage] ?? Drawing(frame: DocumentController.document?.page(at: nextColumnPage)?.bounds(for: .mediaBox) ?? .zero)
        }
    }
    
    
    
    
    // MARK: - Control Handlers
    
    @objc private func pageDidChange(_ notification: Notification) {
        showSlide(at: PageController.currentPage)
    }
    
    
    @objc func documentDidChange(_ notification: Notification) {
        currentSlideView?.page.setDocument(DocumentController.document, mode: DisplayController.notesPosition.displayModeForPresentation())
        nextSlideView?.page.setDocument(DocumentController.document, mode: DisplayController.notesPosition.displayModeForPresentation())
        nextColumnSlideView?.page.setDocument(DocumentController.document, mode: DisplayController.notesPosition.displayModeForPresentation())
        notesSlideView?.page.setDocument(DocumentController.document, mode: DisplayController.notesPosition.displayModeForNotes())
    }
    
    
    @objc func slideMapDidChange(_ notification: Notification) {
        // The labels and the preview of the next column depend on the structure
        showSlide(at: PageController.currentPage)
    }
    
    
    /** Nudges the current slide, when there is nothing below or above it in its column. */
    @objc func didHitNavigationEdge(_ notification: Notification) {
        let direction = NavigationDirection(notification: notification)
        guard direction.isVertical, let slideView = currentSlideView else { return }
        
        slideView.wantsLayer = true
        guard let layer = slideView.layer else { return }
        let distance: CGFloat = direction == .down ? -12.0 : 12.0
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.y")
        animation.values = [0, distance, -distance / 3, 0]
        animation.keyTimes = [0, 0.3, 0.7, 1]
        animation.duration = 0.3
        animation.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .easeIn)]
        layer.add(animation, forKey: "bump")
    }
    
    
    @objc func drawingsDidChange(_ notification: Notification) {
        updateCanvas()
    }
    
    
    @objc func notesPositionDidChange(_ notification: Notification) {
        updateView()
    }
    
    
    @objc func layoutConfigurationDidChange(_ notification: Notification) {
        updateView()
    }
    
    @objc func layoutPaddingDidChange(_ notification: Notification) {
        updateView()
    }
    
    
    @objc func notesModeDidChange(_ notification: Notification) {
        updateView()
    }
    
    
    @objc func displayDrawingToolsDidChange(_ notification: Notification) {
        updateView()
    }
    
    
    @objc func clearCanvas(_ notification: Notification) {
        currentCanvasView?.clearCanvas()
    }
    
    
    @objc func canvasBackgroundDidChange(_ notification: Notification) {
        guard let color = notification.userInfo?["color"] as? NSColor else { return }
        currentCanvasView?.setBackgroundColor(to: color)
    }    
}



extension SlideArrangementView: SlideTrackingDelegate {
    
    func mouseMoved(to position: NSPoint, in sender: PDFPageView?) {
        trackingDelegate?.mouseMoved(to: position, in: sender)
    }
}




extension SlideArrangementView: CanvasViewDelegate {
    
    func drawingDidChange(_ drawing: Drawing) {
        DocumentController.saveDrawing(drawing, at: PageController.currentPage, sender: self)
    }
}
