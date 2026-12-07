import Cocoa

/// Installed by Lattice: Lattice installs the updates
let managedByLattice = Bundle.main.bundlePath.contains("/Lattice/Apps.noindex/")

enum Settings {
    private static let d = UserDefaults.standard
    private static func flag(_ key: String, _ fallback: Bool) -> Bool { d.object(forKey: key) as? Bool ?? fallback }

    static var keepInFront: Bool { get { flag("vordergrund", true) } set { d.set(newValue, forKey: "vordergrund") } }
    static var rememberChoice: Bool { get { flag("merken", true) } set { d.set(newValue, forKey: "merken") } }
    static var askWhere: Bool { get { flag("speicherortFragen", false) } set { d.set(newValue, forKey: "speicherortFragen") } }
    static var revealAfter: Bool { get { flag("imFinderZeigen", false) } set { d.set(newValue, forKey: "imFinderZeigen") } }
    static var trashOriginals: Bool { get { flag("originalPapierkorb", false) } set { d.set(newValue, forKey: "originalPapierkorb") } }
    static var checkUpdates: Bool { get { flag("updatesPruefen", true) } set { d.set(newValue, forKey: "updatesPruefen") } }

    static var windowLevel: NSWindow.Level { keepInFront ? .floating : .normal }

    /// The usual window gray, but fixed: macOS tints the system color with the wallpaper,
    /// so the window changed color slightly while being moved.
    static let windowBackground = NSColor(name: nil) { appearance in
        var c = NSColor.windowBackgroundColor
        appearance.performAsCurrentDrawingAppearance {
            c = NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? .windowBackgroundColor
        }
        return c
    }
}

// MARK: - Updates

/// Asks GitHub for the latest release and offers the DMG if it is newer.
enum Updater {
    static let latest = URL(string: "https://api.github.com/repos/zzuuuiii/Isomer/releases/latest")!
    static var current: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    private static var running = false
    private static let lastCheck = "letzteUpdatePruefung"

    /// Automatic: at most once a day, only speaks up if there is something new
    static func checkIfDue() {
        guard Settings.checkUpdates else { return }
        let last = UserDefaults.standard.double(forKey: lastCheck)
        guard Date().timeIntervalSince1970 - last > 86_400 else { return }
        check(manual: false)
    }

    static func check(manual: Bool) {
        guard !running else { return }
        running = true
        var req = URLRequest(url: latest, timeoutInterval: 15)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { data, response, _ in
            let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let ok = (response as? HTTPURLResponse)?.statusCode == 200
            let version = (json?["tag_name"] as? String).map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "vV")) }
            let assets = json?["assets"] as? [[String: Any]] ?? []
            let dmg = assets.first { ($0["name"] as? String)?.hasSuffix(".dmg") == true }?["browser_download_url"] as? String
            let page = json?["html_url"] as? String
            DispatchQueue.main.async {
                running = false
                // only a successful answer counts; offline at launch means: try again next time
                if ok { UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastCheck) }
                guard ok, let version else {
                    if manual { tell(L("Keine Verbindung zu GitHub", "Couldn’t reach GitHub"), L("Versuch es später noch einmal.", "Try again later.")) }
                    return
                }
                guard newer(version, than: current) else {
                    if manual { tell(L("Isomer ist aktuell", "Isomer is up to date"), L("Version \(current) ist die neueste.", "Version \(current) is the latest.")) }
                    return
                }
                offer(version, URL(string: dmg ?? page ?? "https://github.com/zzuuuiii/Isomer/releases/latest"))
            }
        }.resume()
    }

    /// "1.10" > "1.9"
    static func newer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    private static func tell(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    private static func offer(_ version: String, _ url: URL?) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = L("Isomer \(version) ist da", "Isomer \(version) is available")
        a.informativeText = L("Du hast Version \(current). Die neue Version wird geladen, danach Isomer.dmg öffnen und die App in „Programme“ ersetzen.",
                              "You have version \(current). The new version will download; then open Isomer.dmg and replace the app in Applications.")
        a.addButton(withTitle: L("Laden", "Download"))
        a.addButton(withTitle: L("Später", "Later"))
        if a.runModal() == .alertFirstButtonReturn, let url { NSWorkspace.shared.open(url) }
    }
}
