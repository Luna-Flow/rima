///|
/// Browser adapters only. The math field stores Unicode-safe source offsets,
/// selection, commands and presentation in the platform-independent library.
extern "js" fn hit_position(
  e : @dom.MouseEvent,
  end : Int32,
) -> FixedArray[Int32] =
  #| (e,end) => {
  #|   const area=e.currentTarget, x=e.clientX, y=e.clientY;
  #|   const hit=document.elementFromPoint(x,y);
  #|   const root=area.querySelector('.rima-row');
  #|   if (!root) return [end,0];
  #|   if (!hit || !area.contains(hit) || !root.contains(hit))
  #|     return [x<root.getBoundingClientRect().left ? 0 : end,0];
  #|   // Include the padding around numerators and other narrow arguments.
  #|   let row=hit.querySelector(':scope > .rima-row') || hit.closest('.rima-row');
  #|   if (hit.matches('.rima-row')) row=hit;
  #|   if (hit.matches('.mfrac')) {
  #|     const top=hit.querySelector(':scope > .mnum');
  #|     const part=y < top.getBoundingClientRect().bottom ? top : hit.querySelector(':scope > .mden');
  #|     row=part.querySelector('.rima-row');
  #|   }
  #|   const owner=Number(row.dataset.slotId);
  #|   // The containing row owns gaps between glyphs. Only compare its
  #|   // immediate atoms, never positions inside an adjacent nested row.
  #|   let atom=hit;
  #|   while (atom!==row && row.contains(atom) && atom.parentNode!==row) atom=atom.parentNode;
  #|   if (atom!==row && atom.parentNode===row && atom.hasAttribute('data-a')) {
  #|     const r=atom.getBoundingClientRect();
  #|     return [Number(atom.dataset[x<r.left+r.width/2?'a':'b']),owner];
  #|   }
  #|   let at=Number(row.dataset.a);
  #|   for(const child of row.children) {
  #|     if(!child.hasAttribute('data-a')) continue;
  #|     const box=child.getBoundingClientRect();
  #|     if(x < box.left+box.width/2) break;
  #|     at=Number(child.dataset.b);
  #|   }
  #|   return [at,owner];
  #| }

///|
fn pick(e : @dom.MouseEvent, f : @rima.Field, selecting : Bool) -> @rima.Field {
  let hit = hit_position(e, f.source.length())
  f.hit(hit[0], hit[1], selecting~)
}

///|
extern "js" fn select_capture(e : @dom.MouseEvent) -> Unit =
  #| e => e.currentTarget.setPointerCapture(e.pointerId)

///|
extern "js" fn native_text(e : @dom.Event) -> String = "e => e.target.value"

///|
extern "js" fn native_head(e : @dom.Event) -> Int32 = "e => e.target.selectionEnd"

///|
/// Leave the native pre-edit range alone until the IME commits. The
/// composition events cover clients that omit InputEvent.isComposing.
extern "js" fn composing(e : @dom.Event) -> Bool =
  #| e => {
  #|   const input=e.target;
  #|   if (e.type==='compositionstart') input.dataset.composing='true';
  #|   if (e.type==='compositionend') delete input.dataset.composing;
  #|   return e.isComposing || input.dataset.composing==='true';
  #| }

///|
/// Mirror the active editor in the command microtask. Clipboard and IME
/// events can arrive before Rabbita paints the new structured selection.
extern "js" fn mirror_selection(
  id : String,
  source : String,
  a : Int32,
  b : Int32,
) -> Unit =
  #| (id,source,a,b) => {
  #|   const input = document.activeElement;
  #|   if (!input || input.id !== id || input.dataset.composing || input.closest('.raw')) return;
  #|   if (input.value !== source) input.value = source;
  #|   if (input.selectionStart !== Math.min(a,b) || input.selectionEnd !== Math.max(a,b)) {
  #|     input.setSelectionRange(Math.min(a,b),Math.max(a,b),a>b?'backward':'forward');
  #|   }
  #| }

///|
extern "js" fn sync_input(
  id : String,
  source : String,
  a : Int32,
  b : Int32,
) -> Unit =
  #| (id,source,a,b) => {
  #|   const input = document.getElementById(id);
  #|   if (!input || input.dataset.composing || input.value !== source) return;
  #|   if (document.activeElement !== input) input.focus({preventScroll:true});
  #|   input.setSelectionRange(Math.min(a,b),Math.max(a,b),a>b?'backward':'forward');
  #|   const host = input.closest('.rima-field');
  #|   const caret = host.querySelector('.rima-caret');
  #|   if (caret) {
  #|     const view = host.querySelector('.rima-display');
  #|     const offset = caret.getBoundingClientRect().left-view.getBoundingClientRect().left;
  #|     if(offset<3) view.scrollLeft += offset-10;
  #|     if(offset>view.clientWidth-4) view.scrollLeft += offset-view.clientWidth+10;
  #|   }
  #|   host.scrollIntoView({block:'nearest',inline:'nearest'});
  #| }

///|
pub fn focus(id : String, f : @rima.Field) -> Cmd {
  @cmd.batch([
    @cmd.custom_cmd(_ => mirror_selection(id, f.source, f.anchor, f.head)),
    @cmd.custom_cmd(
      _ => sync_input(id, f.source, f.anchor, f.head),
      kind=@cmd.after_render,
    ),
  ])
}

