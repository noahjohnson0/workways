// fit.swift <art.txt> [out.txt] [preview.png]
// Re-space monospace ASCII art so it stays aligned in iMessage, which draws bubbles in SF (proportional):
// iPhone at 17 pt, Mac Messages at 13 pt (com.apple.MobileSMS BalloonTextFontSize). Widths don't scale linearly
// between the two sizes, so every gap is filled with the mix of Unicode spaces that minimizes the worse error of both.
//   tokens: bars (runs of '|'), rules (3+ '-' or '_', redrawn to the slot length), text (words joined by single
//   spaces), gaps (all other spaces). Each non-gap token starts at column * cw (cw: widest per-char width of any
//   text run, per size). The last token on the widest lines is right-aligned, so the right border is straight.
// Prints the right-edge spread at both sizes (px); under ~2.5 px is invisible.
import AppKit
let a = CommandLine.arguments
guard a.count >= 2 else { print("usage: fit.swift <art.txt> [out.txt] [preview.png]"); exit(1) }
let f17 = NSFont.systemFont(ofSize: 17), f13 = NSFont.systemFont(ofSize: 13)
func w(_ s: String) -> CGFloat { (s as NSString).size(withAttributes: [.font: f17]).width }
func w13(_ s: String) -> CGFloat { (s as NSString).size(withAttributes: [.font: f13]).width }
let sw = (["\u{2003}", "\u{2002}", "\u{2007}", "\u{2004}", " ", "\u{205F}", "\u{2005}", "\u{202F}", "\u{2008}",
           "\u{2006}", "\u{2009}", "\u{200A}"] as [Character]).map { (c: $0, w: w(String($0)), w13: w13(String($0))) }
  .sorted { $0.w > $1.w }
func fill(_ x: CGFloat, _ x13: CGFloat, _ cur: String) -> String {
  var g17 = x - w(cur), g13 = x13 - w13(cur), out = ""
  if g17 <= 0.3 && g13 <= 0.3 { return "" }
  while g17 > sw[0].w * 2 { out.append(sw[0].c); g17 -= sw[0].w; g13 -= sw[0].w13 }
  var best = (err: CGFloat.infinity, s: "")
  func go(_ k: Int, _ a: CGFloat, _ b: CGFloat, _ acc: String) {
    let e = max(abs(a), abs(b) * 17 / 13); if e < best.err { best = (e, acc) }
    if k == sw.count || (a < -1 && b < -1) { return }
    for n in 0...3 { go(k + 1, a - CGFloat(n) * sw[k].w, b - CGFloat(n) * sw[k].w13, acc + String(repeating: sw[k].c, count: n)) }
  }
  go(0, g17, g13, "")
  return out + best.s
}
enum Kind { case bar, rule, word, glyph }
struct Tok { let kind: Kind; let col: Int; let s: String }
// bar: run of '|'. rule: 3+ '-', '_', '=' (redrawn to slot length). word: starts with a letter or digit (or one
// opening mark right before one), runs over non-space chars and single spaces that lead into another letter/digit.
// glyph: any other char, alone in its own cell and centred there, so drawings keep their shape.
func tokens(_ l: String) -> [Tok] {
  let c = Array(l); var t: [Tok] = []; var i = 0
  func an(_ k: Int) -> Bool { k < c.count && (c[k].isLetter || c[k].isNumber) }
  while i < c.count {
    let ch = c[i]
    if ch == " " { i += 1; continue }
    if ch == "|" { var j = i; while j < c.count && c[j] == "|" { j += 1 }; t.append(Tok(kind: .bar, col: i, s: String(c[i..<j]))); i = j; continue }
    if "-_=.".contains(ch) {
      var j = i; while j < c.count && c[j] == ch { j += 1 }
      if j - i >= 3 { t.append(Tok(kind: .rule, col: i, s: String(c[i..<j]))); i = j; continue }
    }
    if an(i) || ("(\"'[$#@~".contains(ch) && an(i + 1)) {
      var j = i + 1
      while j < c.count && c[j] != "|" {
        if c[j] == " " { if an(j + 1) || (j + 2 < c.count && "(\"'[".contains(c[j+1]) && an(j + 2)) { j += 1; continue } else { break } }
        if "-_=.".contains(c[j]) && j + 2 < c.count && c[j+1] == c[j] && c[j+2] == c[j] { break }
        j += 1
      }
      t.append(Tok(kind: .word, col: i, s: String(c[i..<j]))); i = j; continue
    }
    t.append(Tok(kind: .glyph, col: i, s: String(ch))); i += 1
  }
  return t
}
let lines = try! String(contentsOfFile: a[1], encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false)
  .map { String($0).replacingOccurrences(of: "\t", with: "    ") }
