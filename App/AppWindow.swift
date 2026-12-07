import Cocoa
import SwiftUI

final class AppWindow: NSObject, NSWindowDelegate {
    enum Page { case empty, options, working, done }

    static let width: CGFloat = 400

    let window: NSWindow
    private(set) var page = Page.empty
    private let stage = Stage()
    private var current: NSView?
    private var dialog: ConvertDialog?
    private var progressPage: ProgressPage?
    private let emptyModel = DropModel()
    private lazy var emptyView: NSView = {
        let v = NSHostingView(rootView: EmptyState(model: emptyModel, choose: { [weak self] in self?.choose() }))
        v.frame.size = NSSize(width: Self.width, height: 190)
        return v
    }()
    private var refuseTimer: Timer?
    private var token = UUID()
    private var lastProgress: (Double?, Date)?

    var onConvert: (Job) -> Void = { _ in }
    var onStop: () -> Void = {}
    var onClose: () -> Void = {}

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 190),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        super.init()
        window.title = "Isomer"
        window.level = Settings.windowLevel
        window.backgroundColor = Settings.windowBackground
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = stage
        stage.accepts = { [weak self] files in self?.accepts(files) ?? false }
        stage.refused = { [weak self] files in self?.flashRefused(files) }
        stage.dropped = { [weak self] files in self?.open(files) }
        go(to: emptyView, .empty, animated: false)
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

    /// Swaps the page: old one fades out, new one fades in, the window grows or shrinks with its top edge in place
    private func go(to view: NSView, _ newPage: Page, animated: Bool = true) {
        page = newPage
        guard view !== current else { return }
        let size = view === emptyView ? view.frame.size : fitting(view)
        let old = current
        current = view
        view.translatesAutoresizingMaskIntoConstraints = true
        view.autoresizingMask = [.minYMargin]
        view.frame = NSRect(x: 0, y: stage.bounds.height - size.height, width: Self.width, height: size.height)
        view.alphaValue = animated ? 0 : 1
        stage.addSubview(view, positioned: .below, relativeTo: stage.highlight)

        var f = window.frame
        let content = window.frameRect(forContentRect: NSRect(origin: .zero, size: NSSize(width: Self.width, height: size.height)))
        f.origin.y += f.height - content.height
        f.size = content.size

        guard animated, window.isVisible else {
            old?.removeFromSuperview()
            window.setFrame(f, display: true)
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            old?.animator().alphaValue = 0
            view.animator().alphaValue = 1
            window.animator().setFrame(f, display: true)
        }, completionHandler: { [weak self] in
            if self?.current !== old { old?.removeFromSuperview() }
        })
    }

    private func fitting(_ view: NSView) -> NSSize {
        view.layoutSubtreeIfNeeded()
        return NSSize(width: Self.width, height: ceil(view.fittingSize.height))
    }

    /// Options got taller or shorter (page field for "Choose pages")
    private func refit() {
        guard let view = current, page == .options else { return }
        let size = fitting(view)
        var f = window.frame
        let content = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        f.origin.y += f.height - content.height
        f.size = content.size
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            window.animator().setFrame(f, display: true)
        }
    }

    // MARK: Files in

    @objc func choose() {
        guard page != .working else { return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: window) { [weak self] r in
            if r == .OK { self?.open(panel.urls) }
        }
    }

    private func accepts(_ files: [URL]) -> Bool {
        page != .working && ConvertDialog.problem(files) == nil
    }

    /// New selection: options for it, or a short hint if the files can't be converted together
    func open(_ dropped: [URL]) {
        guard page != .working, !dropped.isEmpty else { return }
        var files: [URL] = []
        for f in dropped where !files.contains(f) { files.append(f) }
        // more files while the options are showing: added to the selection if they fit together
        if page == .options, let d = dialog {
            let new = files.filter { !d.files.contains($0) }
            if new.isEmpty { front(); return }
            if ConvertDialog.problem(d.files + new) == nil { files = d.files + new }
        }
        if ConvertDialog.problem(files) != nil {
            if page != .empty { reset() }
            flashRefused(files)
            front()
            return
        }
        dialog?.discard()
        var made: ConvertDialog?
        guard let d = ConvertDialog(files: files, in: window, done: { [weak self] action in
            guard let self, self.dialog === made else { return }
            if let action {
                self.onConvert(Job(action: action, files: files, inWindow: true, outputDir: made?.outputDir))
            } else {
                self.reset()
            }
        }) else { return }
        made = d
        dialog = d
        d.onResize = { [weak self] in self?.refit() }
        d.prepare()
        go(to: d.view, .options)
        front()
        d.focus()
    }

    func reset() {
        dialog?.discard()
        dialog = nil
        progressPage = nil
        go(to: emptyView, .empty)
    }

    private func flashRefused(_ files: [URL]) {
        guard page == .empty, let problem = ConvertDialog.problem(files) else { return }
        emptyModel.refused = problem.title
        NSAccessibility.post(element: window, notification: .announcementRequested,
                             userInfo: [.announcement: problem.title, .priority: NSAccessibilityPriorityLevel.high.rawValue])
        refuseTimer?.invalidate()
        refuseTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: false) { [weak self] _ in self?.emptyModel.refused = nil }
    }

    // MARK: Converting

    /// Progress appears only if converting takes a moment, so quick jobs go straight to the result
    func started(_ job: Job, title: String) {
        page = .working
        lastProgress = nil
        let t = UUID()
        token = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, self.token == t, self.page == .working else { return }
            let p = ProgressPage(files: job.files, title: title)
            p.onStop = { [weak self] in self?.onStop() }
            self.progressPage = p
            if let (value, started) = self.lastProgress { p.update(value, started: started) }
            self.go(to: p, .working)
        }
    }

    func progress(_ value: Double?, started: Date) {
        lastProgress = (value, started)
        progressPage?.update(value, started: started)
    }

    /// Job ended: result page, or back to the options with the reason
    func finished(_ job: Job, outputs: [URL], message: String?, isError: Bool, cancelled: Bool) {
        token = UUID()
        progressPage = nil
        let made = outputs.filter { FileManager.default.fileExists(atPath: $0.path) }
        if cancelled || message != nil {
            reopen(job.files)
            if let message {
                let a = NSAlert()
                a.alertStyle = isError ? .warning : .informational
                a.messageText = isError ? L("Umwandeln hat nicht geklappt", "Couldn’t convert") : L("Nichts zu tun", "Nothing to do")
                a.informativeText = message
                a.beginSheetModal(for: window)
            }
            return
        }
        guard !made.isEmpty else { reset(); return }
        let done = DonePage(outputs: made)
        done.onReveal = { NSWorkspace.shared.activateFileViewerSelecting(made) }
        done.onDone = { [weak self] in self?.reset() }
        go(to: done, .done)
        front()
    }

    private func reopen(_ files: [URL]) {
        page = .empty
        open(files)
    }

    // MARK: Window

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if page == .working { onStop() }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        dialog?.discard()
        onClose()
    }
}

