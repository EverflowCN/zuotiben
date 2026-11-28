const { chromium }=require('/tmp/typst-browser-test/node_modules/playwright');
(async()=>{
 const browser=await chromium.launch({headless:true});
 try {
  const page=await browser.newPage({acceptDownloads:true});
  await page.goto('http://127.0.0.1:8765/typst/');
  for(const mode of ['student','teacher']){
   await page.selectOption('#mode',mode);
   await page.click('#compile');
   await page.waitForFunction(()=>!document.getElementById('compile').disabled,{},{timeout:125000});
   const status=await page.locator('#status').innerText();
   if(!status.includes('编译成功'))throw Error(status+' '+await page.locator('#log').innerText());
   const [download]=await Promise.all([page.waitForEvent('download'),page.click('#download')]);
   const file=await download.path();const bytes=require('node:fs').readFileSync(file);
   if(bytes.subarray(0,5).toString()!=='%PDF-')throw Error('Invalid PDF');
   console.log(mode,bytes.length,'bytes');
  }
  await page.locator('#source').fill('#this-function-does-not-exist()');
  await page.click('#compile');
  await page.waitForFunction(()=>!document.getElementById('compile').disabled,{},{timeout:125000});
  if((await page.locator('#download').isEnabled())||!(await page.locator('#status').innerText()).includes('编译失败'))throw Error('Invalid source incorrectly succeeded');

 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
