import Cocoa
import AVFoundation
import QuickLookThumbnailing

// Pieces of the app window: the Isomer mark, previews of the files (picture, waveform, stack),
// the done badge and the stop circle.

/// The Isomer mark (the app icon's symbol) in one colour, 40 × 40
final class MarkView: NSView {
    var color: NSColor = .tertiaryLabelColor { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        color.setFill()
        Self.path.fill()
    }

    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }

    /// The design's geometry: 824 units square, y down (SVG); here 40 points, y up
    private static let path: NSBezierPath = {
        let s: CGFloat = 40 / 824
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: (x - 100) * s, y: (924 - y) * s) }
        let path = NSBezierPath()
        let columns: [CGFloat] = [139.6, 266.3, 392.9]
        let rows: [CGFloat] = [139.6, 266.3, 392.9, 519.6, 646.3, 772.9]
        for (c, x) in columns.enumerated() {
            for (r, y) in rows.enumerated() where !(c == 0 && (r == 0 || r == rows.count - 1)) {
                let rect = NSRect(origin: point(x, y + 111.5), size: NSSize(width: 111.5 * s, height: 111.5 * s))
                path.append(NSBezierPath(roundedRect: rect, xRadius: 25.3 * s, yRadius: 25.3 * s))
            }
        }
        // the half circle: from the top (519.6, 132) clockwise to the bottom (519.6, 892), closed by the straight edge
        let centre = point(519.6, 512)
        let radius = 380 * s
        path.move(to: NSPoint(x: centre.x, y: centre.y + radius))
        path.appendArc(withCenter: centre, radius: radius, startAngle: 90, endAngle: -90, clockwise: true)
        path.close()
        return path
    }()
}

/// Picture of one file in a box: the picture fills the box (cropped), a sound file shows its waveform,
/// the icon stands in while the picture loads or if there is none. Video shows its length.
final class PreviewView: NSView {
    /// Box for the kind of file: 4:3 for images and sound, 1.5:1 for videos, a page for documents
    static func box(for file: URL) -> NSSize {
        switch Kinds.kind(file) {
        case .video: NSSize(width: 160, height: 107)
        case .pdf, .document: NSSize(width: 90, height: 120)
        default: NSSize(width: 160, height: 120)
        }
    }

    private let file: URL
    /// Window colour ring (stacked previews) instead of the faint edge
    private let ring: Bool
    private let picture = CALayer()
    private let wave = WaveView()
    private let dimmer = NSView()
    private let lengthTag = NSView()
    private let lengthText = NSTextField(labelWithString: "")

    override var wantsUpdateLayer: Bool { true }

    init(file: URL, ring: Bool) {
        self.file = file
        self.ring = ring
        super.init(frame: NSRect(origin: .zero, size: Self.box(for: file)))
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderWidth = ring ? 1.5 : 0.5
        picture.frame = bounds
        picture.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        picture.contentsGravity = .resizeAspectFill
        layer?.addSublayer(picture)

        wave.frame = bounds.insetBy(dx: 14, dy: 24)
        wave.isHidden = true
        addSubview(wave)

        dimmer.frame = bounds
        dimmer.wantsLayer = true
        dimmer.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.38).cgColor
        dimmer.isHidden = true
        addSubview(dimmer)

        lengthText.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        lengthText.textColor = .white
        setUpLengthTag()

        load()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        layer?.borderColor = (ring ? NSColor.windowBackgroundColor : NSColor.separatorColor).cgColor
    }

    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }

    /// Dark label with the length, bottom right (videos)
    private func setUpLengthTag() {
        lengthTag.wantsLayer = true
        lengthTag.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.62).cgColor
        lengthTag.layer?.cornerRadius = 4
        lengthTag.isHidden = true
        lengthText.sizeToFit()
        lengthTag.addSubview(lengthText)
        addSubview(lengthTag)
    }

    func setDimmed(_ on: Bool) { dimmer.isHidden = !on }

    private func load() {
        let kind = Kinds.kind(file)
        if kind == .audio {
            Waveform.levels(file, count: 40) { [weak self] levels in
                guard let self else { return }
                if let levels {
                    self.wave.levels = levels
                    self.wave.isHidden = false
                } else {
                    self.showIcon()
                }
            }
            return
        }
        showIcon()
        Thumbnail.picture(file, box: bounds.size) { [weak self] image, isIcon in
            guard let self else { return }
            self.picture.contents = image
            self.picture.contentsGravity = isIcon ? .resizeAspect : .resizeAspectFill
        }
        if kind == .video { loadLength() }
    }

    private func showIcon() {
        let icon = NSWorkspace.shared.icon(forFile: file.path)
        var rect = NSRect(x: 0, y: 0, width: 128, height: 128)
        picture.contents = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        picture.contentsGravity = .resizeAspect
    }

    private func loadLength() {
        let url = file
        Task { [weak self] in
            guard let time = try? await AVURLAsset(url: url).load(.duration), time.seconds.isFinite, time.seconds > 0 else { return }
            let text = Self.clock(time.seconds)
            DispatchQueue.main.async {
                guard let self else { return }
                self.lengthText.stringValue = text
                self.lengthText.sizeToFit()
                let w = self.lengthText.frame.width + 8
                self.lengthTag.frame = NSRect(x: self.bounds.maxX - w - 4, y: 4, width: w, height: 16)
                self.lengthText.frame = NSRect(x: 4, y: 0, width: w - 8, height: 16)
                self.lengthTag.isHidden = false
            }
        }
    }

    /// "2:14", or "1:02:03" for longer videos
    static func clock(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}