// MARK: - Drop target

/// Whole window accepts drops; while dragging, an accent outline like Finder's drop highlight
final class Stage: NSView {
    var accepts: ([URL]) -> Bool = { _ in false }
    var refused: ([URL]) -> Void = { _ in }
    var dropped: ([URL]) -> Void = { _ in }
    let highlight = Highlight()

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
        highlight.frame = bounds
        highlight.autoresizingMask = [.width, .height]
        addSubview(highlight)
    }

    convenience init() { self.init(frame: NSRect(x: 0, y: 0, width: AppWindow.width, height: 190)) }

    required init?(coder: NSCoder) { fatalError() }

    private func urls(_ info: NSDraggingInfo) -> [URL] {
        (info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let files = urls(sender)
        guard !files.isEmpty else { return [] }
        if accepts(files) {
            highlight.isOn = true
            return .copy
        }
        refused(files)
        return []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { highlight.isOn = false }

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

final class Highlight: NSView {
    var isOn = false { didSet { needsDisplay = true } }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        guard isOn else { return }
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 5), xRadius: 10, yRadius: 10)
        path.lineWidth = 3
        NSColor.controlAccentColor.setStroke()
        path.stroke()
    }
}

// MARK: - Pages

final class DropModel: ObservableObject {
    /// Why the dragged files can't be converted, shown instead of "Drop Files Here" for a moment
    @Published var refused: String?
}

