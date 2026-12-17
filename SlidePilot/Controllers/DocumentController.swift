//
//  DocumentController.swift
//  SlidePilot
//
//  Created by Pascal Braband on 24.04.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Foundation
import PDFKit

class DocumentController {
    
    public private(set) static var document: PDFDocument?
    public private(set) static var notesDocument: NotesDocument?
    
    /** Dictionary for storing drawing to the associated pages. */
    public private(set) static var drawings = [Int: Drawing]()
    
    private static var didSaveNotesCompletions = [(CompletionStatus) -> ()]()
    
    /** Returns the number of pages in the current document */
    public static var pageCount: Int {
        return document?.pageCount ?? 0
    }
    
    private static var documentObserver: FileObserver?
    
    
    
    // MARK: - Setters
    
    /** Sends a notification, that the document was changed. */
    public static func setDocument(_ document: PDFDocument, sender: Any) {
        self.document = document
        
        // Read the structure of the slides first, so that the subscribers see it
        SlideMapController.documentDidLoad(sender: sender)
        
        NotificationCenter.default.post(name: .didOpenDocument, object: sender)
        
        // Track document changes and update if needed. A reloaded document keeps its observer, to not miss changes in between.
        guard let documentURL = document.documentURL else { return }
        if documentObserver?.url != documentURL {
            documentObserver = FileObserver.init(URL: documentURL) {
                DispatchQueue.main.async {
                    reloadDocument()
                }
            }
        }

        // Reset all drawings
        deleteDrawings(sender: sender)
    }
    
    
    /** Requests to create a new notes document. */
    public static func createNewNotesDocument(sender: Any) {
        guard let document = self.document else { return }
        self.notesDocument = NotesDocument(pageCount: document.pageCount)
        NotificationCenter.default.post(name: .didCreateNewNotesDocument, object: sender)
    }
    
    
    /** Requests to save notes to file. */
    public static func requestSaveNotes(sender: Any, completion: ((CompletionStatus) -> ())? = nil) {
        // Only save if there are unsaved changes
        guard let notesDocument = notesDocument, notesDocument.isDocumentEdited else { return }
        
        // Add completion handler
        if let completion = completion {
            didSaveNotesCompletions.append(completion)
        }
        
        NotificationCenter.default.post(name: .requestSaveNotes, object: sender)
    }
    
    
    /** Sends a notification, that saving the document was saved with status value. */
    public static func didSaveNotes(status: CompletionStatus, sender: Any) {
        performDidSaveNotesCompletions(status)
        NotificationCenter.default.post(name: .didSaveNotes, object: sender, userInfo: ["status": status])
    }
    
    
    private static func performDidSaveNotesCompletions(_ status: CompletionStatus) {
        // Call all completions
        for completion in didSaveNotesCompletions {
            completion(status)
        }
        // Clear completions
        didSaveNotesCompletions.removeAll()
    }
    
    
    /** Sends a notification, that the notes were edited. */
    public static func didEditNotes(sender: Any) {
        NotificationCenter.default.post(name: .didEditNotes, object: sender)
    }
    
    
    /** Sends a notification, that a opening notes file was requested. */
    public static func requestOpenNotes(sender: Any) {
        NotificationCenter.default.post(name: .requestOpenNotes, object: sender)
    }
    
    
    /**
     Sends a notification, that a notes file was opened.
     If `document` is `nil`, then the `.didOpenNotes` notification is send with `false` as success value.
     If `document` is not `nil`, then the `.didOpenNotes` notification is send with `true` as success value.
     */
    public static func didOpenNotes(document: NotesDocument?, sender: Any) {
        if document != nil {
            notesDocument = document
            NotificationCenter.default.post(name: .didOpenNotes, object: sender, userInfo: ["success": true])
        } else {
            NotificationCenter.default.post(name: .didOpenNotes, object: sender, userInfo: ["success": false])
        }
    }
    
    
    /** Saves a drawing for a given page (index). */
    public static func saveDrawing(_ drawing: Drawing, at page: Int, sender: Any) {
        drawings[page] = drawing
        NotificationCenter.default.post(name: .didUpdateDrawings, object: sender)
    }
    
    
    /** Deletes all drawings. */
    public static func deleteDrawings(sender: Any) {
        drawings = [Int: Drawing]()
        NotificationCenter.default.post(name: .didUpdateDrawings, object: sender)
    }
    
    
    
    
    // MARK: - Subscribe
    
