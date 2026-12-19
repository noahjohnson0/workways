// FieldEditorAlign.swift: keeps an NSTextField's text where the unfocused cell
// drew it once the field editor takes over.
//
// While a field has focus, its text is drawn by the window's field editor (an
// NSTextView) inside an NSClipView that AppKit adds to the field. AppKit puts
// that clip view's frame and scroll position on whole device pixels. When the
// field is drawn at a scale that is not a whole number (a magnified scroll
// view, a zoomed canvas, a scaled container) or sits at a fractional position,
// the rounding moves the editor, and the text and caret with it, by up to a
// point or two from where the cell drew it. FocusShiftCheck measures 0.5 to
// 0.75 pt on a plain NSTextField at zoom 1.25 and 2/3.
//
// While all the text fits, this scrolls the clip view so the editor's origin
// lands on the cell's text origin again, whenever either moves. A field whose
// text overflows keeps AppKit's own scrolling.
//
// Measured: in the app it came from, it removed the jump from SwiftUI text
// fields and plain NSTextFields in a zoomed chat view and a magnified canvas
// (that app's focus-shift tests pass at 0.3 pt). In this repo's test, on a
// bezeled NSTextField in a bounds-scaled container, it did not reduce the
// move (0.5 pt at some offsets where the unaligned field moved 0), because the
// text baseline also snaps to device pixels when it is drawn. Add it, then run
// FocusShiftCheck on your own fields to see whether it helps them.
//
// Use: call FieldEditorAlign.watch(window) once per window that shows fields
// at a non-integer scale, or FieldEditorAlign.align(in: window) right after
// making a field first responder.

import AppKit

@MainActor
public enum FieldEditorAlign {
    /// How far to scroll the clip view so the editor's origin, at `at` in the
    /// field, lands on `want`; nil when it is already there, or so far off that
    /// it is a real scroll and not a rounding.
    public static func correction(at: NSPoint, want: NSPoint) -> NSPoint? {
        let dx = at.x - want.x, dy = at.y - want.y
        guard dx.isFinite, dy.isFinite, abs(dx) > 0.001 || abs(dy) > 0.001, abs(dx) < 2.5, abs(dy) < 2.5 else { return nil }
        return NSPoint(x: dx, y: dy)
    }

    private static let watched = NSHashTable<NSWindow>.weakObjects()
    private static let clips = NSHashTable<NSClipView>.weakObjects()
    private static var observations: [NSKeyValueObservation] = []
    private static var fixing = false

    /// The text field a field editor is editing: its delegate, or the field it
    /// sits in (SwiftUI's field editor has no delegate).
    public static func field(of editor: NSTextView) -> NSTextField? {
        guard editor.isFieldEditor else { return nil }
        if let f = editor.delegate as? NSTextField { return f }
        return sequence(first: editor.superview, next: { $0?.superview }).lazy.compactMap { $0 as? NSTextField }.first
    }

    /// Aligns whenever the window's first responder changes.
    public static func watch(_ window: NSWindow?) {
        guard let window, !watched.contains(window) else { return }
        watched.add(window)
        observations.append(window.observe(\.firstResponder, options: [.new]) { w, _ in
            MainActor.assumeIsolated { align(in: w) }
            // Again once the field editor has been laid out in its place.
            DispatchQueue.main.async { MainActor.assumeIsolated { align(in: w) } }
        })
    }

    /// Puts the window's field editor back where the field's cell draws its
    /// text, and keeps it there as the clip view or the editor moves.
    public static func align(in window: NSWindow?) {
        guard let window, let editor = window.firstResponder as? NSTextView, field(of: editor) != nil,
              let clip = editor.superview as? NSClipView else { return }
        if !clips.contains(clip) {
            clips.add(clip)
            clip.postsBoundsChangedNotifications = true
            editor.postsFrameChangedNotifications = true
            let nc = NotificationCenter.default
            nc.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: nil) { [weak clip] _ in
                MainActor.assumeIsolated { if let clip { fix(clip) } }
            }
            nc.addObserver(forName: NSView.frameDidChangeNotification, object: editor, queue: nil) { [weak clip] _ in
                MainActor.assumeIsolated { if let clip { fix(clip) } }
            }
        }
        fix(clip)
    }

    private static func fix(_ clip: NSClipView) {
        guard !fixing, let editor = clip.documentView as? NSTextView ?? clip.subviews.first as? NSTextView,
              let field = sequence(first: clip.superview, next: { $0?.superview }).lazy.compactMap({ $0 as? NSTextField }).first,
              let cell = field.cell else { return }
        // Only while all the text shows: a field that scrolls keeps the caret in view its own way.
        guard editor.frame.height <= clip.bounds.height + 0.5, editor.frame.width <= clip.bounds.width + 0.5 else { return }
        let want = cell.titleRect(forBounds: field.bounds)
        let at = field.convert(editor.bounds.origin, from: editor)
        let wantTop = NSPoint(x: want.minX, y: field.isFlipped == editor.isFlipped ? want.minY : want.maxY)
        guard let d = correction(at: at, want: wantTop) else { return }
        // Field units to clip view units (they differ only if the clip view is scaled).
        let k = clip.bounds.height / max(0.001, clip.convert(clip.bounds, to: field).height)
        let flip: CGFloat = field.isFlipped == clip.isFlipped ? 1 : -1
        fixing = true
        defer { fixing = false }
        clip.setBoundsOrigin(NSPoint(x: clip.bounds.minX + d.x * k, y: clip.bounds.minY + d.y * k * flip))
    }
}
