import {existsSync} from 'node:fs'
import {chromium} from 'playwright-core'

export async function launchBrowser(){
  const executablePath = [
    process.env.BROWSER_PATH,
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    'C:/Program Files/Google/Chrome/Application/chrome.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/usr/bin/chromium', '/usr/bin/google-chrome'
  ].find(f=> f && existsSync(f))
  if (!executablePath) throw Error('Set BROWSER_PATH to a Chromium-compatible browser.')
  return chromium.launch({executablePath,headless:true,args:['--no-first-run']})
}

export async function run(callback) {
  const browser=await launchBrowser()
  try {await callback(browser)} finally {await browser.close()}
}
