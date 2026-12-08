import Cocoa

// The steps of the app window. Each one is a drop area (the content above the bar) and a bottom bar
// (56 pt, no line); the window is 400 × 340 in all of them and fades from one to the next (see Stage).
// Texts come in German and English (L).

/// Base of a step: drop area on top, bar below, both pinned to the step's edges
class StepView: NSView {
    let area = NSView()
    let bar = NSView()
    /// Off once the step fades out: no clicks, no default button
    private var live = true

    init() {
        super.init(frame: .zero)
        for view in [area, bar] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            area.topAnchor.constraint(equalTo: topAnchor),
            area.leadingAnchor.constraint(equalTo: leadingAnchor),
            area.trailingAnchor.constraint(equalTo: trailingAnchor),
            area.bottomAnchor.constraint(equalTo: bar.topAnchor),
            bar.leadingAnchor.constraint(equalTo: leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: trailingAnchor),
            bar.bottomAnchor.constraint(equalTo: bottomAnchor),
            bar.heightAnchor.constraint(equalToConstant: AppWindow.barHeight),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Stack centred in the drop area
    @discardableResult
    func centre(_ views: [NSView], gap: CGFloat = 12) -> NSStackView {
        views.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = gap
        stack.translatesAutoresizingMaskIntoConstraints = false
        area.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: area.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: area.centerYAnchor),
        ])
        return stack
    }

    /// Bar: `left` at the left edge, `right` at the right edge, 8 pt apart, 16 pt from the edges, centred vertically
    func fillBar(left: [NSView], right: [NSView]) {
        let space = NSView()
        space.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let items = left + [space] + right
        items.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        let row = NSStackView(views: items)
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -16),
            row.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
        ])
    }

    /// No clicks until the step is replaced (the job has started, the choices are fixed)
    func freeze() {
        live = false
    }

    /// The step leaves the window: no clicks, no Return for its buttons
    func retire() {
        live = false
        silence(self)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { live ? super.hitTest(point) : nil }

    private func silence(_ view: NSView) {
        (view as? NSButton)?.keyEquivalent = ""
        view.subviews.forEach(silence)
    }
}

/// Text in the drop area: centred; one line is cut in the middle when too long
func centredText(_ string: String, size: CGFloat = 13, weight: NSFont.Weight = .regular,
                 colour: NSColor = .secondaryLabelColor, lines: Int = 1) -> NSTextField {
    let field = NSTextField(labelWithString: string)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.textColor = colour
    field.alignment = .center
    field.maximumNumberOfLines = lines
    field.lineBreakMode = lines == 1 ? .byTruncatingMiddle : .byWordWrapping
    field.preferredMaxLayoutWidth = 368
    field.widthAnchor.constraint(lessThanOrEqualToConstant: 368).isActive = true
    return field
}

/// Text in the bar: 13 pt secondary, left aligned
func barText(_ string: String, font: NSFont = .systemFont(ofSize: 13)) -> NSTextField {
    let field = NSTextField(labelWithString: string)
    field.font = font
    field.textColor = .secondaryLabelColor
    field.lineBreakMode = .byTruncatingTail
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return field
}

/// Bar button: large push button, `default` takes Return and is blue
func barButton(_ title: String, target: AnyObject, action: Selector, isDefault: Bool = false) -> NSButton {
    let button = NSButton(title: title, target: target, action: action)
    button.bezelStyle = .push
    button.controlSize = .large
    if isDefault { button.keyEquivalent = "\r" }
    return button
}

// MARK: - Start

/// Drop files here: the mark, the words, and "Open…" in the bar. Clicking the drop area opens the chooser.
final class StartStep: StepView {
    /// What the words say: nothing dragged, a file over the window, files that don't go together
    enum State {
        case idle
        case over(String)
        case refused(String)
    }

    var onOpen: () -> Void = {}
    private let mark = MarkView()
    private let title = centredText("", size: 15, weight: .semibold, colour: .labelColor)
    private let subtitle = centredText("")

