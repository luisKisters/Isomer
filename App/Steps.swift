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
    /// "Options" pull-down: sizes and on/off items with checkmarks, built each time it opens
    private var options: NSPopUpButton?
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
            let button = NSPopUpButton(frame: .zero, pullsDown: true)
            button.controlSize = .large
            button.menu?.autoenablesItems = false
            button.menu?.delegate = self
            let title = NSMenuItem(title: L("Optionen", "Options"), action: nil, keyEquivalent: "")
            title.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)
            button.menu?.addItem(title)
            options = button
            left.append(button)
        }
        fillBar(left: left, right: [convert])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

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

    /// The Options menu: "Size" with the sizes (one checked), then the on/off items. Items that don't change
    /// the chosen format are dimmed.
    private func fillOptions(_ menu: NSMenu) {
        while menu.items.count > 1 { menu.removeItem(at: 1) }
        func add(_ title: String, _ on: Bool, _ enabled: Bool, _ action: Selector, _ id: String) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
            item.isEnabled = enabled
            item.representedObject = id
            menu.addItem(item)
        }
        if !choices.sizes.isEmpty {
            menu.addItem(.sectionHeader(title: L("Größe", "Size")))
            for size in choices.sizes {
                add(size.title, size.id == choices.size, choices.sizeApplies, #selector(sizePicked(_:)), size.id)
            }
            menu.addItem(.separator())
        }
        add(L("Dateigröße verringern", "Reduce File Size"), choices.small, choices.smallApplies, #selector(toggled(_:)), "small")
        if choices.mode == .image {
            add(L("Ort und Kameradaten entfernen", "Remove Location and Camera Data"), choices.strip, choices.stripApplies, #selector(toggled(_:)), "strip")
        }
        if choices.mode == .video {
            add(L("Ton entfernen", "Remove Sound"), choices.mute, choices.muteApplies, #selector(toggled(_:)), "mute")
        }
    }

    @objc private func sizePicked(_ item: NSMenuItem) {
        choices.size = item.representedObject as? String ?? ""
        refresh()
    }

    @objc private func toggled(_ item: NSMenuItem) {
        switch item.representedObject as? String {
        case "small": choices.small.toggle()
        case "strip": choices.strip.toggle()
        case "mute": choices.mute.toggle()
        default: break
        }
        refresh()
    }

    @objc private func convertPressed() {
        guard choices.canConvert else { return }
        onConvert()
    }
}

extension ReadyStep: NSMenuDelegate {
    /// Rows get their hints as the menu opens; the pop-up keeps its width meanwhile, so nothing beside it moves
    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === options?.menu { fillOptions(menu) }
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard menu === formats.menu else { return }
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
        guard menu === formats.menu else { return }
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