/// One picture per file, up to three, stacked: each one 14 pt right and 6 pt up from the previous, the last in front
final class PreviewStack: NSView {
    static let slot = NSSize(width: 160, height: 120)
    private(set) var cards: [PreviewView] = []

    /// Size of a stack of `count` files (one file: the box itself)
    static func size(_ count: Int) -> NSSize {
        let n = CGFloat(min(3, max(1, count)) - 1)
        return NSSize(width: slot.width + 14 * n, height: slot.height + 6 * n)
    }

    init(files: [URL]) {
        let shown = Array(files.prefix(3))
        super.init(frame: NSRect(origin: .zero, size: Self.size(shown.count)))
        for (i, file) in shown.enumerated() {
            let card = PreviewView(file: file, ring: shown.count > 1)
            let box = card.frame.size
            card.frame.origin = NSPoint(x: 14 * CGFloat(i) + (Self.slot.width - box.width) / 2,
                                        y: 6 * CGFloat(i) + (Self.slot.height - box.height) / 2)
            addSubview(card)
            cards.append(card)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize { frame.size }

    /// The picture in front, where a badge goes
    var front: PreviewView { cards[cards.count - 1] }

    func setDimmed(_ on: Bool) { cards.forEach { $0.setDimmed(on) } }
}

/// Bars of a sound recording, one per level (0 … 1)
final class WaveView: NSView {
    var levels: [Float] = [] { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        guard !levels.isEmpty else { return }
        NSColor.secondaryLabelColor.setFill()
        let slot = bounds.width / CGFloat(levels.count)
        for (i, level) in levels.enumerated() {
            let h = max(3, CGFloat(level) * bounds.height)
            let bar = NSRect(x: CGFloat(i) * slot + slot * 0.2, y: bounds.midY - h / 2, width: slot * 0.6, height: h)
            NSBezierPath(roundedRect: bar, xRadius: slot * 0.3, yRadius: slot * 0.3).fill()
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Peaks of a recording for the waveform: a few short reads spread over the file, so long files stay quick
enum Waveform {
    static func levels(_ url: URL, count: Int, _ done: @escaping ([Float]?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            var result: [Float]?
            if let file = try? AVAudioFile(forReading: url), file.length > 0,
               let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 2048) {
                var peaks = [Float](repeating: 0, count: count)
                for i in 0..<count {
                    let centre = AVAudioFramePosition(Double(file.length) * (Double(i) + 0.5) / Double(count))
                    file.framePosition = max(0, centre - 1024)
                    buffer.frameLength = 0
                    try? file.read(into: buffer, frameCount: 2048)
                    guard let channels = buffer.floatChannelData else { continue }
                    var peak: Float = 0
                    for c in 0..<Int(buffer.format.channelCount) {
                        for f in 0..<Int(buffer.frameLength) { peak = max(peak, abs(channels[c][f])) }
                    }
                    peaks[i] = peak
                }
                let top = peaks.max() ?? 0
                if top > 0 { result = peaks.map { $0 / top } }
            }
            DispatchQueue.main.async { done(result) }
        }
    }
}

extension Thumbnail {
    /// Picture of the file's content (first page, video frame, image), twice the box so it stays sharp when cropped to it.
    /// The flag tells whether QuickLook only had an icon.
    static func picture(_ url: URL, box: NSSize, _ done: @escaping (CGImage, Bool) -> Void) {
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        // videos: a frame from the video itself; QuickLook's video thumbnail can have a coloured edge
        if Kinds.kind(url) == .video {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: box.width * 2 * scale, height: box.height * 2 * scale)
            Task {
                let duration = (try? await generator.asset.load(.duration).seconds) ?? 0
                let at = CMTime(seconds: duration.isFinite ? min(1, duration / 2) : 0, preferredTimescale: 600)
                if let (image, _) = try? await generator.image(at: at) {
                    DispatchQueue.main.async { done(image, false) }
                } else {
                    quickLook(url, box: box, scale: scale, done)
                }
            }
            return
        }
        quickLook(url, box: box, scale: scale, done)
    }

    private static func quickLook(_ url: URL, box: NSSize, scale: CGFloat, _ done: @escaping (CGImage, Bool) -> Void) {
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: box.width * 2, height: box.height * 2),
                                                   scale: scale, representationTypes: .thumbnail)
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
            guard let representation else { return }
            let image = representation.cgImage
            let isIcon = representation.type == .icon
            DispatchQueue.main.async { done(image, isIcon) }
        }
    }
}

