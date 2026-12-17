//
//  PDFMedia.swift
//  SlidePilot
//

import Cocoa
import PDFKit
import CryptoKit

/** A video or animated image, which is played on top of a PDF page. */
struct PDFMedia {
    
    /** Location of the media file. Media embedded in the PDF is extracted to a temporary file. */
    let url: URL
    
    /** Position of the media on the page, in PDF page coordinates. */
    let bounds: CGRect
    
    let autoplay: Bool
    let loops: Bool
    
    /** Animated images are shown in an image view, because AVPlayer can't play them. */
    var isAnimatedImage: Bool {
        return url.pathExtension.lowercased() == "gif"
    }
}




extension PDFDocument {
    
    /** Returns the media, that should be played on the page at the given index. */
    func media(onPage index: Int) -> [PDFMedia] {
        return PDFMediaLibrary.shared.movies(onPage: index, of: self) + PDFMediaLibrary.shared.attachedMedia(onPage: index, of: self)
    }
}




/**
 Reads the media of a PDF:
 - Movie annotations, such as the ones created by `\movie` of the LaTeX multimedia package (used by Beamer).
 - Media attached by the presio Typst package (https://typst.app/universe/package/presio). presio attaches every media file to the PDF, together with a `media-slide-<page>-<id>.json` descriptor, which contains the placement of the media on the page.

 Media embedded in the PDF is extracted to temporary files, which are removed when another document is loaded.
 */
class PDFMediaLibrary {
    
    static let shared = PDFMediaLibrary()
    
    private weak var document: PDFDocument?
    
    /** Embedded files of the current document by their name. The streams are only valid while `documentRef` is retained. */
    private var documentRef: CGPDFDocument?
    private var embeddedFiles = [String: CGPDFStreamRef]()
    private var descriptors = [Int: [MediaDescriptor]]()
    private var extractedFiles = [String: URL]()
    private var extractedMovies = [CGPDFStreamRef: URL]()

    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent("SlidePilot Media", isDirectory: true)


    /** Returns the media of the movie annotations on the page. */
    func movies(onPage index: Int, of document: PDFDocument) -> [PDFMedia] {
        if self.document !== document {
            load(document)
        }

        // Core Graphics counts pages starting at 1
        guard let page = documentRef?.page(at: index + 1) else { return [] }
        return MovieAnnotation.read(from: page).compactMap { movie in
            guard let url = url(forMovieFile: movie.file, of: document) else { return nil }
            return PDFMedia(url: url, bounds: movie.bounds, autoplay: movie.autostart, loops: movie.loops)
        }
    }