    init(state: State = .idle) {
        super.init()
        let stack = centre([mark, title, subtitle], gap: 12)
        stack.setCustomSpacing(2, after: title)
        mark.translatesAutoresizingMaskIntoConstraints = false
        mark.widthAnchor.constraint(equalToConstant: 40).isActive = true
        mark.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let open = barButton(L("Öffnen …", "Open…"), target: self, action: #selector(openPressed), isDefault: true)
        fillBar(left: [barText(L("Oder im Finder Rechtsklick auf Dateien", "Or right-click files in Finder"))], right: [open])
        area.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(openPressed)))
        show(state)
    }

    required init?(coder: NSCoder) { fatalError() }

    func show(_ state: State) {
        switch state {
        case .idle:
            mark.color = .tertiaryLabelColor
            title.stringValue = L("Dateien hier ablegen", "Drop files here")
            subtitle.stringValue = L("Bilder, Videos, Audio, PDFs und Dokumente", "Images, videos, audio, PDFs and documents")
        case .over(let name):
            mark.color = .controlAccentColor
            title.stringValue = L("Zum Hinzufügen loslassen", "Release to add")
            subtitle.stringValue = name
        case .refused(let reason):
            mark.color = .quaternaryLabelColor
            title.stringValue = L("Äpfel und Birnen", "Apples and oranges")
            subtitle.stringValue = reason
        }
    }

    @objc private func openPressed() { onOpen() }
}

// MARK: - Ready

/// One file (or several) loaded: picture, name, type and size. Bar: format pop-up, Options, Convert (default).
final class ReadyStep: StepView {
    var onConvert: () -> Void = {}
    private let choices: Choices
    private let formats = NSPopUpButton(frame: .zero, pullsDown: false)
    private let pages = NSTextField()
    private let convert = NSButton()
    private let popover = NSPopover()
    private var options: NSButton?
    private var optionsPanel: OptionsPanel?
    private var rows: [String: Choices.Item] = [:]
    private var hintTab: CGFloat = 0
    private var widthLock: NSLayoutConstraint?
    private static let nameFont = NSFont.menuFont(ofSize: 0)
    private static let hintFont = NSFont.systemFont(ofSize: 11)

