import AppKit
import CryptoKit
import ImageIO
import SpaceCommandCore
import SpaceCommandIndex
import UniformTypeIdentifiers

/// An image copy, or files copied in Finder, on the Clipboard tab
/// (docs/design/clipboard.md › Images, files and Save to Post). An image's
/// bytes are kept on this Mac only, in the app's own caches folder, while
/// its copy is listed; a Finder file is kept as its path, never copied.
enum ClipMedia {
    case image(ClipImage)
    case files(ClipFiles)
    /// An image over the limit: nothing kept, nothing to copy back.
    case tooLarge(bytes: Int)

    /// Images over this aren't kept (question 109): fixed, not a setting.
    static let limit = 20 * 1024 * 1024

    var files: ClipFiles? {
        if case .files(let files) = self { return files }
        return nil
    }

    var image: ClipImage? {
        switch self {
        case .image(let image): image
        case .files(let files): files.image
        case .tooLarge: nil
        }
    }

    /// What it reads as where a copy is a line (Today's Latest copy).
    var summary: String {
        switch self {
        case .image(let image): "\(image.kind), \(ClipImage.dimensions(image.pixels))"
        case .files(let files): files.name
        case .tooLarge(let bytes): "Too large to keep (\(ClipImage.megabytes(bytes)))"
        }
    }

    /// What search matches: an image's kind, file name and the app it came
    /// from; a file's name and path.
    var searchText: String {
        switch self {
        case .image(let image): [image.kind, image.source, "image"].compactMap(\.self).joined(separator: " ")
        case .files(let files): (files.urls.map(\.path) + ["file", files.image == nil ? "" : "image"]).joined(separator: " ")
        case .tooLarge: "image too large"
        }
    }
}

/// An image: its bytes as copied (in the caches folder, or a Finder file
/// where it lies), a thumbnail, and the options Copy and Save to Post use.
struct ClipImage {
    /// The bytes: a kept copy, or the Finder file itself.
    let url: URL
    let type: UTType
    let pixels: CGSize
    let bytes: Int
    let thumbnail: NSImage
    /// "Screenshot" or "Image".
    let kind: String
    /// The app it came from, when that isn't a screenshot.
    let source: String?
    /// Drawn at 2× (144 dpi): a Retina screenshot, which Half Size takes to 1×.
    let retina: Bool
    var half: Bool
    var jpeg: Bool

    /// What the options make, worked out once each, off the main thread.
    var made: [Options: Made] = [:]

    struct Options: Hashable { var half: Bool; var jpeg: Bool }
    struct Made: Equatable {
        var pixels: CGSize
        var bytes: Int
    }

    var options: Options { Options(half: half && canHalve, jpeg: jpeg) }
    /// Too small to halve sensibly.
    var canHalve: Bool { pixels.width >= 64 && pixels.height >= 64 }
    /// The extension Copy and Save write.
    var ext: String { jpeg || (!half && type.conforms(to: .jpeg)) ? "jpg" : "png" }

    /// What ImageIO reads of an image, off the main thread: its type, size,
    /// density and thumbnail (CR-7).
    struct Decoded: Sendable {
        let typeID: String
        let pixels: CGSize
        let dpi: Double
        let thumbnail: CGImage?

