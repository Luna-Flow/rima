///|
/// The same UTF-16 offset may be the end of a bare exponent, the end of
/// its containing numerator, or the beginning of the next argument. Order
/// positions by a walk of the editable rows. Never deduplicate across rows.
#derive(Eq)
priv struct Stop {
  at : Int32
  owner : Int32
}

///|
#derive(Eq)
priv enum Envelope {
  Bound
  Atom
  Raised
  Missing(Bool, Bool)
}

///|
#derive(Eq)
priv struct Slot {
  start : Int32
  end : Int32
  kind : String
  form : Envelope
  parent : Int32
  first : Int32
  mut last : Int32
}

///|
fn envelope(s : String, body : Layout, start : Int32) -> Envelope {
  if body.start == start && s.get_char(start) is Some('²' | '³') {
    return Raised
  }
  if body.shape is Row(_) {
    if body.start == body.end &&
      (body.start == 0 || s.get_char(body.start - 1) != Some('{')) {
      return Missing(false, false)
    }
    return Bound
  }
  Atom
}

///|
fn index_tree(tree : Layout, s : String) -> (Array[Stop], Array[Slot]) {
  let stops : Array[Stop] = []
  let slots : Array[Slot] = []
  fn mark(n : Int32, owner : Int32) {
    if stops.last() is Some(prev) && prev.at == n && prev.owner == owner {
      return
    }
    stops.push({ at: n, owner, })
  }
  fn visit(t : Layout, owner : Int32) {
    fn slot(body : Layout, kind : String, form : Envelope) {
      let id = slots.length()
      slots.push({
        start: body.start,
        end: body.end,
        kind,
        form,
        parent: owner,
        first: stops.length(),
        last: 0,
      })
      visit(body, id)
      slots[id].last = stops.length() - 1
    }
    fn script(body : Layout, start : Int32, high : Bool, limit : Bool) {
      let kind = if limit {
        if high {
          "upper"
        } else {
          "lower"
        }
      } else if high {
        "superscript"
      } else {
        "subscript"
      }
      slot(body, kind, envelope(s, body, start))
    }
    mark(t.start, owner)
    match t.shape {
      Glyph(_, _) => ()
      Row(items) =>
        for item in items {
          visit(item, owner)
        }
      Limits(_, _, scripts) =>
        for item in scripts {
          if item.shape is Script(body, high) {
            script(body, item.start, high, true)
          }
        }
      Cases(rows) =>
        for (value, condition) in rows {
          slot(value, "case-value", Bound)
          slot(condition, "case-condition", Bound)
        }
      Fraction(a, b) => {
        let af = envelope(s, a, t.start)
        let bf = envelope(s, b, t.start)
        if af is Missing(_, _) && bf is Missing(_, _) {
          slot(a, "numerator", Missing(false, true))
          slot(b, "denominator", Missing(true, false))
        } else {
          slot(a, "numerator", af)
          slot(b, "denominator", bf)
        }
      }
      Radical(body, index) => {
        if index is Some(i) {
          slot(i, "degree", Bound)
        }
        slot(body, "radicand", envelope(s, body, t.start))
      }
      Script(body, high) => script(body, t.start, high, false)
      Group(body) => slot(body, "group", Bound)
    }
    mark(t.end, owner)
  }
  slots.push({
    start: 0,
    end: s.length(),
    kind: "formula",
    form: Bound,
    parent: -1,
    first: 0,
    last: 0,
  })
  visit(tree, 0)
  slots[0].last = stops.length() - 1
  (stops, slots)
}