/// Symbol on a 20 pt coloured circle with a 2 pt ring in the window colour, on the picture's top right corner:
/// a check on the accent colour marks the new file, an exclamation mark on red a file that failed
final class DoneBadge: NSView {
    private let colour: NSColor

    init(symbol: String = "checkmark", colour: NSColor = .controlAccentColor) {
        self.colour = colour
        super.init(frame: NSRect(x: 0, y: 0, width: 24, height: 24))
        let mark = NSImageView()
        let config = NSImage.SymbolConfiguration(pointSize: 10, weight: .bold)
        mark.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(config)
        mark.contentTintColor = .white
        mark.frame = bounds
        addSubview(mark)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// On the top right corner of the stack's front picture, 7 pt beyond it
    func pin(to picture: PreviewStack) {
        let front = picture.front.frame
        frame.origin = NSPoint(x: front.maxX - 15, y: front.maxY - 15)
        picture.addSubview(self)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        NSBezierPath(ovalIn: bounds).fill()
        colour.setFill()
        NSBezierPath(ovalIn: bounds.insetBy(dx: 2, dy: 2)).fill()
    }

    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Stop over a dimmed preview: a 44 pt blurred disc, a white ring that fills clockwise from 12 o'clock with the
/// progress (or spins when the progress is unknown), and a white stop square. Click to stop.
final class StopCircle: NSView {
    var onStop: () -> Void = {}
    private let blur = NSVisualEffectView()
    /// Holds the tint, ring and square above the blur. (Layers added straight to this view's layer
    /// can end up under the blur view's layer, which hid them.)
    private let shapes = NSView()
    private let tint = CALayer()
    private let track = CAShapeLayer()
    private let arc = CAShapeLayer()
    private let square = CALayer()
    private let radius: CGFloat = 19

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 44, height: 44))
        wantsLayer = true
        blur.frame = bounds
        blur.autoresizingMask = [.width, .height]
        blur.material = .hudWindow
        blur.blendingMode = .withinWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 22
        blur.layer?.masksToBounds = true
        addSubview(blur)
        shapes.frame = bounds
        shapes.wantsLayer = true
        addSubview(shapes)
        let host = shapes.layer!

        let centre = CGPoint(x: 22, y: 22)
        tint.frame = bounds
        tint.backgroundColor = NSColor.black.withAlphaComponent(0.42).cgColor
        tint.cornerRadius = 22
        host.addSublayer(tint)

        track.frame = bounds
        track.path = CGPath(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2), transform: nil)
        track.fillColor = nil
        track.strokeColor = NSColor.white.withAlphaComponent(0.28).cgColor
        track.lineWidth = 3
        host.addSublayer(track)

        let ring = CGMutablePath()
        ring.addArc(center: centre, radius: radius, startAngle: .pi / 2, endAngle: .pi / 2 - 2 * .pi, clockwise: true)
        arc.frame = bounds
        arc.path = ring
        arc.fillColor = nil
        arc.strokeColor = NSColor.white.cgColor
        arc.lineWidth = 3
        arc.lineCap = .round
        arc.strokeEnd = 0
        host.addSublayer(arc)

        square.frame = NSRect(x: centre.x - 6, y: centre.y - 6, width: 12, height: 12)
        square.backgroundColor = NSColor.white.cgColor
        square.cornerRadius = 2.5
        host.addSublayer(square)

        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(L("Stoppen", "Stop"))
    }

    required init?(coder: NSCoder) { fatalError() }

    /// nil: unknown, the arc spins
    func setProgress(_ value: Double?) {
        if let value {
            if arc.animation(forKey: "spin") != nil { arc.removeAnimation(forKey: "spin") }
            arc.strokeStart = 0
            arc.strokeEnd = CGFloat(min(1, max(0, value)))
            arc.isHidden = value <= 0
        } else if arc.animation(forKey: "spin") == nil {
            arc.isHidden = false
            arc.strokeStart = 0
            arc.strokeEnd = 0.25
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0
            spin.toValue = -2 * Double.pi
            spin.duration = 1
            spin.repeatCount = .infinity
            arc.add(spin, forKey: "spin")
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { tint.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor }
    override func mouseExited(with event: NSEvent) { tint.backgroundColor = NSColor.black.withAlphaComponent(0.42).cgColor }
    override func mouseDown(with event: NSEvent) { onStop() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
