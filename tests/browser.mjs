import {resolve} from 'node:path'
import {pathToFileURL} from 'node:url'
import {run} from './support.mjs'
import {init,copied} from './clipboard.mjs'
import assert from 'node:assert/strict'
import {readFile} from 'node:fs/promises'

const example=String.raw`f(x)=\frac{x^2+1}{\sqrt{1+x^2}}`
await run(async browser=>{
  for (const [width,height,lang] of [[1110,760,'en'],[360,744,'zh-CN'],[320,610,'en']]){
    const zh=lang==='zh-CN'
    const page=await browser.newPage({viewport:{width,height},hasTouch:width<600,isMobile:width<600})
    page.setDefaultTimeout(4000)
    const errors=[]
    page.on('pageerror',err=>errors.push(err.message))
    page.on('request',r=>{if(/^https?:/.test(r.url()))errors.push(r.url())})
    await init(page)
    await page.context().setOffline(true)
    const dist=process.argv[2]?pathToFileURL(resolve(process.argv[2])+'/'):new URL('../dist/',import.meta.url)
    await page.goto(new URL('RIMA.'+lang+'.html',dist).href)
    const q=s=>page.locator(s)
    const title=s=>page.getByTitle(s,{exact:true})
    const value=async s=>{
      await page.waitForFunction(s=>document.getElementById('source').textContent===s && document.getElementById('math').value===s,s).catch(async e=>{
        console.log('wanted',s,'got',await q('#source').innerText(),await q('#math').inputValue(),errors)
        throw e
      })
      await wait()
      assert.equal(await q('#math').inputValue(),s)
    }
    const k=page.keyboard
    const key=async name=>{await q('.rima-keys [data-key="'+name+'"]').click();await wait()}
    const wait=()=>page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
    await value(example)
    const dims=await page.evaluate(()=>[document.documentElement.scrollWidth,innerWidth])
    assert.equal(dims[0],dims[1])
    const atom=q('.mnum .msup .mn').first()
    await atom.click({position:{x:1,y:6}})
    await wait()
    assert.equal(await q('.rima-context').innerText(),zh?'上标':'Superscript')
    await k.type('3')
    await value(example.replace('x^2','x^{32}'))
    await q('.rima-undo').click()
    await value(example)
    await q('.rima-redo').click()
    await value(example.replace('x^2','x^{32}'))
    await k.press('Control+z')
    await value(example)
    await q('.rima-mode').click()
    await q('.raw').waitFor()
    await q('#math').fill('a+b')
    await value('a+b')
    await q('#math').selectText()
    await key('sqrt')
    await value('\\sqrt{a+b}')
    await k.press('Control+a')
    await k.type('x')
    await key('power')
    await k.type('2')
    await key('right')
    await k.type('+1')
    await value('x^{2}+1')
    for(const [fmt,ext] of [['LaTeX','tex'],['Typst','typ'],['MathML','mml'],['SVG','svg']]){
      const entry=await copied(page,title((zh?'复制 ':'Copy ')+fmt))
      const [d]=await Promise.all([page.waitForEvent('download'),title((zh?'下载 ':'Download ')+fmt).click()])
      assert.equal(d.suggestedFilename(),'Formula.'+ext)
      assert.equal(await readFile(await d.path(),'utf8'),entry['text/plain'])
      if(fmt==='SVG'){
        assert(entry['image/png'][0]>20 && entry['image/png'][1]>20)
        assert(entry['text/plain'].includes('fill="#000000"'))
      }
    }
    if(width===1110){
      const dev=await page.context().newCDPSession(page)
      for(const raw of [false,true]){
        if(raw)await q('.rima-mode').click()
        else await q('.rima-display').click()
        await wait()
        await k.press('End')
        await wait()
        for(const text of ['z','zh','zhong']){
          await dev.send('Input.imeSetComposition',{text,selectionStart:text.length,selectionEnd:text.length})
          await wait()
          assert.equal(await q('#source').innerText(),'x^{2}+1')
        }
        await dev.send('Input.insertText',{text:'中'})
        await value('x^{2}+1中')
        await k.press('Control+z')
        await value('x^{2}+1')
      }
      await dev.detach()
    }
    assert.deepEqual(errors,[])
    await page.close()
    console.log('ok   offline RIMA',width,lang,'script editing, undo/redo, raw selection, shortcuts, copy and file output')
  }
})
