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

  // Exercise the original editor's project model, not just the new standalone UI.
  const legacy=await browser.newPage({acceptDownloads:true,viewport:{width:1440,height:1000}});
  await legacy.addInitScript(()=>{
   localStorage.setItem('zuotiben-local-paper-v1',JSON.stringify({
    title:'Everflow 公开矢量测试',coverTitle:'Everflow 公开矢量测试',template:'exam',layout:'a4',
    questions:[{id:'v1',section:'一、选择题',type:'选择题',content:'计算 $1+1$。',options:['1','2','3','4'],showOptions:true}]
   }));
  });
  await legacy.goto('http://127.0.0.1:8765/paper/editor/',{waitUntil:'domcontentloaded'});
  await legacy.locator('#nativeTypstButton').waitFor({state:'visible'});
  const [nativeDownload]=await Promise.all([legacy.waitForEvent('download',{timeout:130000}),legacy.click('#nativeTypstButton')]);
  const nativeBytes=require('node:fs').readFileSync(await nativeDownload.path());
  if(nativeBytes.subarray(0,5).toString()!=='%PDF-')throw Error('Original editor did not produce a valid Typst PDF');
  console.log('Original Everflow editor PDF:',nativeBytes.length,'bytes');
  if(!await legacy.locator('#printButton').isVisible())throw Error('Original PDF download removed');
  const guards=await legacy.evaluate(async()=>{
   const a=await import('./typst-native-adapter.js?v=20261128');
   const baseline={questions:[{content:'公开题目'}]};
   return [{...baseline,tocEnabled:true},{questions:[{images:[{src:'data:image/png;base64,AA=='}]}]}].map(s=>{
    try{a.checkNativeCompatibility(s,{mixed:false});return false}catch{return true}
   });
  });
  if(!guards.every(Boolean))throw Error('Unsupported content was not blocked');
  await legacy.close();
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
