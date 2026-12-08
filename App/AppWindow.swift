import Cocoa

// The app's own window when it is opened directly (double-click, Dock, "Open With").
// One window of 400 × 340 that never changes size. Its content is a step: drop area above, bar below.
// Start (drop files or Open…) → ready (format, Options, Convert) → converting → done, or failed.
// Files can be dropped anywhere in the window, except while something is being converted.

final class AppWindow: NSObject, NSWindowDelegate {
    /// Content size of every step; the window is not resizable
    static let size = NSSize(width: 400, height: 340)
    static let barHeight: CGFloat = 56

    enum Phase { case start, ready, working, done, failed }

    let window: NSWindow
    private(set) var phase = Phase.start
    private let stage = Stage()
    private var choices: Choices?
    private var refuseTimer: Timer?
    private var token = UUID()
    private var lastProgress: (Double?, Date)?

    /// Convert the files with the chosen action
    var onConvert: (Job) -> Void = { _ in }
    /// Stop button or window closed while converting
    var onStop: () -> Void = {}
    var onClose: () -> Void = {}

    override init() {
        window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        super.init()
        window.title = "Isomer"
        window.level = Settings.windowLevel
        window.backgroundColor = Settings.windowBackground
        // one surface: the title bar takes the window colour instead of its own lighter band
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = stage
        stage.accepts = { [weak self] files in self?.accepts(files) ?? false }
        stage.hovering = { [weak self] files in self?.hovering(files) }
        stage.leaving = { [weak self] in self?.leaving() }
        stage.refused = { [weak self] files in self?.flashRefused(files) }
        stage.dropped = { [weak self] files in self?.open(files) }
        // Escape stops a conversion, as the Stop button did before
        stage.cancel = { [weak self] in
            if self?.phase == .working { self?.onStop() }
        }
        window.initialFirstResponder = stage
        showStart(animated: false)
    }

    // MARK: Showing

    func show() {
        if !window.isVisible {
            // centered like the "Convert" window, slightly above the middle
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
            if let v = screen?.visibleFrame {
                let f = window.frame
                window.setFrameOrigin(NSPoint(x: v.midX - f.width / 2, y: v.minY + v.height * 0.62 - f.height / 2))
            }
        }
        front()
    }

    /// In front and active, also right after a drop from Finder (Finder is still the active app then)
    func front() {
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: Files in

    @objc func choose() {
        guard phase != .working else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: window) { [weak self] r in
            if r == .OK { self?.open(panel.urls) }
        }
    }

    private func accepts(_ files: [URL]) -> Bool {
        phase != .working && ConvertDialog.problem(files) == nil
    }

    /// New selection: the options for it, or the reason why the files can't be converted together
    func open(_ dropped: [URL]) {
        guard phase != .working, !dropped.isEmpty else { return }
        var files: [URL] = []
        for f in dropped where !files.contains(f) { files.append(f) }
        // more files while the options are showing: added to the selection if they fit together
        if phase == .ready, let old = choices?.files {
            let new = files.filter { !old.contains($0) }
            if new.isEmpty { front(); return }
            if ConvertDialog.problem(old + new) == nil { files = old + new }
        }
        guard let new = Choices(files: files) else {
            if phase != .start { reset() }
            flashRefused(files)
            front()
            return
        }
        choices = new
        showReady()
        front()
    }

    /// Something is dragged over the window: the start shows the name of the file(s)
    private func hovering(_ files: [URL]) {
        guard phase == .start, let start = stage.current as? StartStep else { return }
        start.show(.over(files.count == 1 ? files[0].lastPathComponent : L("\(files.count) Dateien", "\(files.count) files")))
    }

    /// The drag left the window
    private func leaving() {
        guard phase == .start, let start = stage.current as? StartStep else { return }
        refuseTimer?.invalidate()
        start.show(.idle)
    }

    /// Files that don't go together (or are folders): the start says why, for a moment
    private func flashRefused(_ files: [URL]) {
        guard phase == .start, let start = stage.current as? StartStep else { return }
        let reason = Self.reason(files)
        start.show(.refused(reason))
        NSAccessibility.post(element: window, notification: .announcementRequested,
                             userInfo: [.announcement: reason, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        refuseTimer?.invalidate()
        refuseTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: false) { [weak self] _ in
            (self?.stage.current as? StartStep)?.show(.idle)
        }
    }

    /// Short reason for files that can't be converted together
    private static func reason(_ files: [URL]) -> String {
        ConvertDialog.problem(files)?.title ?? L("Diese Dateien lassen sich nicht zusammen umwandeln", "These files can’t be converted together")
    }

    // MARK: Steps

    private func present(_ step: StepView, animated: Bool = true) {
        stage.show(step, animated: animated)
    }

    /// Back to "Drop files here"
    private func reset() {
        refuseTimer?.invalidate()
        showStart()
    }

    private func showStart(animated: Bool = true) {
        phase = .start
        choices = nil
        let start = StartStep()
        start.onOpen = { [weak self] in self?.choose() }
        present(start, animated: animated)
    }

    /// Options for the files in the window
    private func showReady() {
        guard let choices else { return reset() }
        phase = .ready
        let ready = ReadyStep(choices: choices)
        ready.onConvert = { [weak self] in self?.convert() }
        present(ready)
    }

    /// Starts the chosen conversion (also "Try again")
    private func convert() {
        guard let choices, phase == .ready || phase == .failed, choices.canConvert else { return }
        let job = { [weak self] (dir: URL?) in
            choices.remember()
            self?.onConvert(Job(action: choices.action, files: choices.files, inWindow: true, outputDir: dir))
        }
        guard Settings.askWhere else { return job(nil) }
        guard window.attachedSheet == nil else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = choices.files[0].deletingLastPathComponent()
        panel.prompt = L("Hier sichern", "Save Here")
        panel.message = L("Wohin sollen die neuen Dateien?", "Where should the new files go?")
        panel.beginSheetModal(for: window) { r in
            guard r == .OK, let dir = panel.url else { return }
            job(dir)
        }
    }

    // MARK: Converting

    /// Job queued from this window. The converting step appears after a moment, so quick jobs go straight to the result.
    func started(_ job: Job) {
        phase = .working
        stage.current?.freeze()
        lastProgress = nil
        let t = UUID()
        token = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, self.token == t, self.phase == .working, let choices = self.choices else { return }
            let step = ConvertingStep(choices: choices)
            step.onStop = { [weak self] in self?.onStop() }
            if let (value, since) = self.lastProgress { step.update(value, started: since) }
            self.present(step)
        }
    }

