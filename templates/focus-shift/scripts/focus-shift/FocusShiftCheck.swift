// FocusShiftCheck.swift: the focus-shift check for AppKit text inputs.
//
// Renders a text input in four states (placeholder, text, focused with text,
// focused empty) at several zooms and fractional offsets, finds the drawn
// glyph pixels in each, and reports any state whose text or frame moved
// against the placeholder state by more than the tolerance.
//
// Copy this file into a test target (XCTest or swift-testing) and call
// FocusShiftCheck.run from a test. No dependencies beyond AppKit.
//
//   @MainActor func testComposerDoesNotMoveOnFocus() {
//       let result = FocusShiftCheck.run(size: NSSize(width: 320, height: 28),
//                                        text: "Message the agent") { placeholder, ink in
//           let f = ComposerField()               // your real input
//           f.textColor = ink
//           f.placeholderAttributedString = NSAttributedString(string: placeholder,
//               attributes: [.foregroundColor: ink, .font: f.font!])
//           return f
//       }
//       XCTAssert(result.failures.isEmpty, result.report)
//   }
//
// Glyph pixels are found by rendering each state twice, once with the ink
// color and once with .clear, and diffing. Everything that is not text
// (bezel, border, focus ring, background) is the same in both renders and
// drops out. The caret is hidden and the selection is collapsed to the end
// of the text, so neither shows up as ink.

import AppKit

public enum FocusShiftState: String, CaseIterable, Sendable {
    case placeholder     // unfocused, empty: the placeholder is drawn
    case text            // unfocused, with text
    case focusedText     // focused, with text (field editor or text view draws it)
    case focusedEmpty    // focused, empty: the placeholder while editing
}

/// Where the drawn glyph pixels are, in screen points, top-left origin,
/// relative to the capture rect. The edges are thresholded, so they snap to
/// the capture's pixel grid and flip by a pixel when antialiasing changes. The
/// centroid (mean position weighted by how much each pixel changed) moves
/// smoothly with the text, so the check compares centroids for movement and
/// edges only for size.
public struct InkBounds: Sendable {
    public var top: CGFloat
    public var bottom: CGFloat
    public var left: CGFloat
    public var right: CGFloat
    public var centerX: CGFloat
    public var centerY: CGFloat
}

public struct FocusShiftSample: Sendable {
    public var state: FocusShiftState
    public var zoom: CGFloat
    public var offset: CGPoint
    /// The input's frame in its container, in screen points.
    public var frame: NSRect
    /// nil when nothing was drawn (no text and no placeholder).
    public var ink: InkBounds?
}

public struct FocusShiftResult: Sendable {
    public var samples: [FocusShiftSample] = []
    public var failures: [String] = []
    public var report: String {
        failures.isEmpty ? "focus-shift: ok (\(samples.count) samples)"
                         : "focus-shift: \(failures.count) failure(s)\n" + failures.joined(separator: "\n")
    }
}

@MainActor
public enum FocusShiftCheck {

