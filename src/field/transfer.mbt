///|
/// The browser resolves the active typeface and glyph metrics. Measure a
/// clean clone at a fixed size, independent of selection, scroll, viewport
/// and source mode. Output is ordinary SVG text and rules, with no CSS
/// dependencies, foreign HTML, bitmap, editor controls or embedded script.
pub extern "js" fn svg(id : String) -> String =
  #| id => {
  #|   const source=document.getElementById(id);
  #|   const field=source?.closest('.rima-field');
  #|   const math=field?.querySelector('.rima-math');
  #|   if (!math) return '';
  #|   const clone=math.cloneNode(true);
  #|   clone.classList.remove('compact');
  #|   clone.querySelectorAll('.rima-stop').forEach(c=>c.remove());
  #|   clone.querySelectorAll('.rima-current,.selected').forEach(c=>c.classList.remove('rima-current','selected'));
  #|   const style=clone.style;
  #|   style.cssText='position:fixed;left:0;top:0;visibility:hidden;display:inline-block;pointer-events:none;white-space:nowrap;width:max-content;font-size:32px';
  #|   field.append(clone);
  #|   try {
  #|     const ns='http://www.w3.org/2000/svg';
  #|     const el=(name,attrs={})=>{
  #|       const n=document.createElementNS(ns,name);
  #|       for (const [key,value] of Object.entries(attrs))
  #|         n.setAttribute(key,typeof value==='number'?String(Math.round(value*1000)/1000):value);
  #|       return n;
  #|     };
  #|     const text=s=>s.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\uFFFE\uFFFF]/g,' ');
  #|     const root=el('svg',{role:'img',fill:'#000000'});
  #|     const title=el('title'); title.textContent=text(source.value); root.append(title);
  #|     const leaves=[...clone.querySelectorAll('.mi,.mn,.mo,.mr,.mf,.md,.mt,.ml,.mroot-sign,.case-brace')];
  #|     const runs=leaves.map(node=>{
  #|       const baseline=document.createElement('span');
  #|       baseline.style.cssText='display:inline-block;height:0;width:0;vertical-align:baseline';
  #|       node.append(baseline);
  #|       return [node,baseline];
  #|     });
  #|     let {left,right,top,bottom}=clone.getBoundingClientRect();
  #|     function include(b){
  #|       left=Math.min(left,b.left); right=Math.max(right,b.right);
  #|       top=Math.min(top,b.top); bottom=Math.max(bottom,b.bottom);
  #|     }
  #|     for(const [node,baseline] of runs){
  #|       const s=text(node.textContent);
  #|       if (!s) continue;
  #|       const b=node.getBoundingClientRect(), c=getComputedStyle(node);
  #|       include(b);
  #|       const attrs={x:b.left+parseFloat(c.paddingLeft),y:baseline.getBoundingClientRect().top,
  #|         'font-family':c.fontFamily,'font-size':parseFloat(c.fontSize),
  #|         'font-style':c.fontStyle,'font-weight':c.fontWeight};
  #|       const w=b.width-parseFloat(c.paddingLeft)-parseFloat(c.paddingRight);
  #|       if (w>0) { attrs.textLength=w; attrs.lengthAdjust='spacingAndGlyphs' }
  #|       const run=el('text',attrs); run.textContent=s; root.append(run);
  #|     }
  #|     for(const part of clone.querySelectorAll('.mnum,.mroot-body,.rima-slot')){
  #|       const b=part.getBoundingClientRect(), c=getComputedStyle(part); include(b);
  #|       if (part.classList.contains('rima-slot')){
  #|         root.append(el('rect',{x:b.left,y:b.top,width:b.width,height:b.height,rx:1.5,opacity:0.16}));
  #|       }else{
  #|         const frac=part.classList.contains('mnum');
  #|         const size=parseFloat(frac?c.borderBottomWidth:c.borderTopWidth);
  #|         root.append(el('rect',{x:b.left,y:frac?b.bottom-size:b.top,width:b.width,height:size}));
  #|       }
  #|     }
  #|     const width=Math.ceil(right-left+16),height=Math.ceil(bottom-top+16);
  #|     root.setAttribute('viewBox',[Math.floor(left)-7,Math.floor(top)-7,width,height].join(' '));
  #|     root.setAttribute('width',width); root.setAttribute('height',height);
  #|     return new XMLSerializer().serializeToString(root);
  #|   } finally { clone.remove(); }
  #| }

///|
#derive(Eq)
pub(all) enum Format {
  Latex
  Typst
  MathML
  Svg
}

///|
pub fn Format::label(format : Format) -> String {
  match format {
    Latex => "LaTeX"
    Typst => "Typst"
    MathML => "MathML"
    Svg => "SVG"
  }
}

///|
pub fn Format::extension(format : Format) -> String {
  match format {
    Latex => "tex"
    Typst => "typ"
    MathML => "mml"
    Svg => "svg"
  }
}

///|
fn Format::mime(format : Format) -> String {
  match format {
    MathML => "application/mathml+xml"
    Svg => "image/svg+xml"
    _ => "text/plain;charset=utf-8"
  }
}

///|
pub fn output(id : String, f : @rima.Field, format : Format) -> String {
  match format {
    Latex => f.latex()
    Typst => f.typst()
    MathML => f.mathml()
    Svg => svg(id)
  }
}