    func progress(_ value: Double?, started: Date) {
        lastProgress = (value, started)
        (stage.current as? ConvertingStep)?.update(value, started: started)
    }

    /// Job ended: the result, the reason it failed, or back to the options after Stop
    func finished(_ job: Job, outputs: [URL], message: String?, isError: Bool, cancelled: Bool) {
        token = UUID()
        if cancelled { return showReady() }
        let made = outputs.filter { FileManager.default.fileExists(atPath: $0.path) }
        if let message {
            phase = .failed
            let name = choices?.name ?? ""
            let multi = choices?.multi ?? false
            // the converter puts "sunset.jpg: " before the reason; for one file the title already names it
            var reason = message
            if !multi, let files = choices?.files, files.count == 1, reason.hasPrefix(files[0].lastPathComponent + ": ") {
                reason = String(reason.dropFirst(files[0].lastPathComponent.count + 2))
                reason = reason.prefix(1).uppercased() + reason.dropFirst()
            }
            let failed = FailedStep(
                files: choices?.files ?? job.files,
                title: isError
                    ? L("\(name) \(multi ? "konnten" : "konnte") nicht umgewandelt werden", "Couldn’t convert \(name)")
                    : L("Nichts zu tun", "Nothing to do"),
                reason: reason,
                isError: isError)
            failed.onOther = { [weak self] in self?.showReady() }
            failed.onRetry = { [weak self] in self?.convert() }
            present(failed)
            front()
            return
        }
        guard !made.isEmpty else { return reset() }
        phase = .done
        let done = DoneStep(outputs: made, originals: choices?.files.count ?? 1, folder: job.outputDir)
        done.onAgain = { [weak self] in self?.reset() }
        done.onReveal = { NSWorkspace.shared.activateFileViewerSelecting(made) }
        present(done)
        front()
    }

    // MARK: Window

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if phase == .working { onStop() }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}

// MARK: - Drop target

/// The whole content takes drops. It shows one step at a time, the old one fades out while the new one fades in.
/// While files are dragged over it, a 1 pt accent line goes around the drop area.
final class Stage: NSView {
    var accepts: ([URL]) -> Bool = { _ in false }
    var hovering: ([URL]) -> Void = { _ in }
    var leaving: () -> Void = {}
    var refused: ([URL]) -> Void = { _ in }
    var dropped: ([URL]) -> Void = { _ in }
    /// Escape
    var cancel: () -> Void = {}
    private(set) var current: StepView?
    private let highlight = Highlight()

    init() {
        super.init(frame: NSRect(origin: .zero, size: AppWindow.size))
        registerForDraggedTypes([.fileURL])
        highlight.translatesAutoresizingMaskIntoConstraints = false
        addSubview(highlight)
        NSLayoutConstraint.activate([
            highlight.topAnchor.constraint(equalTo: topAnchor),
            highlight.leadingAnchor.constraint(equalTo: leadingAnchor),
            highlight.trailingAnchor.constraint(equalTo: trailingAnchor),
            highlight.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -AppWindow.barHeight),   // AppKit: negative lifts it
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }

    override func cancelOperation(_ sender: Any?) { cancel() }

    /// Shows `step`; with `animated`, it crossfades (0.16 s) with the step before it
    func show(_ step: StepView, animated: Bool) {
        let old = current
        current = step
        old?.retire()
        step.translatesAutoresizingMaskIntoConstraints = false
        addSubview(step, positioned: .below, relativeTo: highlight)
        NSLayoutConstraint.activate([
            step.topAnchor.constraint(equalTo: topAnchor),
            step.leadingAnchor.constraint(equalTo: leadingAnchor),
            step.trailingAnchor.constraint(equalTo: trailingAnchor),
            step.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        guard animated, let old else {
            old?.removeFromSuperview()
            step.alphaValue = 1
            return
        }
        step.alphaValue = 0
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            old.animator().alphaValue = 0
            step.animator().alphaValue = 1
        }, completionHandler: {
            old.removeFromSuperview()
        })
    }

    private func urls(_ info: NSDraggingInfo) -> [URL] {
        (info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let files = urls(sender)
        guard !files.isEmpty else { return [] }
        if accepts(files) {
            highlight.isOn = true
            hovering(files)
            return .copy
        }
        refused(files)
        return []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        highlight.isOn = false
        leaving()
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { highlight.isOn }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        highlight.isOn = false
        let files = urls(sender)
        guard accepts(files) else { return false }
        // after the drag session has ended, so Finder isn't kept waiting
        DispatchQueue.main.async { [weak self] in self?.dropped(files) }
        return true
    }
}

/// 1 pt accent line around the drop area (inside its edges), shown while files are dragged over the window
final class Highlight: NSView {
    var isOn = false { didSet { needsDisplay = true } }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard isOn else { return }
        NSColor.controlAccentColor.setStroke()
        let path = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        path.lineWidth = 1
        path.stroke()
    }
}