    /// - Parameters:
    ///   - size: the input's frame size, in points.
    ///   - text: the words typed in the text states. Use the placeholder's own
    ///     words so placeholder and value compare like for like.
    ///   - zooms: container magnifications to test (a zoomed canvas, a scaled
    ///     scroll view). Include non-integer ones: the AppKit field editor bug
    ///     only shows at fractional device-pixel positions.
    ///   - offsets: sub-point offsets of the input's origin.
    ///   - renderScale: capture pixels per screen point. 4 resolves 0.25 pt.
    ///   - tolerance: allowed movement, in screen points, of each ink edge and
    ///     of the frame, against the placeholder state.
    ///   - focus: makes the input first responder. Override for inputs that
    ///     focus a subview (a scroll view around an NSTextView).
    ///   - make: builds a fresh input showing `placeholder` when empty, with its
    ///     text and placeholder drawn in `ink`. Called twice per sample (ink and
    ///     .clear), so it must not depend on state left by an earlier call.
    public static func run(
        size: NSSize,
        text: String,
        zooms: [CGFloat] = [1, 0.75, 1.25, 1.5, 2.0 / 3.0],
        offsets: [CGPoint] = [.zero, CGPoint(x: 0.25, y: 0.375), CGPoint(x: 0.5, y: 0.5)],
        renderScale: CGFloat = 4,
        tolerance: CGFloat = 0.4,
        focus: @MainActor (NSView, NSWindow) -> Void = { view, window in _ = window.makeFirstResponder(view) },
        make: (_ placeholder: String, _ ink: NSColor) -> NSView
    ) -> FocusShiftResult {
        var result = FocusShiftResult()
        for zoom in zooms {
            for offset in offsets {
                var reference: FocusShiftSample?
                for state in FocusShiftState.allCases {
                    let sample = measure(state: state, size: size, text: text, zoom: zoom,
                                         offset: offset, renderScale: renderScale,
                                         focus: focus, make: make)
                    result.samples.append(sample)
                    guard let ref = reference else { reference = sample; continue }
                    let tag = "zoom \(fmt(zoom)) offset (\(fmt(offset.x)), \(fmt(offset.y))) \(state.rawValue) vs placeholder"
                    let df = [sample.frame.minX - ref.frame.minX, sample.frame.minY - ref.frame.minY,
                              sample.frame.width - ref.frame.width, sample.frame.height - ref.frame.height]
                    if let worst = df.max(by: { abs($0) < abs($1) }), abs(worst) > tolerance {
                        result.failures.append("\(tag): frame moved/resized \(fmt(ref.frame)) -> \(fmt(sample.frame))")
                    }
                    guard let a = ref.ink, let b = sample.ink else {
                        if (ref.ink == nil) != (sample.ink == nil) {
                            result.failures.append("\(tag): ink in one state only (placeholder \(ref.ink == nil ? "blank" : "drawn"), \(state.rawValue) \(sample.ink == nil ? "blank" : "drawn"))")
                        }
                        continue
                    }
                    let dx = b.centerX - a.centerX, dy = b.centerY - a.centerY
                    if abs(dy) > tolerance { result.failures.append("\(tag): text moved \(fmt(dy)) pt vertically (+ is down)") }
                    if abs(dx) > tolerance { result.failures.append("\(tag): text moved \(fmt(dx)) pt horizontally") }
                    // Edges snap to the capture grid: allow one capture pixel each side on top of the tolerance.
                    let dh = (b.bottom - b.top) - (a.bottom - a.top)
                    if abs(dh) > tolerance + 2 / renderScale {
                        result.failures.append("\(tag): text height changed \(fmt(dh)) pt (font, size or line height differs)")
                    }
                }
            }
        }
        return result
    }

    /// Renders one state with real ink and with clear ink, and diffs.
    public static func measure(
        state: FocusShiftState, size: NSSize, text: String, zoom: CGFloat, offset: CGPoint,
        renderScale: CGFloat = 4,
        focus: @MainActor (NSView, NSWindow) -> Void = { view, window in _ = window.makeFirstResponder(view) },
        make: (_ placeholder: String, _ ink: NSColor) -> NSView
    ) -> FocusShiftSample {
        let margin: CGFloat = 6
        let origin = CGPoint(x: margin + offset.x, y: margin + offset.y)
        // Capture rect in container units: fixed per sample so states compare.
        let capture = NSRect(x: 0, y: 0, width: (size.width + 2 * margin).rounded(.up),
                             height: (size.height + 2 * margin).rounded(.up))
        var frame = NSRect.zero
        var reps: [NSBitmapImageRep] = []
        for ink in [NSColor.textColor, NSColor.clear] {
            let (window, container, input) = host(size: size, origin: origin, zoom: zoom,
                                                  capture: capture, input: make(text, ink))
            apply(state: state, text: text, to: input, in: window, focus: focus)
            container.layoutSubtreeIfNeeded()
            container.displayIfNeeded()
            frame = NSRect(x: input.frame.minX * zoom, y: input.frame.minY * zoom,
                           width: input.frame.width * zoom, height: input.frame.height * zoom)
            reps.append(render(container, rect: capture, pixelsPerUnit: renderScale * zoom))
            window.makeFirstResponder(nil)
            window.close()
        }
        let ink = inkBounds(reps[0], reps[1]).map { b in
            // Pixel rows/columns to screen points.
            InkBounds(top: b.top / renderScale, bottom: b.bottom / renderScale,
                      left: b.left / renderScale, right: b.right / renderScale,
                      centerX: b.centerX / renderScale, centerY: b.centerY / renderScale)
        }
        return FocusShiftSample(state: state, zoom: zoom, offset: offset, frame: frame, ink: ink)
    }

    // MARK: - Hosting

    private final class Flipped: NSView { override var isFlipped: Bool { true } }

