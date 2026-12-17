//
//  SlideMapOverrides.swift
//  SlidePilot
//

import Foundation

/**
 The structure a presenter set by hand, for decks whose labels carry no structure.
 
 The overrides are stored next to the PDF in `<pdf-name>-slidemap.json`, keyed by the 0-based page index. The file also records the size and modification date of the PDF, so that overrides for an older version of the PDF are ignored.
 */
struct SlideMapOverrides: Codable, Equatable {
    
    /** The file version of the PDF, which the overrides were made for. */
    struct PDFFingerprint: Codable, Equatable {
        var size: Int
        /** Seconds since 1970. */
        var modified: Double
        
        init(size: Int, modified: Double) {
            self.size = size
            self.modified = modified
        }
        
        /** Reads the size and modification date of a file. */
        init?(fileAt url: URL) {
            guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
                  let size = (attributes[.size] as? NSNumber)?.intValue,
                  let modified = attributes[.modificationDate] as? Date else { return nil }
            self.init(size: size, modified: modified.timeIntervalSince1970)
        }
        
        func matches(_ other: PDFFingerprint) -> Bool {
            // Dates lose some precision in JSON
            return size == other.size && abs(modified - other.modified) < 0.001
        }
    }
    
    
    var version: Int = 1
    var pdf: PDFFingerprint
    /** The roles set by hand, by page index. */
    var pages: [String: SlideMap.Role]
    
    
    init(pdf: PDFFingerprint, roles: [Int: SlideMap.Role]) {
        self.pdf = pdf
        self.pages = Dictionary(uniqueKeysWithValues: roles.map { (String($0.key), $0.value) })
    }
    
    
    /** The roles set by hand, by page index. Keys which aren't page indices are left out. */
    var roles: [Int: SlideMap.Role] {
        var roles = [Int: SlideMap.Role]()
        for (key, role) in pages {
            if let page = Int(key), page >= 0 {
                roles[page] = role
            }
        }
        return roles
    }
    
    
    /** Applies the overrides to the roles derived from the labels. */
    static func apply(_ overrides: [Int: SlideMap.Role], to roles: [SlideMap.Role]) -> [SlideMap.Role] {
        var result = roles
        for (page, role) in overrides where result.indices.contains(page) {
            result[page] = role
        }
        if !result.isEmpty {
            result[0] = .column
        }
        return result
    }
    
    
    
    // MARK: - File
    
    /** The URL of the sidecar file for a PDF, e.g. `Talk-slidemap.json` for `Talk.pdf`. */
    static func url(forDocumentAt documentURL: URL) -> URL {
        let name = documentURL.deletingPathExtension().lastPathComponent + "-slidemap.json"
        return documentURL.deletingLastPathComponent().appendingPathComponent(name)
    }
    
    
    /**
     Loads the overrides for a PDF.
     
     - returns:
     The overrides, or `nil` if there is no sidecar file, it cannot be read, or it was made for another version of the PDF.
     */
    static func load(forDocumentAt documentURL: URL) -> SlideMapOverrides? {
        guard let data = try? Data(contentsOf: url(forDocumentAt: documentURL)),
              let overrides = try? JSONDecoder().decode(SlideMapOverrides.self, from: data),
              let fingerprint = PDFFingerprint(fileAt: documentURL),
              overrides.pdf.matches(fingerprint) else { return nil }
        return overrides
    }
    
    
    /** Saves the overrides next to the PDF, or removes the sidecar file if there are none. */
    @discardableResult
    static func save(_ roles: [Int: SlideMap.Role], forDocumentAt documentURL: URL) -> Bool {
        let sidecarURL = url(forDocumentAt: documentURL)
        
        guard !roles.isEmpty else {
            if FileManager.default.fileExists(atPath: sidecarURL.path) {
                return (try? FileManager.default.removeItem(at: sidecarURL)) != nil
            }
            return true
        }
        
        guard let fingerprint = PDFFingerprint(fileAt: documentURL) else { return false }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(SlideMapOverrides(pdf: fingerprint, roles: roles)) else { return false }
        return (try? data.write(to: sidecarURL, options: .atomic)) != nil
    }
}
