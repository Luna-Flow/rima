///|
using @html {type Html, type Attrs, span, text}

///|
using @cmd {type Cmd, type Emit}

///|
/// Inert presentation nodes. Browser layout measures real glyphs and gives
/// the editor source positions back via data-* attributes. No raw HTML.
fn hit(a : Int32, b : Int32) -> Attrs {
  Attrs::build()
  .attribute("data-a", a.to_string())
  .attribute("data-b", b.to_string())
}

///|
fn glyph_class(role : @rima.Role) -> String {
  match role {
    Variable => "mi"
    Digit => "mn"
    Operator => "mo"
    Relation => "mr"
    Function => "mf"
    Delimiter => "md"
    Space => "ms"
    Literal => "mt"
    Large => "ml"
  }
}

///|
/// Render the same preorder of editable slots as the core index. Single
/// TeX atoms have an editable row too, even without literal braces.
pub fn typeset(field : @rima.Field, editing~ : Bool = false) -> Html {
  let (a, b) = field.range()
  let position = field.caret_offset()
  let current = field.active_slot()
  let mut serial = 0
  fn node(t : @rima.Layout) -> Html {
    fn row(body : @rima.Layout) -> Html {
      let id = serial
      serial += 1
      let here = editing && current == id
      let attrs = hit(body.start, body.end)
        .attribute("data-slot-id", id.to_string())
        .attribute("data-slot", field.slot_kind(id))
      let nodes = []
      fn cursor(offset : Int32) {
        if here && a == b && offset == position {
          nodes.push(span(class="rima-stop", [span(class="rima-caret", "")]))
        }
      }
      match body.shape {
        Row(items) => {
          for item in items {
            cursor(item.start)
            nodes.push(node(item))
          }
          cursor(body.end)
          if items.is_empty() && id != 0 {
            nodes.push(
              span(class="rima-slot", attrs=hit(body.start, body.end), " "),
            )
          }
        }
        _ => {
          cursor(body.start)
          nodes.push(node(body))
          cursor(body.end)
        }
      }
      let cls = "rima-row" + (if here { " rima-current" } else { "" })
      span(class=cls, attrs~, nodes)
    }
    let selected = if editing && a < b && a <= t.start && b >= t.end {
      " selected"
    } else {
      ""
    }
    match t.shape {
      Glyph(role, value) =>
        span(
          class=glyph_class(role) + selected,
          attrs=hit(t.start, t.end),
          value,
        )
      Row(_) => row(t)
      Group(body) =>
        span(class="mgroup" + selected, attrs=hit(t.start, t.end), [row(body)])
      Fraction(num, den) => {
        let numerator = row(num)
        let denominator = row(den)
        span(class="mfrac" + selected, attrs=hit(t.start, t.end), [
          span(class="mnum", [numerator]),
          span(class="mden", [denominator]),
        ])
      }
      Script(body, up) =>
        span(
          class=(if up { "msup" } else { "msub" }) + selected,
          attrs=hit(t.start, t.end),
          [row(body)],
        )
      Limits(symbol, end, scripts) => {
        let parts = [span(class="ml", attrs=hit(t.start, end), symbol)]
        for item in scripts {
          if item.shape is Script(body, up) {
            parts.push(
              span(class=if up { "upper" } else { "lower" }, [row(body)]),
            )
          }
        }
        span(class="mlimits" + selected, attrs=hit(t.start, t.end), parts)
      }
      Cases(rows) => {
        let cells = []
        for (value, condition) in rows {
          cells.push(row(value))
          cells.push(row(condition))
        }
        let style = Attrs::build().style(
          "font-size",
          (1.45 * Int32::max(1, rows.length()).to_double()).to_string() + "em",
        )
        span(class="mcases" + selected, attrs=hit(t.start, t.end), [
          span(class="case-brace", attrs=style, "{"),
          span(class="cases-body", cells),
        ])
      }
      Radical(body, index) => {
        let children = []
        if index is Some(i) {
          children.push(span(class="mdegree", [row(i)]))
        }
        children.push(
          span(class="mroot-sign", attrs=hit(t.start, body.start), "√"),
        )
        children.push(span(class="mroot-body", [row(body)]))
        span(class="mroot" + selected, attrs=hit(t.start, t.end), children)
      }
    }
  }
  let compact = if field.source.length() > 36 { " compact" } else { "" }
  span(class="rima-math" + compact, attrs=Attrs::build().aria_hidden("true"), [
    node(field.tree),
  ])
}