    init(choices: Choices) {
        self.choices = choices
        super.init()
        convert.bezelStyle = .push
        convert.controlSize = .large
        convert.keyEquivalent = "\r"
        convert.target = self
        convert.action = #selector(convertPressed)

        let picture = PreviewStack(files: choices.files)
        let name = centredText(choices.name, size: 15, weight: .semibold, colour: .labelColor)
        let detail = centredText(Choices.describe(choices.files))

        pages.placeholderString = L("z. B. 1-3, 5, 8-", "e.g. 1-3, 5, 8-")
        pages.alignment = .center
        pages.controlSize = .large
        pages.stringValue = choices.pages
        pages.delegate = self
        pages.unregisterDraggedTypes()   // files dropped on the field go to the window, not into the text
        pages.translatesAutoresizingMaskIntoConstraints = false
        pages.widthAnchor.constraint(equalToConstant: 220).isActive = true

        let stack = centre([picture, name, detail, pages], gap: 12)
        stack.setCustomSpacing(2, after: name)
        pages.isHidden = !choices.needsPages

        formats.controlSize = .large
        formats.widthAnchor.constraint(greaterThanOrEqualToConstant: 96).isActive = true
        fillFormats()

        var left: [NSView] = [formats]
        if choices.hasOptions {
            let button = barButton(L("Optionen", "Options"), target: self, action: #selector(optionsPressed))
            button.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)
            button.imagePosition = .imageLeading
            options = button
            left.append(button)
            let panel = OptionsPanel(choices: choices) { [weak self] in self?.refresh() }
            optionsPanel = panel
            popover.contentViewController = panel
            popover.behavior = .transient
        }
        fillBar(left: left, right: [convert])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func retire() {
        popover.close()
        super.retire()
    }

    /// Format pop-up: groups split by separators. The rows show their hint at the right while the menu is open
    /// (see the menu delegate); the closed pop-up shows just the format name.
    private func fillFormats() {
        let items = choices.groups.flatMap { $0 }
        rows = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        // where the hints end: after the widest name and hint together
        hintTab = items.map { item in
            item.title.size(withAttributes: [.font: Self.nameFont]).width + 24 + item.hint.size(withAttributes: [.font: Self.hintFont]).width
        }.max() ?? 0
        formats.removeAllItems()
        formats.menu?.autoenablesItems = false
        formats.menu?.delegate = self
        for (g, group) in choices.groups.enumerated() {
            if g > 0 { formats.menu?.addItem(.separator()) }
            for item in group {
                let entry = NSMenuItem(title: item.title, action: nil, keyEquivalent: "")
                entry.representedObject = item.id
                formats.menu?.addItem(entry)
            }
        }
        formats.target = self
        formats.action = #selector(formatPicked)
    }

    /// Brings the controls in line with the choices
    private func refresh() {
        if let index = formats.menu?.indexOfItem(withRepresentedObject: choices.format), index >= 0 {
            formats.selectItem(at: index)
        }
        options?.isEnabled = choices.optionsEnabled
        convert.isEnabled = choices.canConvert
        convert.title = choices.convertTitle
        showPages(choices.needsPages)
    }

    /// The page field slides in under the name; the picture moves up by its height
    private func showPages(_ on: Bool) {
        guard pages.isHidden == on else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.16
            ctx.allowsImplicitAnimation = true
            pages.isHidden = !on
            area.layoutSubtreeIfNeeded()
        })
        if on { window?.makeFirstResponder(pages) }
    }

    @objc private func formatPicked() {
        guard let id = formats.selectedItem?.representedObject as? String else { return }
        choices.format = id
        refresh()
    }

    @objc private func optionsPressed() {
        guard let options, options.isEnabled, let optionsPanel else { return }
        optionsPanel.sync()
        popover.contentSize = optionsPanel.view.frame.size
        popover.show(relativeTo: options.bounds, of: options, preferredEdge: .maxY)
    }

    @objc private func convertPressed() {
        guard choices.canConvert else { return }
        onConvert()
    }
}

extension ReadyStep: NSMenuDelegate {
    /// Rows get their hints as the menu opens; the pop-up keeps its width meanwhile, so nothing beside it moves
    func menuWillOpen(_ menu: NSMenu) {
        widthLock = formats.widthAnchor.constraint(equalToConstant: formats.frame.width)
        widthLock?.isActive = true
        let style = NSMutableParagraphStyle()
        style.tabStops = [NSTextTab(textAlignment: .right, location: hintTab)]
        for entry in menu.items {
            guard let id = entry.representedObject as? String, let row = rows[id] else { continue }
            let text = NSMutableAttributedString(string: row.title, attributes: [.font: Self.nameFont, .paragraphStyle: style])
            text.append(NSAttributedString(string: "\t" + row.hint, attributes: [
                .font: Self.hintFont, .foregroundColor: NSColor.secondaryLabelColor, .paragraphStyle: style,
            ]))
            entry.attributedTitle = text
        }
    }

    /// Back to the plain names: the closed pop-up shows the chosen format only
    func menuDidClose(_ menu: NSMenu) {
        for entry in menu.items {
            guard let id = entry.representedObject as? String, let row = rows[id] else { continue }
            entry.attributedTitle = nil
            entry.title = row.title
        }
        widthLock?.isActive = false
        widthLock = nil
        formats.synchronizeTitleAndSelectedItem()
    }
}

extension ReadyStep: NSTextFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        choices.pages = pages.stringValue
        refresh()
    }
}

