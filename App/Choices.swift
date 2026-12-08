import Cocoa
import AVFoundation
import ImageIO

// What the app window offers for the files in it: target formats (grouped, with hints), size and checkboxes,
// and the action string for the converter. The Finder dialog (Dialog.swift) keeps its own pop-up lists;
// both build their action strings with `Choices.action`, so they speak to the converter the same way.

final class Choices {
    /// One menu row: a target format, or a size (no hint)
    struct Item {
        let id: String
        let title: String
        let hint: String
    }

    let files: [URL]
    let mode: ConvertDialog.Mode
    /// Target formats in groups; the menu draws a separator between groups
    let groups: [[Item]]
    /// Pixel size of a single image or video (width, height), nil until known or for several files
    private(set) var pixels: (Int, Int)?
    /// Extension shared by all files, nil if they differ
    private let shared: String?
    var format: String
    var size = ""
    /// best, high (default), medium, small
    var quality = "high"
    var small = false
    var strip = false
    var mute = false
    var pages = ""

    /// nil if the files can't be converted together (see `ConvertDialog.problem`)
    init?(files urls: [URL]) {
        guard !urls.isEmpty, ConvertDialog.problem(urls) == nil,
              let m = ConvertDialog.mode(for: Set(urls.map(Kinds.kind))) else { return nil }
        let sorted = urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        let exts = Set(sorted.map(Kinds.norm))
        let shared = exts.count == 1 ? exts.first : nil
        let groups = Choices.groupsFor(m, multi: sorted.count > 1, shared: shared).filter { !$0.isEmpty }
        let ids = groups.flatMap { $0 }.map(\.id)
        // the format used last time for this kind of file, as in the Finder dialog
        let saved = m == .merge || !Settings.rememberChoice ? nil : UserDefaults.standard.string(forKey: "letzte.\(m.rawValue)")
        files = sorted
        mode = m
        self.shared = shared
        self.groups = groups
        if sorted.count == 1, m == .image { pixels = Choices.imagePixels(sorted[0]) }
        format = [saved, Choices.fallbackFor(m, shared, svg: exts.contains("svg"))].compactMap { $0 }.first { ids.contains($0) } ?? ids.first ?? ""
    }

    // MARK: Names

    var multi: Bool { files.count > 1 }

    /// "Sunset.jpg", or "3 images" for several files
    var name: String { multi ? "\(files.count) \(noun)" : files[0].lastPathComponent }

    /// File name without the extension
    var baseName: String { files[0].deletingPathExtension().lastPathComponent }

    var noun: String {
        switch mode {
        case .image: L("Bilder", "images")
        case .video: L("Videos", "videos")
        case .audio: L("Audiodateien", "audio files")
        case .pdf: "PDFs"
        case .document: L("Dokumente", "documents")
        case .media, .merge: L("Dateien", "files")
        }
    }

    var formatItem: Item? { groups.flatMap { $0 }.first { $0.id == format } }

    /// Extension of the result, for "→ Sunset.webp"
    var resultExt: String {
        switch format {
        case "compress", "compress2", "split", "halves", "pick", "merge": "pdf"
        default: format
        }
    }

    /// Title of the Convert button: "Convert", "Convert 3"
    var convertTitle: String {
        multi && format != "merge" ? L("\(files.count) umwandeln", "Convert \(files.count)") : L("Umwandeln", "Convert")
    }

    // MARK: Options

    /// Image targets without image options: PDF, and an animated GIF made into a video
    private var isPDF: Bool { format == "pdf" || format == "merge" || format == "mp4" }
    /// Target is a video file (mp4, mov, mkv, webm): resolution, quality and sound apply
    private var videoOut: Bool { ["mp4", "mov", "mkv", "webm"].contains(format) }
    private var lossyAudio: Bool { ["mp3", "m4a", "opus"].contains(format) }

    /// The Options button exists for images, videos and audio (dimmed when nothing applies to the format)
    var hasOptions: Bool { [.image, .video, .audio, .media].contains(mode) }

    /// Each option shows only where it changes the result
    var sizeApplies: Bool { mode == .image ? !isPDF : mode == .video && videoOut }
    var qualityApplies: Bool {
        switch mode {
        case .image: ["jpg", "heic", "webp", "avif"].contains(format)
        case .video: videoOut || lossyAudio
        case .audio, .media: lossyAudio
        default: false
        }
    }
    /// "Fewer colours": PNG only
    var smallApplies: Bool { mode == .image && format == "png" }
    var stripApplies: Bool { mode == .image && !isPDF && format != "gif" }
    var muteApplies: Bool { mode == .video && videoOut }
    var optionsEnabled: Bool { sizeApplies || qualityApplies || smallApplies || stripApplies || muteApplies }