        nonisolated init?(_ imageSource: CGImageSource) {
            guard let typeID = CGImageSourceGetType(imageSource) as String?,
                  let props = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
                  var width = props[kCGImagePropertyPixelWidth] as? Int, var height = props[kCGImagePropertyPixelHeight] as? Int
            else { return nil }
            // Turned by its orientation, as it shows.
            if let orientation = props[kCGImagePropertyOrientation] as? Int, (5...8).contains(orientation) { swap(&width, &height) }
            self.typeID = typeID
            pixels = CGSize(width: width, height: height)
            dpi = (props[kCGImagePropertyDPIWidth] as? Double) ?? 72
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                            kCGImageSourceThumbnailMaxPixelSize: 600,
                                            kCGImageSourceCreateThumbnailWithTransform: true]
            thumbnail = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary)
        }
    }

    /// An image from bytes kept at `url`, or a file where it lies; nil when
    /// ImageIO can't read it. `screenshot`: nothing came with it but the image.
    static func make(_ imageSource: CGImageSource, url: URL, bytes: Int, screenshot hint: Bool, source: String?) -> ClipImage? {
        Decoded(imageSource).map { make($0, url: url, bytes: bytes, screenshot: hint, source: source) }
    }

    /// The image from what was decoded off the main thread.
    static func make(_ decoded: Decoded, url: URL, bytes: Int, screenshot hint: Bool, source: String?) -> ClipImage {
        let retina = decoded.dpi >= 140
        let thumb = decoded.thumbnail.map { NSImage(cgImage: $0, size: .zero) } ?? NSImage()
        let screenshot = hint && retina
        return ClipImage(url: url, type: UTType(decoded.typeID) ?? .png, pixels: decoded.pixels, bytes: bytes,
                         thumbnail: thumb, kind: screenshot ? "Screenshot" : "Image", source: screenshot ? nil : source,
                         retina: retina, half: screenshot, jpeg: false)
    }

    /// The bytes Copy and Save to Post write: the original when no option
    /// changes it (a PNG or JPEG as it came), else re-encoded. Off the main thread.
    nonisolated static func render(_ url: URL, type: UTType, pixels: CGSize, options: Options) -> (data: Data, pixels: CGSize)? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let keeps = !options.half && (options.jpeg ? type.conforms(to: .jpeg) : type.conforms(to: .png) || type.conforms(to: .jpeg))
        if keeps { return (data, pixels) }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let image: CGImage?
        if options.half {
            let longest = Int(max(pixels.width, pixels.height) / 2)
            let thumbOptions: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                 kCGImageSourceThumbnailMaxPixelSize: longest,
                                                 kCGImageSourceCreateThumbnailWithTransform: true]
            image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary)
        } else {
            image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        }
        guard let image else { return nil }
        let out = NSMutableData()
        let outType = (options.jpeg ? UTType.jpeg : UTType.png).identifier as CFString
        guard let destination = CGImageDestinationCreateWithData(out, outType, 1, nil) else { return nil }
        var properties: [CFString: Any] = [kCGImagePropertyDPIWidth: 72, kCGImagePropertyDPIHeight: 72]
        if options.jpeg { properties[kCGImageDestinationLossyCompressionQuality] = 0.85 }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return (out as Data, CGSize(width: image.width, height: image.height))
    }

    /// "1,600 × 900".
    static func dimensions(_ size: CGSize) -> String {
        "\(Int(size.width).formatted()) × \(Int(size.height).formatted())"
    }

    /// "240 KB", "1.2 MB".
    static func size(_ bytes: Int) -> String {
        bytes < 1024 * 1024 ? "\(max(1, bytes / 1024).formatted()) KB" : megabytes(bytes)
    }

    static func megabytes(_ bytes: Int) -> String {
        let mb = Double(bytes) / 1024 / 1024
        return mb >= 10 ? "\(Int(mb.rounded())) MB" : String(format: "%.1f MB", mb)
    }
}

/// Files copied in Finder, kept as their paths. An image file gets a
/// thumbnail and Save to Post, from the file where it lies.
struct ClipFiles {
    let urls: [URL]
    var image: ClipImage?

    /// The first file's name, and how many more.
    var name: String {
        let first = urls.first?.lastPathComponent ?? "A file"
        return urls.count > 1 ? "\(first) and \(urls.count - 1) more" : first
    }

    /// Moved or deleted since it was copied.
    var gone: Bool { urls.contains { !FileManager.default.fileExists(atPath: $0.path) } }
}

