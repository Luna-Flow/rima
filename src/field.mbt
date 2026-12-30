///|
#derive(Eq)
priv struct Snapshot {
  source : String
  anchor : Int32
  head : Int32
  anchor_owner : Int32
  focus_owner : Int32
}

///|
/// A field is a value. Moving the cursor reuses both the layout and the
/// position index. Raw selection offsets stay compatible with HTML inputs.
#derive(Eq)
pub struct Field {
  source : String
  tree : Layout
  anchor : Int32
  head : Int32
  priv stops : Array[Stop]
  priv slots : Array[Slot]
  priv anchor_stop : Int32
  priv focus_stop : Int32
  priv past : Array[Snapshot]
  priv future : Array[Snapshot]
}

///|
fn make_field(
  state : Snapshot,
  past : Array[Snapshot],
  future : Array[Snapshot],
  previous? : Field,
) -> Field {
  let (tree, reuse) = match previous {
    Some(f) => {
      let patch = changed_region(f.source, state.source)
      match patch.repair(f.tree, None, 0) {
        Some(t) => (t, patch.same_index())
        None => (layout(state.source), false)
      }
    }
    None => (layout(state.source), false)
  }
  let (stops, slots) = if reuse && previous is Some(f) {
    (f.stops, f.slots)
  } else {
    index_tree(tree, state.source)
  }
  let head = locate(stops, state.head, state.focus_owner)
  let anchor = if state.anchor == state.head &&
    state.anchor_owner == state.focus_owner {
    head
  } else {
    locate(stops, state.anchor, state.anchor_owner)
  }
  {
    source: state.source,
    tree,
    anchor: state.anchor,
    head: state.head,
    anchor_stop: anchor,
    focus_stop: head,
    stops,
    slots,
    past,
    future,
  }
}

///|
pub fn Field::new(source : String) -> Field {
  let n = source.length()
  make_field(
    { source, anchor: n, head: n, anchor_owner: 0, focus_owner: 0, },
    [],
    [],
  )
}

///|
pub fn Field::latex(self : Field) -> String {
  to_latex(self.source)
}

///|
pub fn Field::select(self : Field, anchor : Int32, head : Int32) -> Field {
  self.hit(anchor, -1).hit(head, -1, selecting=true)
}

///|
pub fn Field::place(
  self : Field,
  head : Int32,
  selecting~ : Bool = false,
) -> Field {
  self.hit(head, -1, selecting~)
}

///|
pub fn Field::range(self : Field) -> (Int32, Int32) {
  if self.anchor <= self.head {
    (self.anchor, self.head)
  } else {
    (self.head, self.anchor)
  }
}

///|
pub fn Field::selected(self : Field) -> String {
  let (a, b) = self.range()
  part(self.source, a, b)
}

///|
pub fn Field::can_undo(self : Field) -> Bool {
  !self.past.is_empty()
}

///|
pub fn Field::can_redo(self : Field) -> Bool {
  !self.future.is_empty()
}

///|
fn Field::snapshot(self : Field) -> Snapshot {
  {
    source: self.source,
    anchor: self.anchor,
    head: self.head,
    anchor_owner: self.stops[self.anchor_stop].owner,
    focus_owner: self.active_slot(),
  }
}

///|
fn remember(history : Array[Snapshot], state : Snapshot) -> Array[Snapshot] {
  // Bound retained source, including large pastes. Rebuild layout lazily
  // when that revision is restored instead of retaining all old trees.
  let mut left = history.length()
  let mut units = state.source.length()
  while left > 0 && history.length() - left < 63 {
    units += history[left - 1].source.length()
    if units > 65536 {
      break
    }
    left -= 1
  }
  let next = history[left:].to_owned()
  next.push(state)
  next
}

///|
pub fn Field::undo(self : Field) -> Field {
  match self.past.last() {
    None => self
    Some(state) =>
      make_field(
        state,
        self.past[:self.past.length() - 1].to_owned(),
        remember(self.future, self.snapshot()),
        previous=self,
      )
  }
}

///|
pub fn Field::redo(self : Field) -> Field {
  match self.future.last() {
    None => self
    Some(state) =>
      make_field(
        state,
        remember(self.past, self.snapshot()),
        self.future[:self.future.length() - 1].to_owned(),
        previous=self,
      )
  }
}

///|
/// Adopt a value from IME completion or an external editor as one change.
pub fn Field::replace(
  self : Field,
  source : String,
  anchor : Int32,
  head : Int32,
) -> Field {
  if self.source == source {
    return self.select(anchor, head)
  }
  make_field(
    {
      source,
      anchor: boundary(source, anchor),
      head: boundary(source, head),
      anchor_owner: -1,
      focus_owner: -1,
    },
    remember(self.past, self.snapshot()),
    [],
    previous=self,
  )
}