    func attachedMedia(onPage index: Int, of document: PDFDocument) -> [PDFMedia] {
        if self.document !== document {
            load(document)
        }
        
        guard let page = document.page(at: index), let pageDescriptors = descriptors[index] else { return [] }
        let mediaBox = page.bounds(for: .mediaBox)
        
        return pageDescriptors.compactMap { descriptor in
            guard let url = url(for: descriptor) else { return nil }
            // presio measures from the top left corner of the page, PDF coordinates start at the bottom left
            let bounds = CGRect(x: mediaBox.minX + descriptor.x,
                                y: mediaBox.maxY - descriptor.y - descriptor.height,
                                width: descriptor.width,
                                height: descriptor.height)
            return PDFMedia(url: url, bounds: bounds, autoplay: descriptor.autoplay ?? true, loops: descriptor.loop ?? true)
        }
    }
    
    
    private func load(_ document: PDFDocument) {
        self.document = document
        documentRef = document.documentRef
        embeddedFiles = [:]
        descriptors = [:]
        extractedFiles = [:]
        extractedMovies = [:]
        try? FileManager.default.removeItem(at: directory)
        
        // Embedded files are listed in the name tree at /Root /Names /EmbeddedFiles
        guard let catalog = documentRef?.catalog else { return }
        var names: CGPDFDictionaryRef?
        var embeddedFilesTree: CGPDFDictionaryRef?
        guard CGPDFDictionaryGetDictionary(catalog, "Names", &names), let namesDictionary = names,
              CGPDFDictionaryGetDictionary(namesDictionary, "EmbeddedFiles", &embeddedFilesTree), let tree = embeddedFilesTree else { return }
        collectEmbeddedFiles(in: tree)
        
        for (name, stream) in embeddedFiles where name.hasPrefix("media-slide-") && name.hasSuffix(".json") {
            guard let data = Self.data(of: stream),
                  let descriptor = try? JSONDecoder().decode(MediaDescriptor.self, from: data) else { continue }
            // presio counts pages starting at 1
            descriptors[descriptor.slide - 1, default: []].append(descriptor)
        }
    }
    
    
    /** Adds all files of the name tree node and its children to `embeddedFiles`. */
    private func collectEmbeddedFiles(in node: CGPDFDictionaryRef, depth: Int = 0) {
        var names: CGPDFArrayRef?
        if CGPDFDictionaryGetArray(node, "Names", &names), let namesArray = names {
            // The array alternates between the file name and its file specification
            for index in stride(from: 0, to: CGPDFArrayGetCount(namesArray) - 1, by: 2) {
                var name: CGPDFStringRef?
                var fileSpecification: CGPDFDictionaryRef?
                var embeddedFile: CGPDFDictionaryRef?
                var stream: CGPDFStreamRef?
                guard CGPDFArrayGetString(namesArray, index, &name), let nameString = name.flatMap(CGPDFStringCopyTextString),
                      CGPDFArrayGetDictionary(namesArray, index + 1, &fileSpecification), let specification = fileSpecification,
                      CGPDFDictionaryGetDictionary(specification, "EF", &embeddedFile), let embeddedFileDictionary = embeddedFile,
                      CGPDFDictionaryGetStream(embeddedFileDictionary, "F", &stream) || CGPDFDictionaryGetStream(embeddedFileDictionary, "UF", &stream),
                      let fileStream = stream else { continue }
                // Typst prefixes the name with the path of the file calling pdf.attach, e.g. "src/media-demo_gif.gif"
                embeddedFiles[(nameString as NSString).lastPathComponent] = fileStream
            }
        }
        
        // Guard against cyclic trees in malformed documents
        guard depth < 32 else { return }
        var kids: CGPDFArrayRef?
        if CGPDFDictionaryGetArray(node, "Kids", &kids), let kidsArray = kids {
            for index in 0..<CGPDFArrayGetCount(kidsArray) {
                var kid: CGPDFDictionaryRef?
                guard CGPDFArrayGetDictionary(kidsArray, index, &kid), let kidDictionary = kid else { continue }
                collectEmbeddedFiles(in: kidDictionary, depth: depth + 1)
            }
        }
    }
    
    
    private func url(for descriptor: MediaDescriptor) -> URL? {
        switch descriptor.kind {
        case "file":
            guard let filename = descriptor.filename else { return nil }
            return extractedFile(named: filename)
        case "url":
            guard let url = descriptor.url.flatMap(URL.init(string:)), ["http", "https"].contains(url.scheme?.lowercased()) else { return nil }
            return url
        default:
            // YouTube and Vimeo pages can't be played by AVPlayer
            return nil
        }
    }
    
    
    /** Writes the embedded file to a temporary file, so that it can be played. */
    private func extractedFile(named name: String) -> URL? {
        let fileName = (name as NSString).lastPathComponent
        if let url = extractedFiles[fileName] { return url }
        guard let stream = embeddedFiles[fileName], let data = Self.data(of: stream) else { return nil }
        
        let url = directory.appendingPathComponent(fileName)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: nil)
            try data.write(to: url, options: .atomic)
        } catch {
            return nil
        }
        extractedFiles[fileName] = url
        return url
    }


    /**
     Returns the URL of a movie, given the file specification of its annotation (the `/F` entry of the movie dictionary).

     A movie stored in the PDF is extracted to a temporary file. Otherwise the file specification names a web URL, an absolute path or a path relative to the PDF, which may contain spaces.
     */
    private func url(forMovieFile file: CGPDFObjectRef, of document: PDFDocument) -> URL? {
        var name = Self.string(of: file)
        var specificationDictionary: CGPDFDictionaryRef?
        if CGPDFObjectGetValue(file, .dictionary, &specificationDictionary), let specification = specificationDictionary {
            name = Self.string(for: ["UF", "F"], in: specification)

            var embeddedFile: CGPDFDictionaryRef?
            var stream: CGPDFStreamRef?
            if CGPDFDictionaryGetDictionary(specification, "EF", &embeddedFile), let embeddedFileDictionary = embeddedFile,
               CGPDFDictionaryGetStream(embeddedFileDictionary, "UF", &stream) || CGPDFDictionaryGetStream(embeddedFileDictionary, "F", &stream),
               let movieStream = stream {
                return extractedMovie(movieStream, named: name)
            }
        }

        guard let path = name, !path.isEmpty else { return nil }
        if let url = URL(string: path), let scheme = url.scheme?.lowercased(), ["http", "https", "file"].contains(scheme) {
            return url
        }
        if (path as NSString).isAbsolutePath {
            return URL(fileURLWithPath: path)
        }
        return document.documentURL?.deletingLastPathComponent().appendingPathComponent(path)
    }


    /**
     Writes a movie stored in the PDF to a temporary file, so that it can be played.

     The file is named after its content, so that a movie gets the same URL on every page showing it and after the PDF was reloaded. The players are matched by their URL, so the movie keeps playing then.
     */
    private func extractedMovie(_ stream: CGPDFStreamRef, named name: String?) -> URL? {
        if let url = extractedMovies[stream] { return url }
        guard let data = Self.data(of: stream) else { return nil }

        let digest = SHA256.hash(data: data).prefix(16).map({ String(format: "%02x", $0) }).joined()
        let pathExtension = ((name ?? "") as NSString).pathExtension
        let url = directory.appendingPathComponent("Movies", isDirectory: true)
            .appendingPathComponent(digest)
            .appendingPathExtension(pathExtension.isEmpty ? "mp4" : pathExtension)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: nil)
            if !FileManager.default.fileExists(atPath: url.path) {
                try data.write(to: url, options: .atomic)
            }
        } catch {
            return nil
        }
        extractedMovies[stream] = url
        return url
    }


    private static func string(of object: CGPDFObjectRef) -> String? {
        var string: CGPDFStringRef?
        guard CGPDFObjectGetValue(object, .string, &string), let text = string.flatMap(CGPDFStringCopyTextString) else { return nil }
        return text as String
    }


    /** Returns the string of the first of the keys, which the dictionary contains. */
    private static func string(for keys: [String], in dictionary: CGPDFDictionaryRef) -> String? {
        for key in keys {
            var object: CGPDFObjectRef?
            if CGPDFDictionaryGetObject(dictionary, key, &object), let value = object, let text = string(of: value) {
                return text
            }
        }
        return nil
    }

    
    private static func data(of stream: CGPDFStreamRef) -> Data? {
        var format = CGPDFDataFormat.raw
        guard let data = CGPDFStreamCopyData(stream, &format), format == .raw else { return nil }
        return data as Data
    }
    
    
    /** Placement of a media file, as written by presio. Lengths are in points, measured from the top left corner of the page. */
    private struct MediaDescriptor: Decodable {
        let kind: String
        let slide: Int
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
        let height: CGFloat
        let autoplay: Bool?
        let loop: Bool?
        let filename: String?
        let url: String?
        
        enum CodingKeys: String, CodingKey {
            case kind, slide, autoplay, loop, filename, url
            case x = "x_pt", y = "y_pt", width = "w_pt", height = "h_pt"
        }
    }
}




