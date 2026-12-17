//
//  NextSlidesView.swift
//  SlidePilot
//

import Cocoa

/**
 The preview of the next slide. In a deck with stacks, it can also preview where the next column starts, when that isn't the next page.
 
 With both previews, they are placed next to each other or above each other, whichever shows them larger.
 */
class NextSlidesView: NSView {
    
    /** The preview of the next page in file order. */
    let nextSlideView = SlideView(frame: .zero)
    
    /** The preview of the first page of the next column. */
    let nextColumnSlideView = SlideView(frame: .zero)
    
    /** Whether the preview of the next column is shown. */
    var showsNextColumn: Bool = false {
        didSet {
            guard showsNextColumn != oldValue else { return }
            nextColumnSlideView.isHidden = !showsNextColumn
            updateArrangement()
        }
    }
    
    private enum Arrangement {
        case single, sideBySide, stacked
    }
    
    private var arrangement: Arrangement?
    private var singleConstraints = [NSLayoutConstraint]()
    private var sideBySideConstraints = [NSLayoutConstraint]()
    private var stackedConstraints = [NSLayoutConstraint]()
    
    private let spacing: CGFloat = 20.0
    
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    private func setup() {
        for slideView in [nextSlideView, nextColumnSlideView] {
            slideView.translatesAutoresizingMaskIntoConstraints = false
            // The previews show the current slide for a moment when a document is opened, and stay on the last slide at the end, so they don't play media
            slideView.page.isMediaEnabled = false
            addSubview(slideView)
        }
        nextColumnSlideView.isHidden = true
        
        let next = nextSlideView
        let nextColumn = nextColumnSlideView
        
        singleConstraints = [
            next.topAnchor.constraint(equalTo: topAnchor),
            next.bottomAnchor.constraint(equalTo: bottomAnchor),
            next.leadingAnchor.constraint(equalTo: leadingAnchor),
            next.trailingAnchor.constraint(equalTo: trailingAnchor)]
        
        sideBySideConstraints = [
            next.topAnchor.constraint(equalTo: topAnchor),
            next.bottomAnchor.constraint(equalTo: bottomAnchor),
            next.leadingAnchor.constraint(equalTo: leadingAnchor),
            nextColumn.topAnchor.constraint(equalTo: topAnchor),
            nextColumn.bottomAnchor.constraint(equalTo: bottomAnchor),
            nextColumn.trailingAnchor.constraint(equalTo: trailingAnchor),
            nextColumn.leadingAnchor.constraint(equalTo: next.trailingAnchor, constant: spacing),
            nextColumn.widthAnchor.constraint(equalTo: next.widthAnchor)]
        
        stackedConstraints = [
            next.topAnchor.constraint(equalTo: topAnchor),
            next.leadingAnchor.constraint(equalTo: leadingAnchor),
            next.trailingAnchor.constraint(equalTo: trailingAnchor),
            nextColumn.bottomAnchor.constraint(equalTo: bottomAnchor),
            nextColumn.leadingAnchor.constraint(equalTo: leadingAnchor),
            nextColumn.trailingAnchor.constraint(equalTo: trailingAnchor),
            nextColumn.topAnchor.constraint(equalTo: next.bottomAnchor, constant: spacing / 2),
            nextColumn.heightAnchor.constraint(equalTo: next.heightAnchor)]
        
        updateArrangement()
    }
    
    
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateArrangement()
    }
    
    
    /** Places the previews, so that the slides are shown as large as possible. */
    private func updateArrangement() {
        let newArrangement: Arrangement
        if !showsNextColumn {
            newArrangement = .single
        } else {
            newArrangement = slideWidth(sideBySide: true) >= slideWidth(sideBySide: false) ? .sideBySide : .stacked
        }
        guard newArrangement != arrangement else { return }
        arrangement = newArrangement
        
        NSLayoutConstraint.deactivate(singleConstraints + sideBySideConstraints + stackedConstraints)
        switch newArrangement {
        case .single:
            NSLayoutConstraint.activate(singleConstraints)
        case .sideBySide:
            NSLayoutConstraint.activate(sideBySideConstraints)
        case .stacked:
            NSLayoutConstraint.activate(stackedConstraints)
        }
    }
    
    
    /** The width of each slide, when both previews are next to each other or above each other. */
    private func slideWidth(sideBySide: Bool) -> CGFloat {
        let labelHeight: CGFloat = 35.0
        let aspectRatio: CGFloat = {
            guard let size = nextSlideView.page.image?.size, size.height > 0 else { return 16.0 / 10.0 }
            return size.width / size.height
        }()
        let width = sideBySide ? (bounds.width - spacing) / 2 : bounds.width
        let height = (sideBySide ? bounds.height : (bounds.height - spacing / 2) / 2) - labelHeight
        return max(0, min(width, height * aspectRatio))
    }
}