    private static func host(size: NSSize, origin: CGPoint, zoom: CGFloat, capture: NSRect,
                             input: NSView) -> (NSWindow, NSView, NSView) {
        // The container's bounds are scaled the way a magnified scroll view or
        // zoomed canvas scales its document: one container unit = zoom points.
        let pts = NSRect(x: 0, y: 0, width: capture.width * zoom, height: capture.height * zoom)
        let window = NSWindow(contentRect: NSRect(x: -10_000, y: -10_000, width: pts.width + 20, height: pts.height + 20),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let root = Flipped(frame: NSRect(origin: .zero, size: window.contentRect(forFrameRect: window.frame).size))
        window.contentView = root
        let container = Flipped(frame: pts)
        container.bounds = capture
        root.addSubview(container)
        input.frame = NSRect(origin: origin, size: size)
        container.addSubview(input)
        return (window, container, input)
    }

    private static func apply(state: FocusShiftState, text: String, to input: NSView, in window: NSWindow,
                              focus: @MainActor (NSView, NSWindow) -> Void) {
        let value = (state == .text || state == .focusedText) ? text : ""
        if let field = input as? NSTextField { field.stringValue = value }
        if let tv = firstTextView(in: input) { tv.string = value }
        guard state == .focusedText || state == .focusedEmpty else { return }
        focus(input, window)
        // The editor is the field editor (NSTextField) or the text view itself.
        let editor = (input as? NSTextField)?.currentEditor() as? NSTextView
            ?? (window.firstResponder as? NSTextView)
        if let editor {
            editor.selectedRange = NSRange(location: (editor.string as NSString).length, length: 0)
            editor.insertionPointColor = .clear
            if #available(macOS 14.0, *) {
                for v in allSubviews(of: editor) {
                    (v as? NSTextInsertionIndicator)?.displayMode = .hidden
                }
            }
        }
    }

    private static func firstTextView(in view: NSView) -> NSTextView? {
        if let tv = view as? NSTextView { return tv }
        for sub in view.subviews { if let tv = firstTextView(in: sub) { return tv } }
        return nil
    }

    private static func allSubviews(of view: NSView) -> [NSView] {
        view.subviews + view.subviews.flatMap { allSubviews(of: $0) }
    }

    // MARK: - Rendering and ink

    private static func render(_ view: NSView, rect: NSRect, pixelsPerUnit: CGFloat) -> NSBitmapImageRep {
        let w = Int((rect.width * pixelsPerUnit).rounded())
        let h = Int((rect.height * pixelsPerUnit).rounded())
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = rect.size   // fewer points than pixels: draws at pixelsPerUnit
        view.cacheDisplay(in: rect, to: rep)
        return rep
    }

    /// Compares two renders pixel by pixel. A pixel's weight is its largest
    /// channel difference. Edges: rows/columns with a weight over `threshold`.
    /// Centroid: weighted mean of pixel centers, pixels under `noise` ignored.
    /// All in pixels, row 0 at the top.
    public static func inkBounds(_ a: NSBitmapImageRep, _ b: NSBitmapImageRep, threshold: Int = 24, noise: Int = 8)
        -> (top: CGFloat, bottom: CGFloat, left: CGFloat, right: CGFloat, centerX: CGFloat, centerY: CGFloat)? {
        guard a.pixelsWide == b.pixelsWide, a.pixelsHigh == b.pixelsHigh,
              let pa = a.bitmapData, let pb = b.bitmapData else { return nil }
        let spp = a.samplesPerPixel
        var top = Int.max, bottom = -1, left = Int.max, right = -1
        var sum = 0.0, sx = 0.0, sy = 0.0
        for y in 0..<a.pixelsHigh {
            let ra = pa + y * a.bytesPerRow, rb = pb + y * b.bytesPerRow
            for x in 0..<a.pixelsWide {
                var w = 0
                for c in 0..<spp { w = max(w, abs(Int(ra[x * spp + c]) - Int(rb[x * spp + c]))) }
                if w > threshold {
                    top = min(top, y); bottom = max(bottom, y)
                    left = min(left, x); right = max(right, x)
                }
                if w > noise {
                    sum += Double(w); sx += Double(w) * (Double(x) + 0.5); sy += Double(w) * (Double(y) + 0.5)
                }
            }
        }
        guard bottom >= 0, sum > 0 else { return nil }
        return (CGFloat(top), CGFloat(bottom + 1), CGFloat(left), CGFloat(right + 1),
                CGFloat(sx / sum), CGFloat(sy / sum))
    }

    private static func fmt(_ v: CGFloat) -> String { String(format: "%.3g", Double(v)) }
    private static func fmt(_ r: NSRect) -> String {
        "(\(fmt(r.minX)), \(fmt(r.minY)), \(fmt(r.width))x\(fmt(r.height)))"
    }
}
