///|
/// Half-open dirty interval [start, old_end) -> [start, end). Source
/// offsets, including those in Limits, are absolute UTF-16 indices.
priv struct Change {
  old : String
  source : String
  start : Int32
  old_end : Int32
  end : Int32
  shift : Int32
  mut scanned : Int32
}

///|
fn changed_region(old : String, source : String) -> Change {
  let mut start = 0
  let limit = old.length().min(source.length())
  while start < limit && old[start] == source[start] {
    start += 1
  }
  start = boundary(old, start)
  let mut i = old.length()
  let mut j = source.length()
  while i > start && j > start && old[i - 1] == source[j - 1] {
    i -= 1
    j -= 1
  }
  if boundary(old, i) < i {
    i += 1
    j += 1
  }
  {
    old,
    source,
    start,
    old_end: i,
    end: j,
    shift: source.length() - old.length(),
    scanned: 0,
  }
}

///|
/// Absolute spans can only be shared verbatim if they keep their offsets.
/// Keep glyph strings even when an insertion shifts a whole subtree.
fn Layout::shifted(t : Layout, by : Int32) -> Layout {
  if by == 0 {
    return t
  }
  let shape : Shape = match t.shape {
    Glyph(_, _) => t.shape
    Row(a) => Row(a.map(v => v.shifted(by)))
    Fraction(a, b) => Fraction(a.shifted(by), b.shifted(by))
    Radical(b, i) => Radical(b.shifted(by), i.map(v => v.shifted(by)))
    Script(b, h) => Script(b.shifted(by), h)
    Group(b) => Group(b.shifted(by))
    Limits(symbol, end, scripts) =>
      Limits(symbol, end + by, scripts.map(v => v.shifted(by)))
    Cases(rows) =>
      Cases(rows.map(row => (row.0.shifted(by), row.1.shifted(by))))
  }
  { start: t.start + by, end: t.end + by, shape, }
}

///|
fn first_after(items : Array[Layout], at : Int32) -> Int32 {
  let mut lo = 0
  let mut hi = items.length()
  while lo < hi {
    let mid = (lo + hi) / 2
    if items[mid].end <= at {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  lo
}

///|
/// No lexical lookahead can cross an unchanged, complete one-character
/// operator at this row depth. '<' and '>' can still acquire an '='.
fn restart_after(t : Layout) -> Bool {
  if t.end - t.start != 1 {
    return false
  }
  match t.shape {
    Glyph(Operator, _) | Glyph(Relation, "=") | Glyph(Delimiter, _) => true
    _ => false
  }
}

///|
/// Only descend through paired delimiters that surround the whole edit.
/// A displaced closing delimiter invalidates the fast path. An unbraced
/// argument, case alignment, or limit attachment is owned by its parent.
fn Change::nested(c : Change, t : Layout, depth : Int32) -> Layout? {
  fn inside(b : Layout, open : Char, close : Char) -> Layout? {
    if b.start <= c.start &&
      b.end >= c.old_end &&
      b.shape is Row(_) &&
      b.start > 0 &&
      c.old.get_char(b.start - 1) == Some(open) &&
      c.old.get_char(b.end) == Some(close) {
      c.repair(b, Some(close), depth + 1)
    } else {
      None
    }
  }
  let shape : Shape = match t.shape {
    Fraction(a, b) =>
      match inside(a, '{', '}') {
        Some(v) => Fraction(v, b.shifted(c.shift))
        None => {
          guard inside(b, '{', '}') is Some(v) else { return None }
          Fraction(a, v)
        }
      }
    Group(b) => {
      guard inside(b, '{', '}') is Some(v) else { return None }
      Group(v)
    }
    Script(b, high) => {
      guard inside(b, '{', '}') is Some(v) else { return None }
      Script(v, high)
    }
    Radical(b, i) =>
      if i is Some(d) && inside(d, '[', ']') is Some(v) {
        Radical(b.shifted(c.shift), Some(v))
      } else {
        guard inside(b, '{', '}') is Some(v) else { return None }
        Radical(v, i)
      }
    _ => return None
  }
  Some({ ..t, end: t.end + c.shift, shape, })
}

///|
/// At a common atom boundary in the untouched suffix the only backwards
/// dependency is begins_word. Require the same preceding character class.
/// Closing a different row never qualifies as synchronization.
fn Change::repair(
  c : Change,
  row : Layout,
  stop : Char?,
  depth : Int32,
) -> Layout? {
  guard row.shape is Row(items) else { return None }
  // Bound failed nested restarts when a paste removes several braces.
  if c.scanned > c.source.length() {
    return None
  }
  let end = row.end + c.shift
  let at = first_after(items, c.start)
  let out : Array[Layout] = Array(capacity=items.length() + 1)
  fn finish(tail : Int32) -> Layout {
    for k = tail; k < items.length(); k = k + 1 {
      out.push(items[k].shifted(c.shift))
    }
    { start: row.start, end, shape: Row(out), }
  }
  if at < items.length() &&
    items[at].start < c.start &&
    c.old_end < items[at].end &&
    c.nested(items[at], depth) is Some(patched) {
    for i = 0; i < at; i = i + 1 {
      out.push(items[i])
    }
    out.push(patched)
    return Some(finish(at + 1))
  }
  let mut first = at
  while first > 0 && !restart_after(items[first - 1]) {
    first -= 1
  }
  for i = 0; i < first; i = i + 1 {
    out.push(items[i])
  }
  let start = if first == 0 { row.start } else { items[first - 1].end }
  let r : Reader = { s: c.source, pos: start, }
  let mut tail = first_after(items, c.old_end)
  while r.pos < end && r.peek() != stop {
    if r.pos >= c.end {
      let old = r.pos - c.shift
      while tail < items.length() && items[tail].start < old {
        tail += 1
      }
      if tail < items.length() &&
        items[tail].start == old &&
        (
          r.pos > c.end ||
          is_letter_before(c.old, old) == is_letter_before(c.source, r.pos)
        ) {
        c.scanned += r.pos - start
        return Some(finish(tail))
      }
    }
    out.push(r.read_atom(depth))
  }
  c.scanned += r.pos - start
  if r.pos != end || r.peek() != stop {
    return None
  }
  Some(finish(items.length()))
}

///|
fn is_letter_before(s : String, at : Int32) -> Bool {
  at > 0 && s.get_char(at - 1) is Some(ch) && ch.is_ascii_alphabetic()
}

///|
fn Change::same_index(c : Change) -> Bool {
  // Digit substitutions preserve slots, except that the 2 of atan2
  // joins the preceding letters into a single named function.
  if c.shift != 0 {
    return false
  }
  for i = c.start; i < c.end; i = i + 1 {
    if i >= 4 &&
      c.source.get_char(i - 4) == Some('a') &&
      part(c.source, i - 4, i) == "atan" {
      return false
    }
    guard c.old.get_char(i) is Some(x) &&
      x.is_ascii_digit() &&
      c.source.get_char(i) is Some(y) &&
      y.is_ascii_digit() else {
      return false
    }
  }
  true
}
