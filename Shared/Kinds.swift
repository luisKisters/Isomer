import Foundation

enum FileKind { case image, video, audio, pdf, document, other }

enum Kinds {
    static let image: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp", "avif",
                                     "jp2", "psd", "tga", "ico", "icns", "jxl", "exr", "jfif",
                                     "svg", "dng", "cr2", "cr3", "nef", "nrw", "arw", "raf", "orf", "rw2", "pef", "srw"]
    static let video: Set<String> = ["mov", "mp4", "m4v", "mkv", "avi", "webm", "wmv", "flv", "mpg", "mpeg", "3gp", "mts", "m2ts", "ogv",
                                     "mxf", "vob", "f4v", "asf", "divx"]
    static let audio: Set<String> = ["mp3", "m4a", "aac", "wav", "aif", "aiff", "flac", "ogg", "opus", "wma", "caf", "m4b", "amr",
                                     "aifc", "ac3", "eac3", "dts", "mka", "oga", "m4r"]
    static let document: Set<String> = Set(["docx", "doc", "rtf", "rtfd", "odt", "txt", "text", "html", "htm", "webarchive", "md", "markdown"]).union(book)
    /// E-books: chapters and a cover
    static let book: Set<String> = ["epub", "mobi", "azw", "azw3", "prc", "fb2"]

    static func kind(_ url: URL) -> FileKind {
        let e = url.pathExtension.lowercased()
        if e == "pdf" { return .pdf }
        if image.contains(e) { return .image }
        if video.contains(e) { return .video }
        if audio.contains(e) { return .audio }
        if document.contains(e) { return .document }
        return .other
    }

    /// Normalized extension (jpeg -> jpg, tif -> tiff, heif -> heic, aif -> aiff, htm -> html)
    static func norm(_ url: URL) -> String {
        let e = url.pathExtension.lowercased()
        switch e {
        case "jpeg", "jfif": return "jpg"
        case "tif": return "tiff"
        case "heif": return "heic"
        case "aif": return "aiff"
        case "htm": return "html"
        default: return e
        }
    }
}