/// Size and checkboxes in the Options popover; the controls follow the chosen format
final class OptionsPanel: NSViewController {
    private let choices: Choices
    private let changed: () -> Void
    private let sizeControl = NSSegmentedControl()
    private let small = NSButton(checkboxWithTitle: L("Dateigröße verringern", "Reduce file size"), target: nil, action: nil)
    private let strip = NSButton(checkboxWithTitle: L("Ort und Kameradaten entfernen", "Remove location and camera data"), target: nil, action: nil)
    private let mute = NSButton(checkboxWithTitle: L("Ton entfernen", "Remove sound"), target: nil, action: nil)

    init(choices: Choices, changed: @escaping () -> Void) {
        self.choices = choices
        self.changed = changed
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// 300 pt wide: 12 pt at the sides, 10 pt above and below, 10 pt between the rows; laid out by hand
    /// (the popover sizes itself to this view)
    override func loadView() {
        let checks = choices.mode == .image ? [small, strip] : choices.mode == .video ? [small, mute] : [small]
        for box in checks {
            box.target = self
            box.action = #selector(toggled)
            box.sizeToFit()
        }
        var y: CGFloat = 10
        for box in checks.reversed() {
            box.frame = NSRect(x: 12, y: y, width: 276, height: box.frame.height)
            y += box.frame.height + 10
        }
        var subviews: [NSView] = checks
        if !choices.sizes.isEmpty {
            let caption = NSTextField(labelWithString: L("Größe", "Size"))
            caption.font = .systemFont(ofSize: 11)
            caption.textColor = .secondaryLabelColor
            sizeControl.segmentCount = choices.sizes.count
            sizeControl.trackingMode = .selectOne
            sizeControl.segmentDistribution = .fillEqually
            sizeControl.controlSize = .large
            for (i, item) in choices.sizes.enumerated() { sizeControl.setLabel(item.title, forSegment: i) }
            sizeControl.target = self
            sizeControl.action = #selector(sizePicked)
            sizeControl.frame = NSRect(x: 12, y: y, width: 276, height: sizeControl.intrinsicContentSize.height)
            y += sizeControl.frame.height + 6
            caption.sizeToFit()
            caption.frame = NSRect(x: 12, y: y, width: 276, height: caption.frame.height)
            y += caption.frame.height
            subviews += [sizeControl, caption]
        }
        let panel = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: y + 10))
        subviews.forEach(panel.addSubview)
        view = panel
    }

    /// Shows the current choices (before the popover opens)
    func sync() {
        _ = view
        sizeControl.selectedSegment = max(0, choices.sizes.firstIndex { $0.id == choices.size } ?? 0)
        sizeControl.isEnabled = choices.sizeApplies
        small.state = choices.small ? .on : .off
        small.isEnabled = choices.smallApplies
        strip.state = choices.strip ? .on : .off
        strip.isEnabled = choices.stripApplies
        mute.state = choices.mute ? .on : .off
        mute.isEnabled = choices.muteApplies
    }

    @objc private func sizePicked() {
        choices.size = choices.sizes[sizeControl.selectedSegment].id
        changed()
    }

    @objc private func toggled() {
        choices.small = small.state == .on
        choices.strip = strip.state == .on
        choices.mute = mute.state == .on
        changed()
    }
}

// MARK: - Converting

/// Converting: the picture dimmed, a stop circle on it, the name and "→ Sunset.webp". Bar: the progress text.
final class ConvertingStep: StepView {
    var onStop: () -> Void = {}
    private let stop = StopCircle()
    private let progressText = barText("", font: .monospacedDigitSystemFont(ofSize: 13, weight: .regular))
    private let choices: Choices