///|
extern "js" fn copy_text(value : String, done_ : (Bool) -> Unit) -> Unit =
  #| (value,done) => {
  #|   if(!value) {done(false);return}
  #|   const plain=async()=>{
  #|     try { await navigator.clipboard.writeText(value); return true }
  #|     catch (_) {
  #|       const el=document.createElement('textarea');
  #|       const old=document.activeElement;
  #|       el.value=value; el.style.cssText='position:fixed;opacity:0;pointer-events:none;top:0';
  #|       document.body.append(el);
  #|       try { el.select();return document.execCommand('copy') }
  #|       catch (_) { return false }
  #|       finally { el.remove();old?.focus({preventScroll:true}) }
  #|     }
  #|   };
  #|   plain().then(done,()=>done(false));
  #| }

///|
extern "js" fn save_value(
  filename : String,
  mime : String,
  value : String,
) -> Unit =
  #| (filename,mime,value) => {
  #|   const url=URL.createObjectURL(new Blob([value],{type:mime}));
  #|   const a=document.createElement('a'); a.href=url; a.download=filename; a.click();
  #|   setTimeout(()=>URL.revokeObjectURL(url),2000);
  #| }

///|
/// Call in response to a user gesture while the field is mounted.
pub fn transfer(
  id : String,
  f : @rima.Field,
  format : Format,
  download~ : Bool = false,
  filename~ : String = "Formula",
  done_~ : (Bool) -> Cmd,
) -> Cmd {
  @cmd.custom_cmd(s => {
    let value = output(id, f, format)
    if value.is_empty() {
      s.add(done_(false))
      return
    }
    if download {
      save_value(filename + "." + format.extension(), format.mime(), value)
      s.add(done_(true))
    } else if format == Svg {
      write_image(value, false, "", ok => s.add(done_(ok)))
    } else {
      copy_text(value, ok => s.add(done_(ok)))
    }
  })
}

///|
/// Request the clipboard while the original user gesture is still active.
/// A deferred PNG blob supplies a bitmap paste target for vector clipboard
/// items as well. Only an explicit file action starts a download.
extern "js" fn write_image(
  svg : String,
  png : Bool,
  name : String,
  done_ : (Bool) -> Unit,
) -> Unit =
  #| (svg,png,name,done) => {
  #|   const vector=new Blob([svg],{type:'image/svg+xml'});
  #|   async function raster(){
  #|     const root=new DOMParser().parseFromString(svg,'image/svg+xml').documentElement;
  #|     const w=root.width.baseVal.value,h=root.height.baseVal.value;
  #|     if(!(w>0 && h>0))throw Error('Empty SVG');
  #|     const scale=Math.min(2,8192/Math.max(w,h),Math.sqrt(16777216/(w*h)));
  #|     const width=Math.max(1,Math.floor(scale*w)),height=Math.max(1,Math.floor(scale*h));
  #|     const k=width*height<=4194304 && Math.max(width,height)<=4096 ? 2 : 1;
  #|     root.setAttribute('width',String(k*width));
  #|     root.setAttribute('height',String(k*height));
  #|     const data=new XMLSerializer().serializeToString(root);
  #|     const url=URL.createObjectURL(new Blob([data],{type:'image/svg+xml'}));
  #|     const img=new Image();
  #|     try { img.src=url;await img.decode() } finally { URL.revokeObjectURL(url) }
  #|     const canvas=document.createElement('canvas');
  #|     canvas.width=width; canvas.height=height;
  #|     const out=canvas.getContext('2d');
  #|     if(k===2){
  #|       const high=document.createElement('canvas');
  #|       high.width=k*width;high.height=k*height;
  #|       high.getContext('2d').drawImage(img,0,0);
  #|       out.imageSmoothingQuality='low';
  #|       out.drawImage(high,0,0,width,height);
  #|     }else{out.drawImage(img,0,0)}
  #|     return new Promise((resolve,reject)=>canvas.toBlob(blob=>blob?resolve(blob):reject(Error('PNG encoding failed')),'image/png'));
  #|   }
  #|   async function send(){
  #|     if (!svg) return false;
  #|     if (name) {
  #|       const data=png?await raster():vector;
  #|       const a=document.createElement('a');
  #|       a.href=URL.createObjectURL(data);a.download=name;a.click();
  #|       setTimeout(()=>URL.revokeObjectURL(a.href),2000);
  #|       return true;
  #|     }
  #|     if (!navigator.clipboard?.write || !globalThis.ClipboardItem) {
  #|       if (png) return false;
  #|       await navigator.clipboard.writeText(svg);return true;
  #|     }
  #|     const pixels=raster();
  #|     pixels.catch(()=>{});
  #|     const items={};
  #|     if (!png && ClipboardItem.supports?.('image/svg+xml')) items['image/svg+xml']=vector;
  #|     items['image/png']=pixels;
  #|     if(!png)items['text/plain']=new Blob([svg],{type:'text/plain'});
  #|     await navigator.clipboard.write([new ClipboardItem(items)]);
  #|     return true;
  #|   }
  #|   send().then(done,()=>done(false));
  #| }

///|
/// Copy a standalone SVG or its PNG rendering. Supply a filename to save it.
pub fn transfer_image(
  svg : String,
  png~ : Bool,
  filename~ : String = "",
  done_~ : (Bool) -> Cmd,
) -> Cmd {
  @cmd.custom_cmd(s => write_image(svg, png, filename, ok => s.add(done_(ok))))
}