/**
 A movie annotation of a PDF page, as created by `\movie` of the LaTeX multimedia package.
 
 The page is read with Core Graphics, because PDFKit's annotation values don't reliably expose the file specification, e.g. for movies stored in the PDF.
 Based on the movie support of SlidePilot by Thomas Eskridge and mark-vis.
 */
struct MovieAnnotation {
    
    /** The file specification (`/F` of the movie dictionary). Only valid while the document is retained. */
    let file: CGPDFObjectRef
    
    /** Position of the movie on the page, in PDF page coordinates. */
    let bounds: CGRect
    
    /** Whether the movie plays as soon as its page is shown (`\movie[autostart]`). */
    let autostart: Bool
    
    /** Whether the movie starts again at its end (`\movie[loop]`, `\movie[repeat]` or `\movie[palindrome]`). */
    let loops: Bool
    
    
    static func read(from page: CGPDFPage) -> [MovieAnnotation] {
        var annotationsArray: CGPDFArrayRef?
        guard let pageDictionary = page.dictionary,
              CGPDFDictionaryGetArray(pageDictionary, "Annots", &annotationsArray), let annotations = annotationsArray else { return [] }
        let autostartTitles = pageOpenMovieTitles(page: pageDictionary, annotations: annotations)
        
        var movies = [MovieAnnotation]()
        for index in 0..<CGPDFArrayGetCount(annotations) {
            var annotationDictionary: CGPDFDictionaryRef?
            var movieDictionary: CGPDFDictionaryRef?
            var fileObject: CGPDFObjectRef?
            var rectArray: CGPDFArrayRef?
            guard CGPDFArrayGetDictionary(annotations, index, &annotationDictionary), let annotation = annotationDictionary,
                  CGPDFDictionaryGetDictionary(annotation, "Movie", &movieDictionary), let movie = movieDictionary,
                  CGPDFDictionaryGetObject(movie, "F", &fileObject), let file = fileObject,
                  CGPDFDictionaryGetArray(annotation, "Rect", &rectArray), let rect = rectArray,
                  let bounds = Self.rect(from: rect) else { continue }
            
            var title: CGPDFStringRef?
            let autostart = CGPDFDictionaryGetString(annotation, "T", &title)
                && title.flatMap(CGPDFStringCopyTextString).map({ autostartTitles.contains($0 as String) }) == true
            
            // Beamer's loop, repeat and palindrome options write /A << /Mode /Repeat >> or /A << /Mode /Palindrome >>. A palindrome plays forward again.
            var activation: CGPDFDictionaryRef?
            var mode: UnsafePointer<CChar>?
            let loops = CGPDFDictionaryGetDictionary(annotation, "A", &activation) && activation.map({
                CGPDFDictionaryGetName($0, "Mode", &mode) && mode.map({ ["Repeat", "Palindrome"].contains(String(cString: $0)) }) == true
            }) == true
            
            movies.append(MovieAnnotation(file: file, bounds: bounds, autostart: autostart, loops: loops))
        }
        return movies
    }
    
    
    private static func rect(from array: CGPDFArrayRef) -> CGRect? {
        guard CGPDFArrayGetCount(array) == 4 else { return nil }
        var values = [CGFloat]()
        for index in 0..<4 {
            var number: CGPDFReal = 0
            guard CGPDFArrayGetNumber(array, index, &number) else { return nil }
            values.append(CGFloat(number))
        }
        return CGRect(x: min(values[0], values[2]), y: min(values[1], values[3]),
                      width: abs(values[2] - values[0]), height: abs(values[3] - values[1]))
    }
    
    
    /**
     Titles of the movies, which play when the page opens. Beamer's `\movie[autostart]` adds a hidden widget, whose page open action (`/AA /PO`) plays the movie by its title (`/T`). The pdfmark route puts the same action in the page's open action (`/AA /O`).
     */
    private static func pageOpenMovieTitles(page: CGPDFDictionaryRef, annotations: CGPDFArrayRef) -> Set<String> {
        var titles = Set<String>()
        
        func collect(from owner: CGPDFDictionaryRef, trigger: String) {
            var additionalActions: CGPDFDictionaryRef?
            var actionDictionary: CGPDFDictionaryRef?
            var type: UnsafePointer<CChar>?
            var title: CGPDFStringRef?
            guard CGPDFDictionaryGetDictionary(owner, "AA", &additionalActions), let triggers = additionalActions,
                  CGPDFDictionaryGetDictionary(triggers, trigger, &actionDictionary), let action = actionDictionary,
                  CGPDFDictionaryGetName(action, "S", &type), let actionType = type, String(cString: actionType) == "Movie",
                  CGPDFDictionaryGetString(action, "T", &title), let text = title.flatMap(CGPDFStringCopyTextString) else { return }
            
            // A missing operation means Play
            var operation: UnsafePointer<CChar>?
            if CGPDFDictionaryGetName(action, "Operation", &operation), let operationName = operation, String(cString: operationName) != "Play" {
                return
            }
            titles.insert(text as String)
        }
        
        collect(from: page, trigger: "O")
        for index in 0..<CGPDFArrayGetCount(annotations) {
            var annotation: CGPDFDictionaryRef?
            if CGPDFArrayGetDictionary(annotations, index, &annotation), let annotationDictionary = annotation {
                collect(from: annotationDictionary, trigger: "PO")
            }
        }
        return titles
    }
}