    init(choices: Choices) {
        self.choices = choices
        super.init()
        let picture = PreviewStack(files: choices.files)
        picture.setDimmed(true)
        let size = PreviewStack.size(choices.files.count)
        stop.frame.origin = NSPoint(x: (size.width - 44) / 2, y: (size.height - 44) / 2)
        stop.onStop = { [weak self] in self?.onStop() }
        picture.addSubview(stop)

        let name = centredText(choices.name, size: 15, weight: .semibold, colour: .labelColor)
        let target = centredText(choices.multi
                                 ? "→ " + (choices.formatItem?.title ?? choices.format)
                                 : "→ " + choices.baseName + "." + choices.resultExt)
        let stack = centre([picture, name, target], gap: 12)
        stack.setCustomSpacing(2, after: name)
        fillBar(left: [progressText], right: [])
    }

    required init?(coder: NSCoder) { fatalError() }

    /// nil progress: unknown, the stop circle's arc spins
    func update(_ value: Double?, started: Date) {
        stop.setProgress(value)
        let converting = L("Wird umgewandelt …", "Converting…")
        guard let value else {
            progressText.stringValue = converting
            return
        }
        let percent = "\(converting) \(Int(value * 100)) %"
        if let left = Choices.timeLeft(value, since: started) {
            progressText.stringValue = percent + " · " + left
        } else {
            progressText.stringValue = percent
        }
    }
}

// MARK: - Done

/// Done: the new file with a check, its name, then type, size and where it is. Bar: "Convert another", "Show in Finder" (default).
final class DoneStep: StepView {
    var onAgain: () -> Void = {}
    var onReveal: () -> Void = {}

    /// `folder`: where "Ask Where to Save" put them, nil = next to the originals
    init(outputs: [URL], originals: Int, folder: URL? = nil) {
        super.init()
        let picture = PreviewStack(files: outputs)
        DoneBadge().pin(to: picture)

        let name = centredText(outputs.count == 1 ? outputs[0].lastPathComponent : L("\(outputs.count) Dateien", "\(outputs.count) files"),
                               size: 15, weight: .semibold, colour: .labelColor)
        let place = folder.map { L("in „\($0.lastPathComponent)“", "in “\($0.lastPathComponent)”") } ?? (originals > 1
            ? L("neben den Originalen", "next to the originals")
            : L("neben dem Original", "next to the original"))
        let detail = centredText(Choices.describe(outputs) + " · " + place)
        let stack = centre([picture, name, detail], gap: 12)
        stack.setCustomSpacing(2, after: name)

        let again = barButton(L("Weitere umwandeln", "Convert another"), target: self, action: #selector(againPressed))
        let reveal = barButton(L("Im Finder zeigen", "Show in Finder"), target: self, action: #selector(revealPressed), isDefault: true)
        fillBar(left: [], right: [again, reveal])
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func againPressed() { onAgain() }
    @objc private func revealPressed() { onReveal() }
}

// MARK: - Failed

/// Couldn't convert: the file's picture with a red exclamation mark (a grey "i" for a notice), what happened, why.
/// Bar: "Choose another format", and "Try again" (default) for errors.
final class FailedStep: StepView {
    var onOther: () -> Void = {}
    var onRetry: () -> Void = {}

    init(files: [URL], title: String, reason: String, isError: Bool) {
        super.init()
        let picture = PreviewStack(files: files)
        picture.setDimmed(true)
        DoneBadge(symbol: isError ? "exclamationmark" : "info", colour: isError ? .systemRed : .systemGray).pin(to: picture)
        let heading = centredText(title, size: 15, weight: .semibold, colour: .labelColor)
        let stack = centre([picture, heading, centredText(reason, lines: 3)], gap: 12)
        stack.setCustomSpacing(2, after: heading)

        let other = barButton(L("Anderes Format", "Other format"), target: self, action: #selector(otherPressed), isDefault: !isError)
        var right = [other]
        if isError {
            right.append(barButton(L("Nochmal versuchen", "Try again"), target: self, action: #selector(retryPressed), isDefault: true))
        }
        fillBar(left: [], right: right)
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func otherPressed() { onOther() }
    @objc private func retryPressed() { onRetry() }
}
