///|
using @cmd {type Cmd, type Emit, none}

///|
using @html {type Html, type Attrs, button, div, span}

///|
#derive(Eq)
priv struct State {
  field : @rima.Field
  raw : Bool
  focused : Bool
  notice : String
  page : Int32
  seq : Int32
}

///|
priv enum Action {
  Edit(@field.Event)
  Page(Int32)
  Key(String)
  Source
  Send(@field.Format, Bool)
  Notify(String)
  Clear(Int32)
}

///|
priv struct Options {
  id : String
  label : String
  workspace : Bool
  chinese : Bool
  on_change : ((String) -> Cmd)?
  on_submit : ((String) -> Cmd)?
}

///|
fn Options::tr(o : Options, en : String, zh : String) -> String {
  if o.chinese {
    zh
  } else {
    en
  }
}

///|
extern "js" fn blur(id : String) -> Unit =
  #| id => document.getElementById(id)?.blur()

///|
fn Options::update(
  o : Options,
  m : State,
  a : Action,
  emit : Emit[Action],
) -> (State, Cmd) {
  fn set(f : @rima.Field, raw : Bool) -> (State, Cmd) {
    if f.source.length() > 2048 && f.source.length() >= m.field.source.length() {
      return (
        m,
        @cmd.batch([
          @field.focus(o.id, m.field),
          emit(Notify(o.tr("Expression too long", "公式过长"))),
        ]),
      )
    }
    let focus = @field.focus(o.id, f)
    let cmd = if f.source != m.field.source && o.on_change is Some(callback) {
      @cmd.batch([focus, callback(f.source)])
    } else {
      focus
    }
    ({ ..m, field: f, raw, focused: true, notice: "", }, cmd)
  }
  let f = m.field
  match a {
    Edit(e) =>
      match e {
        Focus => ({ ..m, focused: true, }, none)
        Blur => ({ ..m, focused: false, }, none)
        Changed(next) => set(next, m.raw)
        Transform(op) => set(op(f), m.raw)
        Backspace => set(f.erase(), m.raw)
        Previous | Next => set(f.vertical(e is Previous).unwrap_or(f), m.raw)
        Undo => set(f.undo(), m.raw)
        Redo => set(f.redo(), m.raw)
        Submit => (m, if o.on_submit is Some(cb) { cb(f.source) } else { none })
        Escape =>
          if m.raw {
            set(@field.structured_selection(o.id, f), false)
          } else {
            ({ ..m, focused: false, }, @cmd.custom_cmd(_ => blur(o.id)))
          }
      }
    Source =>
      set(if m.raw { @field.structured_selection(o.id, f) } else { f }, !m.raw)
    Page(page) => ({ ..m, page, }, none)
    Key("enter") => {
      let submit = if o.on_submit is Some(cb) { cb(f.source) } else { none }
      (
        { ..m, focused: false, raw: false, page: 0, },
        @cmd.batch([@cmd.custom_cmd(_ => blur(o.id)), submit]),
      )
    }
    Key(key) => {
      let selected = if m.raw {
        @field.structured_selection(o.id, f)
      } else {
        f
      }
      set(selected.keypad(key), false)
    }
    Send(fmt, save) => {
      let cmd = @field.transfer(o.id, f, fmt, download=save, done_=ok => {
        let note = if !ok {
          o.tr(
            "Unavailable. Try downloading.", "无法复制，请尝试下载。",
          )
        } else if save {
          fmt.label() + o.tr(" downloaded", " 已下载")
        } else {
          fmt.label() + o.tr(" copied", " 已复制")
        }
        emit(Notify(note))
      })
      (m, cmd)
    }
    Notify(notice) => {
      let seq = m.seq + 1
      ({ ..m, notice, seq, }, @cmd.delay(emit(Clear(seq)), 2400))
    }
    Clear(seq) =>
      if seq == m.seq {
        ({ ..m, notice: "", }, none)
      } else {
        (m, none)
      }
  }
}

///|
/// Mount from inside a Rabbita application. Each instance owns its editing
/// history and focus, and needs a distinct DOM id. Callbacks receive the
/// exact source, including incomplete input. See rima.css for styling.
/// Use workspace=true only for the single-editor standalone shell with
/// scripts/workspace.css. Embedded editors keep the compact layout.
pub fn editor(
  id~ : String,
  value~ : String = "",
  label~ : String = "",
  chinese~ : Bool = false,
  workspace~ : Bool = false,
  on_change? : (String) -> Cmd,
  on_submit? : (String) -> Cmd,
) -> @rabbita.Val[Html] {
  let label = if !label.is_empty() {
    label
  } else if chinese {
    "数学公式"
  } else {
    "Math expression"
  }
  let o : Options = { id, label, workspace, chinese, on_change, on_submit, }
  let m : State = {
    field: @rima.Field::new(value),
    raw: false,
    focused: false,
    notice: "",
    page: 0,
    seq: 0,
  }
  let (state, emit) = @rabbita.create_state(m, update=(m, a, emit) => {
    o.update(m, a, emit)
  })
  state.view(m => o.render(m, emit))
}