let toks = lines.map(tokens)
var cw = w("|"), cw13 = w13("|")
for l in toks { for t in l where t.kind == .word && t.s.count >= 3 {
  cw = max(cw, w(t.s) / CGFloat(t.s.count)); cw13 = max(cw13, w13(t.s) / CGFloat(t.s.count)) } }
for l in toks { for t in l where t.kind == .glyph || t.kind == .bar { cw = max(cw, w(String(t.s.first!))); cw13 = max(cw13, w13(String(t.s.first!))) } }
let maxEnd = toks.compactMap { $0.last.map { $0.col + $0.s.count } }.max() ?? 0
var out: [String] = []
for l in toks {
  var s = ""
  for (k, t) in l.enumerated() {
    let right = k == l.count - 1 && t.col + t.s.count == maxEnd && t.kind != .rule && maxEnd > 0
    let ctr = t.kind == .glyph && !right
    let x = right ? CGFloat(t.col + t.s.count) * cw - w(t.s) : CGFloat(t.col) * cw + (ctr ? (cw - w(t.s)) / 2 : 0)
    let x13 = right ? CGFloat(t.col + t.s.count) * cw13 - w13(t.s) : CGFloat(t.col) * cw13 + (ctr ? (cw13 - w13(t.s)) / 2 : 0)
    s += fill(x, x13, s)
    if t.kind == .rule { let ch = String(t.s.first!)
      // as many as fit the slot at both sizes, so the next token never has to be pulled back
      let n = min(Int((CGFloat(t.s.count) * cw / w(ch)).rounded(.down)), Int((CGFloat(t.s.count) * cw13 / w13(ch)).rounded(.down)))
      s += String(repeating: ch, count: max(1, n)) }
    else { s += t.s }
  }
  out.append(s)
}
let result = out.joined(separator: "\n")
if a.count >= 3 { try! result.write(toFile: a[2], atomically: true, encoding: .utf8) } else { print(result) }
if a.count >= 4 {   // preview as a blue bubble at both sizes, side by side
  let parts = [f17, f13].map { NSAttributedString(string: result, attributes: [.font: $0, .foregroundColor: NSColor.white]) }
  let sizes = parts.map { $0.boundingRect(with: NSSize(width: 4000, height: 6000), options: [.usesLineFragmentOrigin]).size }
  let img = NSImage(size: NSSize(width: sizes[0].width + sizes[1].width + 100, height: max(sizes[0].height, sizes[1].height) + 40))
  img.lockFocus(); NSColor(red: 0.04, green: 0.4, blue: 1, alpha: 1).setFill(); NSRect(origin: .zero, size: img.size).fill()
  parts[0].draw(at: NSPoint(x: 20, y: 20)); parts[1].draw(at: NSPoint(x: sizes[0].width + 80, y: 20)); img.unlockFocus()
  try! NSBitmapImageRep(data: img.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3]))
}
for (name, f) in [("iphone 17pt", f17), ("mac 13pt", f13)] {
  let xs = out.compactMap { l -> CGFloat? in let x = (l as NSString).size(withAttributes: [.font: f]).width; return x > 0 ? x : nil }
  let ends = out.enumerated().filter { tokens(lines[$0.offset]).last.map { $0.col + $0.s.count } == maxEnd }.map { ($0.element as NSString).size(withAttributes: [.font: f]).width }
  if ProcessInfo.processInfo.environment["FIT_DEBUG"] != nil {
    var msg = name + " ends:"
    for e in ends { msg += " " + String(format: "%.1f", Double(e)) }
    FileHandle.standardError.write((msg + "\n").data(using: .utf8)!)
  }
  FileHandle.standardError.write("\(name): right edge spread \(String(format: "%.1f", (ends.max() ?? 0) - (ends.min() ?? 0))) px over \(ends.count) lines, width \(Int(xs.max() ?? 0)) px\n".data(using: .utf8)!)
}
// iPhone bubbles wrap long lines. Estimate: about 265 pt of 17 pt text on a 393 pt wide iPhone (bubble is ~3/4 of
// the screen minus its padding). Not measured on device; trust a screenshot over this number.
let phoneMax: CGFloat = 265
let width17 = out.map { ($0 as NSString).size(withAttributes: [.font: f17]).width }.max() ?? 0
if width17 > phoneMax {
  FileHandle.standardError.write("WARN: \(Int(width17)) pt wide at 17 pt, over ~\(Int(phoneMax)) pt: lines will wrap on an iPhone. Keep art to ~\(Int(phoneMax / cw)) columns (cell is \(String(format: "%.1f", Double(cw))) pt).\n".data(using: .utf8)!)
}
