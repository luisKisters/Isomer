import Foundation

enum FileKind { case image, video, audio, pdf, document, archive, other }

enum Kinds {
    static let image: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp", "avif",
                                     "jp2", "psd", "tga", "ico", "icns", "jxl", "exr", "jfif",
                                     "svg", "dng", "cr2", "cr3", "nef", "nrw", "arw", "raf", "orf", "rw2", "pef", "srw"]
    static let video: Set<String> = ["mov", "mp4", "m4v", "mkv", "avi", "webm", "wmv", "flv", "mpg", "mpeg", "3gp", "mts", "m2ts", "ogv",
                                     "mxf", "vob", "f4v", "asf", "divx"]
    static let audio: Set<String> = ["mp3", "m4a", "aac", "wav", "aif", "aiff", "flac", "ogg", "opus", "wma", "caf", "m4b", "amr",
                                     "aifc", "ac3", "eac3", "dts", "mka", "oga", "m4r"]
    static let document: Set<String> = ["docx", "doc", "rtf", "rtfd", "odt", "txt", "text", "html", "htm", "webarchive", "md", "markdown", "epub"]
    /// Normalized archive formats (see `norm`)
    static let archive: Set<String> = ["zip", "tar", "tar.gz", "tar.bz2", "tar.xz", "7z"]

    static func kind(_ url: URL) -> FileKind {
        let e = url.pathExtension.lowercased()
        if e == "pdf" { return .pdf }
        if image.contains(e) { return .image }
        if video.contains(e) { return .video }
        if audio.contains(e) { return .audio }
        if document.contains(e) { return .document }
        if archive.contains(norm(url)) { return .archive }
        return .other
    }

    /// Normalized extension (jpeg -> jpg, tif -> tiff, heif -> heic, aif -> aiff, htm -> html, tgz -> tar.gz)
    static func norm(_ url: URL) -> String {
        let e = url.pathExtension.lowercased()
        switch e {
        case "jpeg", "jfif": return "jpg"
        case "tif": return "tiff"
        case "heif": return "heic"
        case "aif": return "aiff"
        case "htm": return "html"
        case "tgz": return "tar.gz"
        case "tbz", "tbz2": return "tar.bz2"
        case "txz": return "tar.xz"
        case "gz", "bz2", "xz":
            // only compressed tar archives, not a single compressed file like "notes.txt.gz"
            return url.deletingPathExtension().pathExtension.lowercased() == "tar" ? "tar.\(e)" : e
        default: return e
        }
    }

    /// File name without its extension; "Photos.tar.gz" -> "Photos"
    static func stem(_ url: URL) -> String {
        let b = url.deletingPathExtension()
        let double = ["gz", "bz2", "xz"].contains(url.pathExtension.lowercased()) && norm(url).hasPrefix("tar.")
        return double ? b.deletingPathExtension().lastPathComponent : b.lastPathComponent
    }
}