/// Where image copies' bytes are kept while they're listed: the app's own
/// caches folder, emptied at launch, since copies aren't kept across launches.
@MainActor
enum ClipImageStore {
    nonisolated static let folder: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        var name = "Clipboard Images"
        #if DEBUG
        // A test run (--store) keeps its own, beside the dogfooding copy's.
        if CommandLine.arguments.contains("--store") { name += " (test \(getpid()))" }
        #endif
        return caches.appending(path: Bundle.main.bundleIdentifier ?? "ca.space-command.SpaceCommand").appending(path: name)
    }()

    /// At launch: last run's images go.
    static func clear() {
        try? FileManager.default.removeItem(at: folder)
    }

    nonisolated static func keep(_ data: Data, ext: String) -> URL? {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: UUID().uuidString + "." + ext)
        return (try? data.write(to: url)) == nil ? nil : url
    }

    /// Every kept image not in `keeping` goes.
    static func prune(keeping: Set<URL>) {
        let names = Set(keeping.map(\.lastPathComponent))
        for url in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        where !names.contains(url.lastPathComponent) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// A short key for an image's bytes, so the same image copied again moves up.
    nonisolated static func key(_ data: Data) -> String {
        "image:" + SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    /// The pasteboard's image bytes as they came, with their type: read on
    /// the main thread, then turned into what's kept by `converted`, off it.
    static func rawImage(from pasteboard: NSPasteboard) -> (data: Data, type: UTType)? {
        if let png = pasteboard.data(forType: .png) { return (png, .png) }
        if let jpeg = pasteboard.data(forType: NSPasteboard.PasteboardType(UTType.jpeg.identifier)) { return (jpeg, .jpeg) }
        if let tiff = pasteboard.data(forType: .tiff) { return (tiff, .tiff) }
        if let heic = pasteboard.data(forType: NSPasteboard.PasteboardType(UTType.heic.identifier)) { return (heic, .heic) }
        return nil
    }

    /// The image as bytes and the type to keep them in: a PNG or JPEG as it
    /// came; TIFF or HEIC as PNG. A TIFF or HEIC so big its PNG couldn't
    /// come in under the limit comes back as it is, unconverted, so it reads
    /// as too large without decoding and encoding it first.
    nonisolated static func converted(_ data: Data, type: UTType) -> (data: Data, type: UTType)? {
        if type == .png || type == .jpeg { return (data, type) }
        // 200 MB: a 50-megapixel TIFF; a 6K screenshot is about 80 MB and fits.
        if data.count > ClipMedia.limit * 10 { return (data, .tiff) }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        let dpi = (props?[kCGImagePropertyDPIWidth] as? Double) ?? 72
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? (out as Data, .png) : nil
    }

    /// A copied image, made ready off the main thread: converted, hashed,
    /// kept in the caches folder and decoded (CR-7).
    enum Prepared: Sendable {
        case image(url: URL, bytes: Int, key: String, decoded: ClipImage.Decoded)
        case tooLarge(bytes: Int, key: String)
    }

    nonisolated static func prepare(_ data: Data, type: UTType) -> Prepared? {
        guard let (data, type) = converted(data, type: type) else { return nil }
        let key = key(data)
        guard data.count <= ClipMedia.limit else { return .tooLarge(bytes: data.count, key: key) }
        guard let url = keep(data, ext: type.preferredFilenameExtension ?? "png"),
              let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
              let decoded = ClipImage.Decoded(imageSource) else { return nil }
        return .image(url: url, bytes: data.count, key: key, decoded: decoded)
    }

    /// The pasteboard types that mean an image.
    static let imageTypes: [NSPasteboard.PasteboardType] = [.png, .tiff, NSPasteboard.PasteboardType(UTType.jpeg.identifier),
                                                            NSPasteboard.PasteboardType(UTType.heic.identifier)]
}

extension ClipboardController.Entry {
    /// An image or Finder files: no text, chips or Q&A; `key` finds the
    /// same copy again, so it moves up rather than listing twice.
    init(media: ClipMedia, key: String, date: Date = Date(), project: RootPath? = nil) {
        self.init(text: "", date: date, project: project)
        original = key
        self.media = media
    }
}