    /** Subscribes a target to all `.didOpenDocument` notifications sent by `DocumentController`. */
    public static func subscribeDidOpenDocument(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didOpenDocument, object: nil)
    }
    
    
    /** Subscribes a target to all `.createNewNotesDocument` notifications sent by `DocumentController`. */
    public static func subscribeNewNotes(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didCreateNewNotesDocument, object: nil)
    }
    
    
    /** Subscribes a target to all `.requestSaveNotes` notifications sent by `DocumentController`. */
    public static func subscribeRequestSaveNotes(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .requestSaveNotes, object: nil)
    }
    
    
    /** Subscribes a target to all `.didSaveNotes` notifications sent by `DocumentController`. */
    public static func subscribeDidSaveNotes(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didSaveNotes, object: nil)
    }
    
    
    /** Subscribes a target to all `.didEditNotes` notifications sent by `DocumentController`. */
    public static func subscribeDidEditNotes(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didEditNotes, object: nil)
    }
    
    
    /** Subscribes a target to all `.requestOpenNotes` notifications sent by `DocumentController`. */
    public static func subscribeRequestOpenNotes(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .requestOpenNotes, object: nil)
    }
    
    
    /** Subscribes a target to all `.didOpenNotes` notifications sent by `DocumentController`. */
    public static func subscribeDidOpenNotes(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didOpenNotes, object: nil)
    }
    
    
    /** Subscribes a target to all `.didUpdateDrawings` notifications sent by `DocumentController`. */
    public static func subscribeDidUpdateDrawings(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didUpdateDrawings, object: nil)
    }
    
    
    /** Unsubscribes a target from all notifications sent by `DocumentController`. */
    public static func unsubscribe(target: Any) {
        NotificationCenter.default.removeObserver(target, name: .didOpenDocument, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didCreateNewNotesDocument, object: nil)
        NotificationCenter.default.removeObserver(target, name: .requestSaveNotes, object: nil)
        NotificationCenter.default.removeObserver(target, name: .requestOpenNotes, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didSaveNotes, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didEditNotes, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didOpenNotes, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didUpdateDrawings, object: nil)
    }
    
    
    
    
    // MARK: Helpers
    
    /** A reload, which finds an incomplete PDF (e.g. while it is still being written, or after a failed build), looks again this often, for this long. The current version stays on screen meanwhile. */
    private static let reloadRetryInterval: TimeInterval = 0.5
    private static let reloadRetryDuration: TimeInterval = 15

    private static let reloadQueue = DispatchQueue(label: "SlidePilot.DocumentReload", qos: .userInitiated)

    /** Counts the changes of the file, so that only the newest one is reloaded. Only used on the main queue. */
    private static var reloadGeneration = 0

    private static func reloadDocument() {
        guard let documentURL = document?.documentURL else { return }
        reloadGeneration += 1
        attemptReload(of: documentURL, generation: reloadGeneration, until: Date().addingTimeInterval(reloadRetryDuration))
    }


    private static func attemptReload(of documentURL: URL, generation: Int, until deadline: Date) {
        guard generation == reloadGeneration else { return }

        reloadQueue.async {
            let pdfDocument = PDFLoader.loadCompleteDocument(at: documentURL)

            DispatchQueue.main.async {
                // A newer change of the file, or another document, replaces this reload
                guard generation == reloadGeneration, document?.documentURL == documentURL else { return }

                guard let pdfDocument = pdfDocument else {
                    guard Date() < deadline else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + reloadRetryInterval) {
                        attemptReload(of: documentURL, generation: generation, until: deadline)
                    }
                    return
                }

                // Set global document
                setDocument(pdfDocument, sender: self)

                // Update notes document to fill (new) empty pages
                self.notesDocument?.fillContents(to: pdfDocument.pageCount)

                // Return to the old current page
                PageController.restoreCurrentPage(sender: self)
            }
        }
    }
}




extension Notification.Name {
    static let didOpenDocument = Notification.Name("didOpenDocument")
    static let didCreateNewNotesDocument = Notification.Name("didCreateNewNotesDocument")
    static let requestSaveNotes = Notification.Name("requestSaveNotes")
    static let requestOpenNotes = Notification.Name("requestOpenNotes")
    static let didSaveNotes = Notification.Name("didSaveNotes")
    static let didEditNotes = Notification.Name("didEditNotes")
    static let didOpenNotes = Notification.Name("didOpenNotes")
    static let didUpdateDrawings = Notification.Name("didUpdateDrawings")
}
