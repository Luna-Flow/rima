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
const workspaceCSS=await read(resolve(here,'scripts/workspace.css'))
const policy="default-src 'none'; style-src 'unsafe-inline'; script-src 'sha256-"+hash+"'; img-src blob: data:; base-uri 'none'; object-src 'none'"
const html=zh=>`<!doctype html>
<html lang="${zh?"zh-CN":"en"}">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="${policy}">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>RIMA · ${zh?"数学公式编辑器":"Rich Input for Mathematical Authoring"}</title>
<style>
${css}
${workspaceCSS}
</style>
</head>
<body>
<main id="app"></main>
<script type="module">${app}</script>
</body>
</html>
`
await mkdir(dist,{recursive:true})
for (const suffix of ['','.en','.zh-CN']){
  await writeFile(resolve(dist,'RIMA'+suffix+'.html'),html(suffix==='.zh-CN'))
}
console.log('RIMA.html',Buffer.byteLength(html(false)),'bytes')