///|
pub(all) enum Event {
  Changed(@rima.Field)
  // A second key may arrive before the next VDOM paint. Apply it to the
  // current field in update, never to a snapshot captured during view.
  Transform((@rima.Field) -> @rima.Field)
  Focus
  Blur
  Submit
  Undo
  Redo
  Backspace
  Previous
  Next
  Escape
}

///|
fn keydown(
  e : @dom.KeyboardEvent,
  f : @rima.Field,
  emit : Emit[Event],
  raw : Bool,
) -> Cmd {
  if e.is_composing() {
    return @cmd.none
  }
  let key = e.key()
  let selecting = e.shift_key()
  let meta = e.meta_key() || e.ctrl_key()
  let event : Event = if meta {
    match key {
      "z" | "Z" => if selecting { Redo } else { Undo }
      "y" | "Y" => Redo
      "a" | "A" if !raw =>
        Transform(current => current.select(0, current.source.length()))
      _ => return @cmd.none
    }
  } else {
    match key {
      "Enter" => Submit
      "Escape" => Escape
      "Backspace" if !raw || f.source.is_empty() => Backspace
      _ if raw || e.alt_key() => return @cmd.none
      "ArrowLeft" => Transform(current => current.step(false, selecting~))
      "ArrowRight" => Transform(current => current.step(true, selecting~))
      "ArrowUp" => Previous
      "ArrowDown" => Next
      "Home" => Transform(current => current.place(0, selecting~))
      "End" =>
        Transform(current => current.place(current.source.length(), selecting~))
      "Delete" => Transform(current => current.erase(forward=true))
      "Tab" =>
        match f.tab(backward=selecting) {
          Some(_) =>
            Transform(current => {
              current.tab(backward=selecting).unwrap_or(current)
            })
          None => return @cmd.none
        }
      _ if key.char_length() == 1 => Transform(current => current.type_key(key))
      _ => return @cmd.none
    }
  }
  e.prevent_default()
  emit(event)
}

///|
/// An ordinary input handles native clipboard, accessibility and IME. The
/// presentation layer can be toggled off to edit raw source in place.
pub fn input(
  id~ : String,
  f : @rima.Field,
  emit : Emit[Event],
  label~ : String,
  editing~ : Bool = false,
  raw~ : Bool = false,
  native_keyboard~ : Bool = false,
  placeholder~ : String = "",
) -> Html {
  fn commit(e : @dom.Event) -> Cmd {
    if composing(e) {
      return @cmd.none
    }
    let at = native_head(e)
    let s = native_text(e)
    if raw {
      emit(Transform(current => current.replace(s, at, at)))
    } else {
      emit(Transform(current => current.adopt(s, at)))
    }
  }
  let data = Attrs::build()
    .aria_label(label)
    .attribute("data-context", if raw { "source" } else { f.context() })
    .attribute("data-position", f.position().to_string())
    .attribute("spellcheck", "false")
    .attribute("autocapitalize", "off")
    .attribute("autocorrect", "off")
    .on_focus(_ => emit(Focus))
    .on_blur(_ => emit(Blur))
    .on_keydown(e => keydown(e, f, emit, raw))
    .on_compositionstart(e => {
      ignore(composing(e.as_event()))
      @cmd.none
    })
    .on_compositionend(e => commit(e.as_event()))
    .on_input(commit)
  let display = Attrs::build()
    .on_pointerdown(e => {
      if e.get_button() != 0 {
        return @cmd.none
      }
      e.prevent_default()
      select_capture(e)
      emit(Changed(pick(e, f, e.get_shift_key())))
    })
    .on_pointermove(e => {
      if e.get_buttons() == 1 && editing {
        emit(Changed(pick(e, f, true)))
      } else {
        @cmd.none
      }
    })
    .on_dblclick(e => {
      e.prevent_default()
      emit(Changed(f.select(0, f.source.length())))
    })
  @html.div(class="rima-field" + (if raw { " raw" } else { "" }), [
    @html.input(
      id~,
      class="rima-native",
      value=f.source,
      attrs=data,
      maxlength=2048,
      auto_complete="off",
      inputmode=if raw || native_keyboard { "text" } else { "none" },
      placeholder~,
    ),
    @html.div(class="rima-display", attrs=display, [
      typeset(f, editing~),
      if f.source == "" && !editing {
        span(class="rima-placeholder", placeholder)
      } else {
        text("")
      },
    ]),
  ])
}

///|
extern "js" fn read_selection(id : String) -> FixedArray[Int32] =
  #| id => {
  #|   const input=document.getElementById(id);
  #|   if (!input || !input.closest('.rima-field.raw')) return [-1,-1];
  #|   const {selectionStart:a,selectionEnd:b,selectionDirection:d}=input;
  #|   return d==='backward'?[b,a]:[a,b];
  #| }

///|
/// Called before the host closes source mode or sends a keypad command.
/// Native selection can move without any input event. When it did not
/// move, preserve the exact side of a shared structural boundary.
pub fn structured_selection(id : String, f : @rima.Field) -> @rima.Field {
  let range = read_selection(id)
  if range[0] < 0 || (range[0] == f.anchor && range[1] == f.head) {
    return f.structured()
  }
  f.select(range[0], range[1])
}