    /// Resolutions smaller than the file (never larger), each with the pixel size it gives when that is known
    var sizes: [Item] {
        guard sizeApplies else { return [] }
        let known = pixels
        func dims(long n: Int) -> String {
            guard let (w, h) = known else { return "" }
            return w >= h ? "\(n) × \(Int((Double(h) * Double(n) / Double(w)).rounded()))" : "\(Int((Double(w) * Double(n) / Double(h)).rounded())) × \(n)"
        }
        func dims(short n: Int) -> String {
            guard let (w, h) = known else { return "" }
            let even = { (x: Double) in Int((x / 2).rounded()) * 2 }
            return w >= h ? "\(even(Double(w) * Double(n) / Double(h))) × \(n)" : "\(n) × \(even(Double(h) * Double(n) / Double(w)))"
        }
        var list = [Item(id: "", title: L("Original", "Original"), hint: known.map { "\($0.0) × \($0.1)" } ?? "")]
        if mode == .image {
            let long = known.map { max($0.0, $0.1) }
            for (id, title, n) in [("max3840", "4K", 3840), ("max2560", "2K", 2560), ("max1920", "Full HD", 1920), ("max1280", "HD", 1280), ("max640", L("Klein", "Small"), 640)]
            where long == nil || long! > n {
                list.append(Item(id: id, title: title, hint: dims(long: n)))
            }
            if let (w, h) = known {
                list.append(Item(id: "scale50", title: L("Halb", "Half"), hint: "\(w / 2) × \(h / 2)"))
                list.append(Item(id: "scale25", title: L("Ein Viertel", "Quarter"), hint: "\(w / 4) × \(h / 4)"))
            } else {
                list += [Item(id: "scale50", title: L("Halb", "Half"), hint: ""), Item(id: "scale25", title: L("Ein Viertel", "Quarter"), hint: "")]
            }
        } else {
            let short = known.map { min($0.0, $0.1) }
            for (id, title) in [("2160", "4K"), ("1440", "1440p"), ("1080", "1080p"), ("720", "720p"), ("480", "480p"), ("360", "360p")]
            where short == nil || short! > Int(id)! {
                list.append(Item(id: id, title: title, hint: dims(short: Int(id)!)))
            }
        }
        return list
    }

    /// Quality steps; audio names the bit rate
    var qualities: [Item] {
        guard qualityApplies else { return [] }
        let names = [("best", L("Beste", "Best")), ("high", L("Hoch", "High")), ("medium", L("Mittel", "Medium")), ("small", L("Klein", "Small"))]
        let audio = mode == .audio || mode == .media || lossyAudio
        return names.map { id, title in
            guard audio, let rate = Choices.bitrate(format, id) else { return Item(id: id, title: title, hint: "") }
            return Item(id: id, title: title, hint: "\(rate) kbps")
        }
    }

    /// Bit rate of a quality step for a sound format (the converter uses the same table)
    static func bitrate(_ format: String, _ quality: String) -> Int? {
        let table: [String: [String: Int]] = ["mp3": ["best": 320, "high": 256, "medium": 160, "small": 96],
                                              "m4a": ["best": 320, "high": 256, "medium": 160, "small": 96],
                                              "opus": ["best": 256, "high": 160, "medium": 96, "small": 64]]
        return table[format]?[quality]
    }

    /// Video size, read in the background; `done` runs on the main thread once it is known
    func loadPixels(_ done: @escaping () -> Void) {
        guard pixels == nil, files.count == 1, mode == .video else { return }
        let url = files[0]
        Task { @MainActor [weak self] in
            guard let track = try? await AVURLAsset(url: url).loadTracks(withMediaType: .video).first,
                  let (natural, transform) = try? await track.load(.naturalSize, .preferredTransform) else { return }
            let r = CGRect(origin: .zero, size: natural).applying(transform)
            self?.pixels = (Int(abs(r.width).rounded()), Int(abs(r.height).rounded()))
            done()
        }
    }

