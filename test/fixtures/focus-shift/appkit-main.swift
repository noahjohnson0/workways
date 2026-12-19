// Runs FocusShiftCheck against a plain NSTextField, the same field with
// FieldEditorAlign, and a field whose editing rect is 2 pt lower than its
// drawing rect (a synthetic focus shift). Prints the reports. Exit 0 if the
// plain field passes at zoom 1 and the shifted field fails; exit 1 otherwise.
// The plain and aligned fields at fractional zooms are reported, not asserted:
// that is the AppKit rounding, and how far it moves depends on the macOS
// version and the display scale.
// Built and run by test/focus-shift.test.sh.
import AppKit

final class ShiftedCell: NSTextFieldCell {
    override func select(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText,
                         delegate: Any?, start selStart: Int, length selLength: Int) {
        super.select(withFrame: rect.offsetBy(dx: 0, dy: 2), in: controlView, editor: textObj,
                     delegate: delegate, start: selStart, length: selLength)
    }
    override func edit(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText,
                       delegate: Any?, event: NSEvent?) {
        super.edit(withFrame: rect.offsetBy(dx: 0, dy: 2), in: controlView, editor: textObj,
                   delegate: delegate, event: event)
    }
}

@MainActor func field(_ placeholder: String, _ ink: NSColor, shifted: Bool) -> NSView {
    let f = NSTextField(frame: .zero)
    if shifted { f.cell = ShiftedCell(textCell: "") ; f.isEditable = true; f.isBezeled = true }
    let font = NSFont.systemFont(ofSize: 13)
    f.font = font
    f.textColor = ink
    f.placeholderAttributedString = NSAttributedString(
        string: placeholder, attributes: [.foregroundColor: ink, .font: font])
    return f
}

@MainActor func run() -> Int32 {
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)
    let size = NSSize(width: 240, height: 22)
    let text = "Message the agent"

    let plainUnit = FocusShiftCheck.run(size: size, text: text, zooms: [1], offsets: [.zero]) {
        field($0, $1, shifted: false)
    }
    let plainAll = FocusShiftCheck.run(size: size, text: text) { field($0, $1, shifted: false) }
    let aligned = FocusShiftCheck.run(size: size, text: text, focus: { view, window in
        _ = window.makeFirstResponder(view)
        FieldEditorAlign.align(in: window)
    }) { field($0, $1, shifted: false) }
    let shifted = FocusShiftCheck.run(size: size, text: text, zooms: [1], offsets: [.zero]) {
        field($0, $1, shifted: true)
    }
    print("plain NSTextField, zoom 1:        \(plainUnit.report)")
    print("plain NSTextField, all zooms:     \(plainAll.report)")
    print("FieldEditorAlign, all zooms:      \(aligned.report)")
    print("shifted editing rect, zoom 1:     \(shifted.report)")
    if ProcessInfo.processInfo.environment["FOCUS_SHIFT_VERBOSE"] != nil {
        for s in plainUnit.samples + shifted.samples {
            print(s.state, s.frame, s.ink.map { "\($0.top) \($0.bottom) \($0.left)" } ?? "nil")
        }
    }
    let ok = plainUnit.failures.isEmpty && !shifted.failures.isEmpty
        && plainUnit.samples.allSatisfy { $0.ink != nil }
    return ok ? 0 : 1
}

@main struct FocusShiftAppKitTest {
    @MainActor static func main() { exit(run()) }
}
