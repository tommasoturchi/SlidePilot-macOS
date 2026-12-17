//
//  NotesEditor.swift
//  SlidePilot
//
//  Created by Pascal Braband on 28.05.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa

class NotesEditor: NSView {
    
    var label: NSTextField!
    var notesScrollView: NSScrollView!
    var notesTextView: NotesTextView!
    var finishButton: NSButton!
    
    // Notes of the column, above the notes of the slide in a deck with stacks
    var columnCaption: NSTextField!
    var columnScrollView: NSScrollView!
    var columnNotesTextView: NotesTextView!
    var slideCaption: NSTextField!
    
    private var slideNotesTopConstraint: NSLayoutConstraint!
    private var columnNotesConstraints = [NSLayoutConstraint]()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    override func removeFromSuperview() {
        if !DisplayController.areNotesDisplayed || DisplayController.areDrawingToolsDisplayed {
            self.undoManager?.removeAllActions()
        }
        super.removeFromSuperview()
    }
    
    
    
    // MARK: - UI Setup/Update
    
    func setup() {
        // Setup info label for slide
        label = SlideInfoLabel(frame: .zero)
        
        label!.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(label!)
        self.addConstraints([NSLayoutConstraint(item: label!, attribute: .centerX, relatedBy: .equal, toItem: self, attribute: .centerX, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: label!, attribute: .top, relatedBy: .equal, toItem: self, attribute: .top, multiplier: 1.0, constant: 0.0),
                             NSLayoutConstraint(item: label!, attribute: .height, relatedBy: .equal, toItem: nil, attribute: .notAnAttribute, multiplier: 1.0, constant: 25.0)])
        
        
        // Notes of the slide
        let (slideScrollView, slideTextView) = makeNotesScrollView()
        notesScrollView = slideScrollView
        notesTextView = slideTextView
        self.addSubview(notesScrollView)
        
        slideNotesTopConstraint = NSLayoutConstraint(item: notesScrollView!, attribute: .top, relatedBy: .equal, toItem: label, attribute: .bottom, multiplier: 1.0, constant: 10.0)
        self.addConstraints([
            slideNotesTopConstraint,
            NSLayoutConstraint(item: notesScrollView!, attribute: .left, relatedBy: .equal, toItem: self, attribute: .left, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: notesScrollView!, attribute: .right, relatedBy: .equal, toItem: self, attribute: .right, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: notesScrollView!, attribute: .bottom, relatedBy: .equal, toItem: self, attribute: .bottom, multiplier: 1.0, constant: 0.0)
        ])
        
        setupColumnNotes()
        
        
        // Add finish button
        finishButton = NSButton(frame: .zero)
        finishButton.translatesAutoresizingMaskIntoConstraints = false
        finishButton.bezelStyle = .rounded
        finishButton.title = NSLocalizedString("Finish", comment: "The title for the finish button.")
        finishButton.target = self
        finishButton.action = #selector(finishPressed(_:))
        finishButton.isHidden = true
        
        if #available(OSX 10.14, *) {
            finishButton.appearance = NSAppearance(named: .darkAqua)
        }
        