    /// Width and height as shown (EXIF orientation applied)
    private static func imagePixels(_ url: URL) -> (Int, Int)? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let turned = ((p[kCGImagePropertyOrientation] as? Int) ?? 1) >= 5
        return turned ? (h, w) : (w, h)
    }

    /// "Choose pages" needs the page field
    var needsPages: Bool { mode == .pdf && format == "pick" }

    /// Same format as the single input and nothing in Options: converting would change nothing
    private var nothingToChange: Bool {
        guard let shared, format == shared else { return false }
        return !(sizeApplies && !size.isEmpty) && !(qualityApplies && quality != "high") && !(smallApplies && small)
            && !(stripApplies && strip) && !(muteApplies && mute)
    }

    var canConvert: Bool {
        if needsPages { return !pages.trimmingCharacters(in: .whitespaces).isEmpty }
        return !nothingToChange
    }

    /// The action for the converter, with only the options that apply to the format
    var action: String {
        Choices.action(mode: mode, format: format, size: sizeApplies ? size : "", quality: qualityApplies && quality != "high" ? quality : "",
                       small: smallApplies && small, strip: stripApplies && strip, mute: muteApplies && mute, pages: pages)
    }

    /// Remembers the format for the next file of this kind, as the Finder dialog does
    func remember() {
        guard mode != .merge, Settings.rememberChoice else { return }
        UserDefaults.standard.set(format, forKey: "letzte.\(mode.rawValue)")
    }

    // MARK: Shared with the Finder dialog

    /// The action string for the converter (Convert.swift parses it)
    static func action(mode: ConvertDialog.Mode, format m: String, size: String, quality: String = "", small: Bool, strip: Bool, mute: Bool, pages: String) -> String {
        func flags(_ pairs: [(String, Bool)]) -> String {
            pairs.filter { $0.1 }.map { ";\($0.0)=1" }.joined() + (quality.isEmpty ? "" : ";q=\(quality)")
        }
        switch mode {
        case .image:
            if m == "merge" { return "any.merge" }
            if m == "pdf" { return "img.pdf" }
            if m == "mp4" { return "img.mp4" }
            return "img.custom:fmt=\(m);size=\(size)" + flags([("small", small), ("strip", strip)])
        case .video:
            return "vid.custom:fmt=\(m);size=\(size)" + flags([("small", small), ("mute", mute)])
        case .audio, .media:
            return "aud.custom:fmt=\(m)" + flags([("small", small)])
        case .pdf:
            if m == "merge" { return "any.merge" }
            if m == "pick" { return "pdf.pick:" + pages }
            return "pdf.\(m)"
        case .document: return "doc.\(m)"
        case .merge: return "any.merge"
        }
    }

    /// "JPEG image · 2.4 MB" for one file, "JPG, PNG · 9.4 MB" for several
    static func describe(_ files: [URL]) -> String {
        let bytes = files.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        let kind: String
        if files.count == 1 {
            kind = (try? files[0].resourceValues(forKeys: [.contentTypeKey]).contentType)?.localizedDescription
                ?? Kinds.norm(files[0]).uppercased()
        } else {
            var seen: [String] = []
            for f in files {
                let e = Kinds.norm(f).uppercased()
                if !seen.contains(e) { seen.append(e) }
            }
            kind = seen.count > 4 ? seen.prefix(3).joined(separator: ", ") + " …" : seen.joined(separator: ", ")
        }
        return kind + " · " + size
    }

    /// "about 2 s left" once there is an estimate (same rule as the progress panel), nil before
    static func timeLeft(_ progress: Double, since start: Date) -> String? {
        let elapsed = Date().timeIntervalSince(start)
        guard progress > 0.03, elapsed > 3 else { return nil }
        let seconds = elapsed * (1 - progress) / progress
        if seconds < 60 {
            let n = max(1, Int(seconds.rounded()))
            return L("noch etwa \(n) s", "about \(n) s left")
        }
        let minutes = Int((seconds / 60).rounded())
        return L("noch etwa \(minutes) Min.", "about \(minutes) min left")
    }

    // MARK: Lists

    private static func fallbackFor(_ mode: ConvertDialog.Mode, _ shared: String?, svg: Bool) -> String {
        switch mode {
        case .image: shared == "jpg" || svg ? "png" : "jpg"
        case .video: shared == "mp4" ? "mov" : "mp4"
        case .audio: shared == "mp3" ? "m4a" : "mp3"
        case .media: "mp3"
        case .pdf: "compress"
        case .document: "pdf"
        case .merge: "merge"
        }
    }

    /// Target formats per kind, with the hints of the design. A document isn't offered in its own format.
    private static func groupsFor(_ mode: ConvertDialog.Mode, multi: Bool, shared: String?) -> [[Item]] {
        func item(_ id: String, _ title: String, _ hint: String) -> Item { Item(id: id, title: title, hint: hint) }
        let mp4 = item("mp4", "MP4", L("Läuft überall", "Plays everywhere"))
        let mov = item("mov", "MOV", L("Für Apple-Apps", "For Apple apps"))
        let mkv = item("mkv", "MKV", L("Behält alle Spuren", "Keeps every track"))
        let webm = item("webm", "WebM", L("Für das Web", "For the web"))
        let gif = item("gif", "GIF", L("Kurze Schleife ohne Ton", "A short loop, no sound"))
        let mp3 = item("mp3", "MP3", L("Läuft überall", "Plays everywhere"))
        let m4a = item("m4a", "M4A", L("Kleiner bei gleicher Qualität", "Smaller at the same quality"))
        let wav = item("wav", "WAV", L("Unkomprimiert", "Uncompressed"))
        let flac = item("flac", "FLAC", L("Verlustfrei, kleiner als WAV", "Lossless, smaller than WAV"))
        let aiff = item("aiff", "AIFF", L("Unkomprimiert, für Apple-Apps", "Uncompressed, for Apple apps"))
        let opus = item("opus", "Opus", L("Am kleinsten", "The smallest"))

        switch mode {
        case .image:
            var groups: [[Item]] = [[
                item("jpg", "JPEG", L("Klein, öffnet überall", "Small, opens everywhere")),
                item("png", "PNG", L("Verlustfrei, behält Transparenz", "Lossless, keeps transparency")),
                item("heic", "HEIC", L("Am kleinsten, für Apple-Geräte", "Smallest, for Apple devices")),
                item("webp", "WebP", L("Klein, für das Web", "Small, for the web")),
                item("avif", "AVIF", L("Kleiner als WebP", "Smaller than WebP")),
                item("tiff", "TIFF", L("Verlustfrei, für den Druck", "Lossless, for print")),
                item("gif", "GIF", L("Höchstens 256 Farben", "256 colours at most")),
            ]]
            if multi {
                groups.append([item("pdf", L("PDF je Bild", "PDF per image"), L("Jedes Bild wird eine PDF", "Each image becomes a PDF")),
                               item("merge", L("Eine PDF", "PDF, all in one"), L("Alle Bilder in einer Datei", "All images in one file"))])
            } else {
                groups.append([item("pdf", "PDF", L("Eine Seite pro Bild", "One page per image"))])
            }
            // animated GIFs are usually wanted as a video
            if shared == "gif" { groups[groups.count - 1].append(item("mp4", L("Video (MP4)", "Video (MP4)"), L("Kleiner als GIF, läuft überall", "Smaller than GIF, plays everywhere"))) }
            return groups
        case .video:
            return [[mp4, mov, mkv, webm, gif], [mp3, m4a, wav, flac, aiff, opus]]
        case .audio, .media:
            return [[mp3, m4a, wav, flac, aiff, opus]]
        case .pdf:
            var choosing = [item("split", L("Seiten einzeln speichern", "Save pages separately"), L("Eine PDF pro Seite", "One PDF per page")),
                            item("halves", L("In zwei Hälften teilen", "Split into two halves"), L("Zwei PDFs", "Two PDFs")),
                            item("pick", L("Seiten auswählen", "Choose pages"), L("Nur einige Seiten behalten", "Keep only some pages"))]
            if multi { choosing.append(item("merge", L("Zusammenfügen", "Merge"), L("Alle in einer PDF", "All in one PDF"))) }
            return [
                [item("compress", L("Verkleinern", "Make smaller"), L("Gleiche Seiten, leichtere Bilder", "Same pages, lighter images")),
                 item("compress2", L("Stark verkleinern", "Make much smaller"), L("Für E-Mail", "For e-mail"))],
                choosing,
                [item("jpg", L("In JPEG umwandeln", "Convert to JPEG"), L("Ein Bild pro Seite", "One image per page")),
                 item("png", L("In PNG umwandeln", "Convert to PNG"), L("Ein Bild pro Seite", "One image per page")),
                 item("docx", L("In Word umwandeln", "Convert to Word"), L("Text und Bilder, bearbeitbar", "Text and pictures, editable")),
                 item("epub", L("In E-Book umwandeln", "Convert to e-book"), L("EPUB, Text passt sich dem Bildschirm an", "EPUB, text fits the screen")),
                 item("txt", L("In Text umwandeln", "Convert to Text"), L("Nur der Text", "Only the words"))],
            ]
        case .document:
            return [[item("pdf", "PDF", L("Sieht überall gleich aus", "Looks the same everywhere")),
                     item("docx", "Word", L("Bearbeitbar", "Editable")),
                     item("odt", "OpenDocument", L("Für LibreOffice", "For LibreOffice")),
                     item("rtf", "RTF", L("Öffnet sich in jedem Editor", "Opens in any editor")),
                     item("txt", L("Text", "Plain Text"), L("Nur der Text", "Only the words")),
                     item("html", "HTML", L("Eine Webseite", "A web page"))].filter { $0.id != shared },
                    [item("epub", L("E-Book (EPUB)", "E-Book (EPUB)"), L("Für Apple Books, Kobo, Tolino", "For Apple Books, Kobo, Tolino")),
                     item("mobi", "Kindle (MOBI)", L("Für Kindle per USB", "For Kindle over USB")),
                     item("fb2", "FictionBook (FB2)", L("Für FB2-Reader", "For FB2 readers"))].filter { $0.id != shared }]
        case .merge:
            return [[item("merge", L("Zu einer PDF", "Merge into one PDF"),
                          L("Bilder und Seiten in einer Datei", "Pictures and pages in one file"))]]
        }
    }
}
