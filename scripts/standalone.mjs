// Run inside this module after moon build --target js --release src/demo.
// An embedding workspace can select its own build root and output directory.
import {createHash} from 'node:crypto'
import {readFile,writeFile,mkdir} from 'node:fs/promises'
import {resolve} from 'node:path'
import {fileURLToPath} from 'node:url'

const here=fileURLToPath(new URL('../',import.meta.url))
const build=process.argv[2] || resolve(here,'_build')
const dist=process.argv[3] || resolve(here,'dist')
const read=p=>readFile(p,'utf8')
const executable=process.argv[2]?'Luna-Flow/rima/demo/demo.js':'demo/demo.js'
const app=(await read(resolve(build,'js/release/build',executable)))
  .replace(/<\/script/ig,'<\\/script').replace(/\r\n/g,'\n')
const hash=createHash('sha256').update(app).digest('base64')
const css=await read(resolve(here,'rima.css'))
const policy="default-src 'none'; style-src 'unsafe-inline'; script-src 'sha256-"+hash+"'; img-src blob: data:; base-uri 'none'; object-src 'none'"
const html=zh=>`<!doctype html>
<html lang="${zh?"zh-CN":"en"}">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="${policy}">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>RIMA · ${zh?"数学公式编辑器":"Rich Input for Mathematical Authoring"}</title>
<style>
* { box-sizing:border-box }
body { background:#f3f1ec; color:#1d1b1b; margin:0; font:15px/1.45 "Segoe UI","PingFang SC","Microsoft YaHei UI",sans-serif }
main { max-width:876px; padding:clamp(30px,10vh,120px) 18px 32px; margin:0 auto }
header, footer { display:flex; align-items:baseline; justify-content:space-between; gap:12px; padding:0 2px; color:#645f59 }
header { margin-bottom:24px }
h1 { color:#1d1b1b; font:600 32px/1 "Segoe UI",Arial,sans-serif; letter-spacing:-.05em; margin:0 }
h1::first-letter { color:#9e1084 }
header span { font:24px/1.2 Georgia,"Times New Roman",serif; letter-spacing:-.02em }
:lang(zh) header span { font:600 18px/1.4 "PingFang SC","Microsoft YaHei UI",sans-serif }
footer { margin-top:26px; font-size:13px; display:grid; grid-template-columns:70px 1fr }
code { display:block; font:15px/1.5 "Cascadia Code",Consolas,monospace; color:#342f30; overflow-wrap:anywhere; white-space:pre-wrap }
@media(max-width:600px) {
  main { padding:24px 12px }
  header { flex-wrap:wrap; margin-bottom:16px }
  header span { font-size:17px }
  footer { margin-top:18px; grid-template-columns:1fr; gap:4px }
  h1 { font-size:26px }
}
${css}
</style>
</head>
<body>
<main>
<header><h1>RIMA</h1><span>${zh?"数学公式编辑器":"Rich Input for Mathematical Authoring"}</span></header>
<div id="app"></div>
<footer><span>${zh?"输入源码":"Source"}</span><code id="source"></code></footer>
</main>
<script type="module">${app}</script>
</body>
</html>
`
await mkdir(dist,{recursive:true})
for (const suffix of ['','.en','.zh-CN']){
  await writeFile(resolve(dist,'RIMA'+suffix+'.html'),html(suffix==='.zh-CN'))
}
console.log('RIMA.html',Buffer.byteLength(html(false)),'bytes')