        self.addSubview(finishButton)
        self.addConstraints([
            NSLayoutConstraint(item: finishButton!, attribute: .right, relatedBy: .equal, toItem: self, attribute: .right, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: finishButton!, attribute: .centerY, relatedBy: .equal, toItem: label!, attribute: .centerY, multiplier: 1.0, constant: 0.0),
            NSLayoutConstraint(item: finishButton!, attribute: .left, relatedBy: .greaterThanOrEqual, toItem: label!, attribute: .right, multiplier: 1.0, constant: 10.0)])
    }
    
    
    /** Creates a scroll view with a text view for notes. */
    private func makeNotesScrollView() -> (NSScrollView, NotesTextView) {
        // ScrollView setup
        let scrollView = NSScrollView()
        let contentSize = scrollView.contentSize
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.backgroundColor = NSColor(white: 0.1, alpha: 1.0)
        if #available(OSX 10.14, *) {
            scrollView.appearance = NSAppearance(named: .darkAqua)
        }
        
        
        // TextView setup
        let textView = NotesTextView(frame: .zero)
        textView.minSize = NSSize(width: 0, height: contentSize.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = .width
        textView.responderDelegate = self
        
        // Text container setup
        textView.textContainer?.containerSize = NSSize(width: contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        
        // Additional appearance setup for notes text field
        textView.backgroundColor = NSColor(red: 0.17, green: 0.17, blue: 0.17, alpha: 1.0)
        textView.insertionPointColor = .white
        textView.textColor = .white
        
        scrollView.documentView = textView
        return (scrollView, textView)
    }
    
    
    /** Sets up the notes of the column, which are shown above the notes of the slide in a deck with stacks. */
    private func setupColumnNotes() {
        columnCaption = makeCaption()
        slideCaption = makeCaption()
        self.addSubview(columnCaption)
        self.addSubview(slideCaption)
        
        let (scrollView, textView) = makeNotesScrollView()
        columnScrollView = scrollView
        columnNotesTextView = textView
        self.addSubview(columnScrollView)
        
        // The notes of the slide change the font size of all notes, and the column's notes follow them
        columnNotesTextView.changesFontSize = false
        columnNotesTextView.fontSource = notesTextView
        notesTextView.fontSizeDidChange = { [weak self] fontSize in
            self?.columnNotesTextView.font = NSFont.systemFont(ofSize: fontSize)
        }
        
        columnNotesTextView.placeholder = NSLocalizedString("Column Notes Placeholder", comment: "Shown in the empty notes of a column.")
        columnNotesTextView.kind = .column
        
        columnNotesConstraints = [
            columnCaption.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 10.0),
            columnCaption.leadingAnchor.constraint(equalTo: leadingAnchor),
            columnCaption.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            columnScrollView.topAnchor.constraint(equalTo: columnCaption.bottomAnchor, constant: 4.0),
            columnScrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            columnScrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            columnScrollView.heightAnchor.constraint(equalTo: heightAnchor, multiplier: 0.3),
            slideCaption.topAnchor.constraint(equalTo: columnScrollView.bottomAnchor, constant: 14.0),
            slideCaption.leadingAnchor.constraint(equalTo: leadingAnchor),
            slideCaption.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            notesScrollView.topAnchor.constraint(equalTo: slideCaption.bottomAnchor, constant: 4.0)]
        
        // Subscribe to changes, which show or hide the notes of the column
        PageController.subscribe(target: self, action: #selector(updateColumnNotes))
        SlideMapController.subscribe(target: self, action: #selector(updateColumnNotes))
        DocumentController.subscribeNewNotes(target: self, action: #selector(updateColumnNotes))
        DocumentController.subscribeDidOpenNotes(target: self, action: #selector(updateColumnNotes))
        
        updateColumnNotes()
    }
    
    
    private func makeCaption() -> NSTextField {
        let caption = NSTextField(labelWithString: "")
        caption.translatesAutoresizingMaskIntoConstraints = false
        caption.font = NSFont.systemFont(ofSize: 13.0, weight: .medium)
        caption.textColor = NSColor(white: 0.6, alpha: 1.0)
        caption.lineBreakMode = .byTruncatingTail
        return caption
    }
    
    
    /** Shows the notes of the column above the notes of the slide in a deck with stacks, and names both. Other decks only show the notes of the page. */
    @objc func updateColumnNotes() {
        let map = SlideMapController.map
        let page = PageController.currentPage
        let notesDocument = DocumentController.notesDocument
        let showsColumnNotes = notesDocument != nil && NotesDocument.columnNotesPage(forPage: page, in: map) != nil
        
        columnCaption.isHidden = !showsColumnNotes
        columnScrollView.isHidden = !showsColumnNotes
        slideCaption.isHidden = !showsColumnNotes
        if showsColumnNotes {
            slideNotesTopConstraint.isActive = false
            NSLayoutConstraint.activate(columnNotesConstraints)
        } else {
            NSLayoutConstraint.deactivate(columnNotesConstraints)
            slideNotesTopConstraint.isActive = true
        }
        
        guard showsColumnNotes, let notesDocument = notesDocument else { return }
        columnCaption.stringValue = String(format: NSLocalizedString("Column Notes Caption", comment: "Names the notes of a column, e.g. Column 4."), map.columnName(ofPage: page) ?? "")
        
        // The steps of a slide share its notes, unless a step has notes of its own
        let cell = map.cell(containing: page)
        let slideLabel = map.labels[cell.first ?? page]
        if cell.count > 1, let step = cell.firstIndex(of: page), notesDocument.notesPage(forPage: page, in: map) == page, step > 0 {
            slideCaption.stringValue = String(format: NSLocalizedString("Step Notes Caption", comment: "Names the notes of one step of a slide, e.g. Slide 3b, step 2."), slideLabel, step + 1)
        } else if cell.count > 1 {
            slideCaption.stringValue = String(format: NSLocalizedString("Shared Step Notes Caption", comment: "Names the notes, which all steps of a slide share, e.g. Slide 3b, all steps."), slideLabel)
        } else {
            slideCaption.stringValue = String(format: NSLocalizedString("Slide Notes Caption", comment: "Names the notes of a slide, e.g. Slide 4b."), slideLabel)
        }
    }
    
    
    @objc func finishPressed(_ sender: NSButton) {
        notesTextView.window?.makeFirstResponder(nil)
    }
    
    
    func showFinishButton() {
        NSAnimationContext.runAnimationGroup({ (context) in
            context.duration = 0.1
            context.allowsImplicitAnimation = true
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            finishButton.isHidden = false
        }, completionHandler: nil)
    }
    
    
    func hideFinishButton() {
        NSAnimationContext.runAnimationGroup({ (context) in
            context.duration = 0.2
            context.allowsImplicitAnimation = true
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            finishButton.isHidden = true
        }, completionHandler: nil)
    }
}




extension NotesEditor: TextViewResponderDelegate {
    func didBecomeFirstResponder() {
        showFinishButton()
    }
    
    func didResignFirstResponder() {
        hideFinishButton()
    }
}
