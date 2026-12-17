//
//  SlideMinimapView.swift
//  SlidePilot
//

import Cocoa

/**
 A small picture of the two-dimensional map: columns from left to right, the cells of a column from top to bottom.
 
 The current cell is highlighted, and fills up as its steps are shown. Clicking a cell shows its first page. If the deck is too wide, the minimap shows the columns around the current one.
 */
class SlideMinimapView: NSView {
    
    var map = SlideMap.linear(pageCount: 0) {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
        }
    }
    
    var currentPage: Int = 0 {
        didSet {
            needsDisplay = true
        }
    }
    
    /** The width divided by the height of a slide, to draw cells in the shape of the slides. */
    var slideAspectRatio: CGFloat = 16.0 / 10.0 {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
        }
    }
    
    /** Called with the first page of a cell, when the cell is clicked. */
    var onSelectPage: ((Int) -> Void)?
    
    
    private let preferredCellHeight: CGFloat = 12.0
    private let minimumCellHeight: CGFloat = 3.0
    private let spacingRatio: CGFloat = 0.3
    
    private var hoveredCell: (column: Int, cell: Int)?
    
    static let currentColor = NSColor(red: 238.0/255.0, green: 175.0/255.0, blue: 25.0/255.0, alpha: 1.0)
    
    
    override var isFlipped: Bool {
        return true
    }
    
    
    override var intrinsicContentSize: NSSize {
        let geometry = Geometry(cellHeight: preferredCellHeight, aspectRatio: slideAspectRatio, spacingRatio: spacingRatio)
        let maxCells = CGFloat(map.columns.map { $0.count }.max() ?? 0)
        let columns = CGFloat(map.columns.count)
        return NSSize(width: max(0, columns * geometry.columnPitch - geometry.spacing),
                      height: max(0, maxCells * geometry.rowPitch - geometry.spacing))
    }
    
    
    
    // MARK: - Geometry
    
    private struct Geometry {
        let cellWidth: CGFloat
        let cellHeight: CGFloat
        let spacing: CGFloat
        
        init(cellHeight: CGFloat, aspectRatio: CGFloat, spacingRatio: CGFloat) {
            self.cellHeight = cellHeight
            self.cellWidth = cellHeight * aspectRatio
            self.spacing = max(1.0, cellHeight * spacingRatio * 1.5)
        }
        
        var columnPitch: CGFloat { cellWidth + spacing }
        var rowPitch: CGFloat { cellHeight + spacing }
    }
    
    
    /** Where the cells are drawn: the geometry, which fits the map into the bounds, and the visible columns. */
    private struct Placement {
        let geometry: Geometry
        let firstColumn: Int
        let visibleColumns: Int
        let origin: NSPoint
    }
    
    
    private func placement() -> Placement {
        let columns = max(1, map.columns.count)
        let maxCells = max(1, map.columns.map { $0.count }.max() ?? 1)
        
        // Largest cells, which let all cells of the highest column fit
        var cellHeight = preferredCellHeight
        let preferred = Geometry(cellHeight: preferredCellHeight, aspectRatio: slideAspectRatio, spacingRatio: spacingRatio)
        let fullHeight = CGFloat(maxCells) * preferred.rowPitch - preferred.spacing
        let fullWidth = CGFloat(columns) * preferred.columnPitch - preferred.spacing
        let scale = min(1.0, bounds.height / max(fullHeight, 1), bounds.width / max(fullWidth, 1))
        cellHeight = max(minimumCellHeight, preferredCellHeight * scale)
        let geometry = Geometry(cellHeight: cellHeight, aspectRatio: slideAspectRatio, spacingRatio: spacingRatio)
        
        // Show a window of columns around the current column, if not all of them fit
        let visibleColumns = max(1, min(columns, Int((bounds.width + geometry.spacing) / geometry.columnPitch)))
        let currentColumn = map.position(ofPage: currentPage)?.column ?? 0
        let firstColumn = max(0, min(columns - visibleColumns, currentColumn - visibleColumns / 2))
        
        // Center the drawing in the bounds
        let width = CGFloat(visibleColumns) * geometry.columnPitch - geometry.spacing
        let height = CGFloat(maxCells) * geometry.rowPitch - geometry.spacing
        let origin = NSPoint(x: max(0, (bounds.width - width) / 2), y: max(0, (bounds.height - height) / 2))
        return Placement(geometry: geometry, firstColumn: firstColumn, visibleColumns: visibleColumns, origin: origin)
    }
    
    
    private func rect(column: Int, cell: Int, in layout: Placement) -> NSRect {
        return NSRect(x: layout.origin.x + CGFloat(column - layout.firstColumn) * layout.geometry.columnPitch,
                      y: layout.origin.y + CGFloat(cell) * layout.geometry.rowPitch,
                      width: layout.geometry.cellWidth,
                      height: layout.geometry.cellHeight)
    }
    
    
    private func cell(at point: NSPoint) -> (column: Int, cell: Int)? {
        let layout = placement()
        for column in layout.firstColumn..<min(map.columns.count, layout.firstColumn + layout.visibleColumns) {
            for cell in map.columns[column].indices {
                if rect(column: column, cell: cell, in: layout).insetBy(dx: -layout.geometry.spacing / 2, dy: -layout.geometry.spacing / 2).contains(point) {
                    return (column, cell)
                }
            }
        }
        return nil
    }
    
    
    
    // MARK: - Drawing
    
    override func draw(_ dirtyRect: NSRect) {
        guard !map.columns.isEmpty else { return }
        let layout = placement()
        let current = map.position(ofPage: currentPage)
        let radius = min(2.0, layout.geometry.cellHeight / 4)
        
        for column in layout.firstColumn..<min(map.columns.count, layout.firstColumn + layout.visibleColumns) {
            for cell in map.columns[column].indices {
                let cellRect = rect(column: column, cell: cell, in: layout)
                let path = NSBezierPath(roundedRect: cellRect, xRadius: radius, yRadius: radius)
                let isHovered = hoveredCell.map { $0.column == column && $0.cell == cell } ?? false
                
                if let current = current, current.column == column, current.cell == cell {
                    // The current cell fills up as its steps are shown
                    let steps = map.columns[column][cell].count
                    NSColor(white: 1.0, alpha: 0.15).setFill()
                    path.fill()
                    let progress = cellRect.width * CGFloat(current.step + 1) / CGFloat(steps)
                    NSGraphicsContext.saveGraphicsState()
                    path.addClip()
                    SlideMinimapView.currentColor.setFill()
                    NSRect(x: cellRect.minX, y: cellRect.minY, width: progress, height: cellRect.height).fill()
                    NSGraphicsContext.restoreGraphicsState()
                    SlideMinimapView.currentColor.setStroke()
                    path.lineWidth = 1.0
                    path.stroke()
                } else {
                    let isCurrentColumn = current?.column == column
                    NSColor(white: 1.0, alpha: isCurrentColumn ? 0.45 : 0.22).setFill()
                    path.fill()
                }
                
                if isHovered {
                    NSColor.white.setStroke()
                    path.lineWidth = 1.0
                    path.stroke()
                }
            }
        }
        
        // Fade out the edges, where columns are left out
        if layout.firstColumn > 0 {
            drawEdgeFade(at: .minX)
        }
        if layout.firstColumn + layout.visibleColumns < map.columns.count {
            drawEdgeFade(at: .maxX)
        }
    }
    
    
    private func drawEdgeFade(at edge: NSRectEdge) {
        let width = min(16.0, bounds.width / 6)
        let rect = edge == .minX ? NSRect(x: 0, y: 0, width: width, height: bounds.height) : NSRect(x: bounds.maxX - width, y: 0, width: width, height: bounds.height)
        let background = NSColor(white: 0.07, alpha: 1.0)
        let gradient = NSGradient(starting: background, ending: background.withAlphaComponent(0.0))
        gradient?.draw(in: rect, angle: edge == .minX ? 0 : 180)
    }
    
    
    
    // MARK: - Mouse
    
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil))
    }
    
    
    override func mouseMoved(with event: NSEvent) {
        let hovered = cell(at: convert(event.locationInWindow, from: nil))
        if hovered?.column != hoveredCell?.column || hovered?.cell != hoveredCell?.cell {
            hoveredCell = hovered
            toolTip = hovered.map { hovered in map.columns[hovered.column][hovered.cell].first.map { map.labels[$0] } ?? "" }
            needsDisplay = true
        }
    }
    
    
    override func mouseExited(with event: NSEvent) {
        hoveredCell = nil
        toolTip = nil
        needsDisplay = true
    }
    
    
    override func mouseDown(with event: NSEvent) {
        guard let clicked = cell(at: convert(event.locationInWindow, from: nil)),
              let page = map.columns[clicked.column][clicked.cell].first else { return }
        onSelectPage?(page)
    }
    
    
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
}
