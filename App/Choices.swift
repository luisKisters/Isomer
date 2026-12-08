import Cocoa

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
    /// Sizes for images and videos, empty for the other kinds
    let sizes: [Item]
    /// Extension shared by all files, nil if they differ
    private let shared: String?
    var format: String
    var size = ""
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
        sizes = Choices.sizesFor(m)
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
    /// Target is a video file (mp4, mov, mkv, webm): size, reduce and sound apply
    private var videoOut: Bool { ["mp4", "mov", "mkv", "webm"].contains(format) }

    /// The Options button exists for images, videos and audio
    var hasOptions: Bool { [.image, .video, .audio, .media].contains(mode) }

    /// Each option changes the result only for some formats; the converter ignores the others
    var sizeApplies: Bool { mode == .image ? !isPDF : mode == .video && videoOut }
    var smallApplies: Bool {
        switch mode {
        case .image: !isPDF
        case .video: videoOut
        case .audio, .media: !["wav", "flac", "aiff"].contains(format)
        default: false
        }
    }
    var stripApplies: Bool { mode == .image && !isPDF }
    var muteApplies: Bool { mode == .video && videoOut }
    var optionsEnabled: Bool { sizeApplies || smallApplies || stripApplies || muteApplies }

    /// "Choose pages" needs the page field
    var needsPages: Bool { mode == .pdf && format == "pick" }

    /// Same format as the single input and nothing in Options: converting would change nothing
    private var nothingToChange: Bool {
        guard let shared, format == shared else { return false }
        return !(sizeApplies && !size.isEmpty) && !(smallApplies && small) && !(stripApplies && strip) && !(muteApplies && mute)
    }

    var canConvert: Bool {
        if needsPages { return !pages.trimmingCharacters(in: .whitespaces).isEmpty }
        return !nothingToChange
    }

    /// The action for the converter, with only the options that apply to the format
    var action: String {
        Choices.action(mode: mode, format: format, size: sizeApplies ? size : "", small: smallApplies && small,
                       strip: stripApplies && strip, mute: muteApplies && mute, pages: pages)
    }

    /// Remembers the format for the next file of this kind, as the Finder dialog does
    func remember() {
        guard mode != .merge, Settings.rememberChoice else { return }
        UserDefaults.standard.set(format, forKey: "letzte.\(mode.rawValue)")
    }

    // MARK: Shared with the Finder dialog

    /// The action string for the converter (Convert.swift parses it)
    static func action(mode: ConvertDialog.Mode, format m: String, size: String, small: Bool, strip: Bool, mute: Bool, pages: String) -> String {
        func flags(_ pairs: [(String, Bool)]) -> String { pairs.filter { $0.1 }.map { ";\($0.0)=1" }.joined() }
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

    private static func sizesFor(_ mode: ConvertDialog.Mode) -> [Item] {
        switch mode {
        case .image:
            return [Item(id: "", title: L("Original", "Original"), hint: ""), Item(id: "max3840", title: "4K", hint: ""),
                    Item(id: "max1920", title: "Full HD", hint: ""), Item(id: "scale50", title: L("Halb", "Half"), hint: "")]
        case .video:
            return [Item(id: "", title: L("Original", "Original"), hint: ""), Item(id: "1080", title: "1080p", hint: ""),
                    Item(id: "720", title: "720p", hint: ""), Item(id: "480", title: "480p", hint: "")]
        default:
            return []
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
                 item("txt", L("In Text umwandeln", "Convert to Text"), L("Nur der Text", "Only the words"))],
            ]
        case .document:
            return [[item("pdf", "PDF", L("Sieht überall gleich aus", "Looks the same everywhere")),
                     item("docx", "Word", L("Bearbeitbar", "Editable")),
                     item("odt", "OpenDocument", L("Für LibreOffice", "For LibreOffice")),
                     item("rtf", "RTF", L("Öffnet sich in jedem Editor", "Opens in any editor")),
                     item("txt", L("Text", "Plain Text"), L("Nur der Text", "Only the words")),
                     item("html", "HTML", L("Eine Webseite", "A web page"))].filter { $0.id != shared },
                    [item("epub", L("E-Book (EPUB)", "E-Book (EPUB)"), L("Für E-Book-Reader", "For e-book readers"))].filter { $0.id != shared }]
        case .merge:
            return [[item("merge", L("Zu einer PDF", "Merge into one PDF"),
                          L("Bilder und Seiten in einer Datei", "Pictures and pages in one file"))]]
        }
    }
}