///|
/// Pointer hits carry a row. For raw offsets, prefer the outer boundary.
/// A raw offset inside a command snaps to the nearest rendered boundary.
fn locate(stops : Array[Stop], at : Int32, owner : Int32) -> Int32 {
  let mut lo = 0
  let mut hi = stops.length()
  while lo < hi {
    let mid = (lo + hi) / 2
    if stops[mid].at < at {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  if lo >= stops.length() {
    return stops.length() - 1
  }
  if lo > 0 && at - stops[lo - 1].at < stops[lo].at - at {
    lo -= 1
    while lo > 0 && stops[lo - 1].at == stops[lo].at {
      lo -= 1
    }
  }
  let mut found = lo
  for i = lo; i < stops.length() && stops[i].at == stops[lo].at; i = i + 1 {
    if stops[i].owner == owner {
      return i
    }
    if stops[i].owner < stops[found].owner {
      found = i
    }
  }
  found
}

///|
/// Logical position, including both sides of a shared source boundary.
pub fn Field::position(self : Field) -> Int32 {
  self.focus_stop
}

///|
pub fn Field::active_slot(self : Field) -> Int32 {
  self.stops[self.focus_stop].owner
}

///|
pub fn Field::slot_kind(self : Field, id : Int32) -> String {
  if id >= 0 && id < self.slots.length() {
    self.slots[id].kind
  } else {
    "formula"
  }
}

///|
pub fn Field::context(self : Field) -> String {
  self.slot_kind(self.active_slot())
}

///|
fn Field::move_to(self : Field, i : Int32, selecting : Bool) -> Field {
  let mut left = if selecting { self.anchor_stop.min(i) } else { i }
  let mut right = if selecting { self.anchor_stop.max(i) } else { i }
  // Both ends of a structural selection live in one row. Extending into
  // another slot selects the whole intervening object, never a bare brace.
  while self.stops[left].owner != self.stops[right].owner {
    let l = self.stops[left].owner
    let r = self.stops[right].owner
    if l > r {
      left = self.slots[l].first - 1
      while left > 0 && self.stops[left].owner != self.slots[l].parent {
        left -= 1
      }
    } else {
      right = self.slots[r].last + 1
      while right < self.stops.length() - 1 &&
            self.stops[right].owner != self.slots[r].parent {
        right += 1
      }
    }
  }
  let (a, b) = if selecting && i < self.anchor_stop {
    (right, left)
  } else {
    (left, right)
  }
  {
    ..self,
    anchor: self.stops[a].at,
    head: self.stops[b].at,
    anchor_stop: a,
    focus_stop: b,
  }
}

///|
pub fn Field::hit(
  self : Field,
  offset : Int32,
  slot : Int32,
  selecting~ : Bool = false,
) -> Field {
  let i = locate(self.stops, boundary(self.source, offset), slot)
  self.move_to(i, selecting)
}

///|
/// A raw edit can finish inside a collapsed command. Its visual counterpart
/// is the nearest complete stop in the structured layout.
pub fn Field::caret_offset(self : Field) -> Int32 {
  self.stops[self.focus_stop].at
}

///|
/// Map a selection in raw LaTeX back to legal presentation boundaries.
pub fn Field::structured(self : Field) -> Field {
  self.move_to(self.focus_stop, true)
}

///|
/// An internal row projects onto the surrounding object at its left/right
/// edge. Skip a sibling such as the denominator when finding that edge.
fn Field::outside(self : Field, owner : Int32, right : Bool) -> Int32 {
  let t = self.slots[owner]
  let mut p = if right { t.last + 1 } else { t.first - 1 }
  while self.stops[p].owner != t.parent {
    p += if right { 1 } else { -1 }
  }
  p
}

///|
/// Prefer the adjacent object, then the other slot of the same construct.
/// Preserve the horizontal ordinal in a row, clamping to its last position.
pub fn Field::vertical(self : Field, up : Bool) -> Field? {
  let owner = self.active_slot()
  let current = self.slots[owner]
  let i = self.focus_stop
  for dir in [1, -1] {
    let j = i + dir
    if j < 0 || j >= self.stops.length() {
      continue
    }
    let child = self.slots[self.stops[j].owner]
    if child.parent != owner {
      continue
    }
    let target = match child.kind {
      "superscript" if up => Some("superscript")
      "subscript" if !up => Some("subscript")
      "numerator" | "denominator" =>
        Some(if up { "numerator" } else { "denominator" })
      "upper" | "lower" => Some(if up { "upper" } else { "lower" })
      "degree" | "radicand" => Some(if up { "degree" } else { "radicand" })
      _ => None
    }
    if target is Some(tag) {
      for k = j
          k >= 0 && k < self.stops.length() && self.stops[k].owner != owner
          k = k + dir {
        let sibling = self.slots[self.stops[k].owner]
        if sibling.parent == owner && sibling.kind == tag {
          return Some(self.move_to(k, false))
        }
      }
    }
  }
  if owner == 0 {
    return None
  }
  let previous = self.outside(owner, false)
  let next = self.outside(owner, true)
  let kind = match current.kind {
    "denominator" if up => "numerator"
    "numerator" if !up => "denominator"
    "degree" if !up => "radicand"
    "radicand" if up => "degree"
    "upper" if !up => "lower"
    "lower" if up => "upper"
    "case-condition" | "case-value" => current.kind
    _ => ""
  }
  if kind != "" {
    let dir = if (
        current.kind == "case-value" || current.kind == "case-condition"
      ) &&
      up {
      -1
    } else {
      1
    }
    let begin = if dir < 0 {
      current.first - 1
    } else if current.kind.has_prefix("case-") {
      current.last + 1
    } else {
      previous + 1
    }
    for j = begin; j > previous && j < next; j = j + dir {
      let slot = self.slots[self.stops[j].owner]
      if slot.parent != current.parent || slot.kind != kind {
        continue
      }
      let mut ordinal = 0
      for k = current.first; k < i; k = k + 1 {
        if self.stops[k].owner == owner {
          ordinal += 1
        }
      }
      let mut target = slot.first
      for k = slot.first; k <= slot.last; k = k + 1 {
        if self.stops[k].owner == self.stops[j].owner {
          target = k
          if ordinal == 0 {
            break
          }
          ordinal -= 1
        }
      }
      if i == current.last && i != current.first {
        target = slot.last
      }
      return Some(self.move_to(target, false))
    }
  }
  if (up && current.kind is ("subscript" | "lower")) ||
    (!up && current.kind is ("superscript" | "upper")) {
    return Some(
      self.move_to(if i == current.first { previous } else { next }, false),
    )
  }
  None
}
