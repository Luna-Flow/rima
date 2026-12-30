export const init=async page=>page.addInitScript(()=>{
  window.clip=[]
  // Record exactly what would reach the OS without replacing the user's clipboard.
  Object.defineProperty(navigator,'clipboard',{configurable:true,value:{
    writeText:async s=>window.clip.push({'text/plain':s}),
    write:async items=>{
      const entry={}
      for(const item of items)for(const type of item.types){
        const blob=await item.getType(type)
        if(type==='image/png'){
          const image=await createImageBitmap(blob)
          entry[type]=[image.width,image.height]
          image.close()
        } else entry[type]=await blob.text()
      }
      window.clip.push(entry)
    }
  }})
})
export const copied=async(p,button)=>{
  const n=await p.evaluate(()=>window.clip.length)
  await button.click()
  await p.waitForFunction(n=>window.clip.length===n+1,n)
  return p.evaluate(()=>window.clip.at(-1))
}