private struct EmptyState: View {
    @ObservedObject var model: DropModel
    let choose: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: model.refused != nil ? "nosign" : "arrow.down.document")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.tertiary)
                .frame(height: 36)
            Text(model.refused ?? L("Dateien hier ablegen", "Drop Files Here"))
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
                .padding(.top, 10)
            Button(L("Öffnen …", "Open…"), action: choose)
                .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Same layout as the options: file at the top, then the bar, "Stop" at the bottom right
final class ProgressPage: NSStackView {
    var onStop: () -> Void = {}
    private let header: FileHeader
    private let bar = NSProgressIndicator()

    init(files: [URL], title: String) {
        header = FileHeader(files: files, title: title, subtitle: L("Bitte warten …", "Please wait…"))
        super.init(frame: .zero)
        bar.style = .bar
        bar.minValue = 0
        bar.maxValue = 1
        bar.isIndeterminate = true
        bar.startAnimation(nil)

        let stop = NSButton(title: L("Stoppen", "Stop"), target: self, action: #selector(stopPressed))
        stop.keyEquivalent = "\u{1b}"
        stop.widthAnchor.constraint(greaterThanOrEqualToConstant: 92).isActive = true
        let buttons = NSStackView()
        buttons.addView(stop, in: .trailing)

        setViews([header, bar, buttons], in: .top)
        orientation = .vertical
        alignment = .leading
        spacing = 18
        edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        widthAnchor.constraint(equalToConstant: AppWindow.width).isActive = true
        bar.widthAnchor.constraint(equalTo: widthAnchor, constant: -40).isActive = true
        buttons.widthAnchor.constraint(equalTo: widthAnchor, constant: -40).isActive = true
    }

    required init?(coder: NSCoder) { fatalError() }

    func update(_ value: Double?, started: Date) {
        if let value {
            if bar.isIndeterminate { bar.stopAnimation(nil); bar.isIndeterminate = false }
            bar.doubleValue = value
        }
        header.subtitle = ProgressPanel.detail(progress: value, started: started)
    }

    @objc private func stopPressed() { onStop() }
}

/// Result: preview of the new file, "Done" with its size, "Show in Finder" and "Done"
final class DonePage: NSStackView {
    var onReveal: () -> Void = {}
    var onDone: () -> Void = {}

    init(outputs: [URL]) {
        let bytes = outputs.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        let size = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
        let header = FileHeader(files: outputs,
                                title: outputs.count == 1 ? outputs[0].lastPathComponent : L("\(outputs.count) Dateien", "\(outputs.count) Files"),
                                subtitle: L("Fertig", "Done") + " – " + size)
        super.init(frame: .zero)

        let reveal = NSButton(title: L("Im Finder zeigen", "Show in Finder"), target: self, action: #selector(revealPressed))
        let done = NSButton(title: L("Fertig", "Done"), target: self, action: #selector(donePressed))
        done.keyEquivalent = "\r"
        reveal.widthAnchor.constraint(greaterThanOrEqualToConstant: 92).isActive = true
        done.widthAnchor.constraint(greaterThanOrEqualToConstant: 92).isActive = true
        let buttons = NSStackView()
        buttons.addView(reveal, in: .trailing)
        buttons.addView(done, in: .trailing)
        buttons.spacing = 12

        setViews([header, buttons], in: .top)
        orientation = .vertical
        alignment = .leading
        spacing = 22
        edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        widthAnchor.constraint(equalToConstant: AppWindow.width).isActive = true
        buttons.widthAnchor.constraint(equalTo: widthAnchor, constant: -40).isActive = true
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func revealPressed() { onReveal() }
    @objc private func donePressed() { onDone() }
}