///|
fn Field::splice(
  self : Field,
  a : Int32,
  b : Int32,
  text : String,
  offset : Int32,
) -> Field {
  let s = self.source
  let slot = self.slots[self.active_slot()]
  // A bare argument consumes one TeX atom. Materialize its braces only
  // when editing that argument, and include the change in the same undo.
  if slot.form != Bound && a >= slot.start && b <= slot.end {
    let (open, close) = match slot.form {
      Raised => ("^{", "}")
      Missing(before, after) =>
        (if before { "{}{" } else { "{" }, if after { "}{}" } else { "}" })
      _ => ("{", "}")
    }
    let content = if slot.form == Raised {
      if s.get_char(slot.start) == Some('²') {
        "2"
      } else {
        "3"
      }
    } else {
      part(s, slot.start, slot.end)
    }
    let left = part(content, 0, a - slot.start)
    let right = part(content, b - slot.start, content.length())
    let next = part(s, 0, slot.start) +
      open +
      left +
      text +
      right +
      close +
      part(s, slot.end, s.length())
    let cursor = a + open.length() + offset
    return self.replace(next, cursor, cursor).structured()
  }
  if a == b && !text.is_empty() && self.focus_stop > 0 {
    let prev = self.stops[self.focus_stop - 1]
    let child = self.slots[prev.owner]
    if prev.at == a &&
      child.form == Atom &&
      child.parent == self.active_slot() &&
      text.get_char(0) is Some(ch) &&
      (ch.is_ascii_alphabetic() || ch.is_ascii_digit() || ch == '.') {
      // Keep an outside insertion separate even for a consumer whose
      // number lexer would otherwise read x^23 as one long exponent.
      let next = part(s, 0, child.start) +
        "{" +
        part(s, child.start, a) +
        "}" +
        text +
        part(s, b, s.length())
      return self.replace(next, a + 2 + offset, a + 2 + offset).structured()
    }
  }
  let next = part(s, 0, a) + text + part(s, b, s.length())
  self.replace(next, a + offset, a + offset).structured()
}

///|
pub fn Field::insert(self : Field, text : String) -> Field {
  let (a, b) = self.range()
  self.splice(a, b, text, text.length())
}

///|
/// '#@' inserts the current selection. '#?' sets an insertion point (the
/// first one wins). The selection is never scanned as a template itself.
pub fn Field::template(self : Field, pattern : String) -> Field {
  let (a, b) = self.range()
  let selected = self.selected()
  let out = StringBuilder()
  let mut cursor = -1
  let mut pos = 0
  let mut i = 0
  while i < pattern.length() {
    let c = pattern.get_char(i).unwrap()
    if c == '#' && pattern.get_char(i + 1) == Some('@') {
      out.write_string(selected)
      pos += selected.length()
      i += 2
    } else if c == '#' && pattern.get_char(i + 1) == Some('?') {
      if cursor < 0 {
        cursor = pos
      }
      i += 2
    } else {
      out.write_char(c)
      pos += if c.is_bmp() { 1 } else { 2 }
      i = following(pattern, i)
    }
  }
  self.splice(a, b, out.to_string(), if cursor < 0 { pos } else { cursor })
}

///|
fn Field::neighbor(self : Field, forward : Bool) -> Int32 {
  if forward {
    (self.focus_stop + 1).min(self.stops.length() - 1)
  } else {
    (self.focus_stop - 1).max(0)
  }
}

///|
pub fn Field::step(
  self : Field,
  forward : Bool,
  selecting~ : Bool = false,
) -> Field {
  if !selecting && self.head != self.anchor {
    let i = if (self.head > self.anchor) == forward {
      self.focus_stop
    } else {
      self.anchor_stop
    }
    return self.move_to(i, false)
  }
  let mut i = self.neighbor(forward)
  if selecting &&
    (
      (forward && self.focus_stop < self.anchor_stop) ||
      (!forward && self.focus_stop > self.anchor_stop)
    ) {
    // Shrinking a structural selection must cross the same object atomically.
    while i != self.anchor_stop && self.stops[i].owner != self.active_slot() {
      i += if forward { 1 } else { -1 }
    }
  }
  self.move_to(i, selecting)
}

///|
/// Tab visits structural arguments. None means the host should keep normal
/// keyboard navigation, including leaving the editor.
pub fn Field::tab(self : Field, backward~ : Bool = false) -> Field? {
  let a = self.focus_stop.min(self.anchor_stop)
  let b = self.focus_stop.max(self.anchor_stop)
  let owner = self.active_slot()
  for i = (if backward { self.slots.length() - 1 } else { 1 })
      i >= 1 && i < self.slots.length()
      i = i + (if backward { -1 } else { 1 }) {
    let t = self.slots[i]
    if (backward && t.last < a) || (!backward && t.first > b) {
      return Some(self.move_to(t.first, false).move_to(t.last, true))
    }
  }
  if !backward && owner != 0 && b < self.stops.length() - 1 {
    return Some(self.move_to(self.stops.length() - 1, false))
  }
  None
}

///|
/// Paste, IME commits and native cuts enter as a replacement of the current
/// selection. Keep the slot affinity when the underlying input omits braces.
pub fn Field::adopt(self : Field, source : String, at : Int32) -> Field {
  if self.source == source && self.head == at && self.anchor == at {
    return self
  }
  let (l, r) = self.range()
  if at >= l &&
    at <= source.length() &&
    boundary(source, l) == l &&
    boundary(source, at) == at &&
    self.source.length() - r == source.length() - at &&
    source[:l] == self.source[:l] &&
    source[at:] == self.source[r:] {
    return self.insert(part(source, l, at))
  }
  self.replace(source, at, at).structured()
}
