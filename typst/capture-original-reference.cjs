const fs=require('node:fs');
const {chromium}=require('/tmp/typst-browser-test/node_modules/playwright');
(async()=>{
 const fixture=JSON.parse(fs.readFileSync('sample-pdfs/fixture.json','utf8'));
 const browser=await chromium.launch({headless:true});
 try{
 const page=await browser.newPage({viewport:{width:1600,height:1300},acceptDownloads:true});
 await page.addInitScript(state=>localStorage.setItem('zuotiben-local-paper-v1',JSON.stringify(state)),fixture);
 await page.goto('http://127.0.0.1:8765/paper/editor/',{waitUntil:'domcontentloaded'});
 await page.waitForFunction(()=>document.querySelector('#typstPreview')?.dataset.layoutReady==='true',{},{timeout:120000});
 await page.evaluate(async()=>{await document.fonts.ready;for(const p of document.querySelectorAll('#typstPreview > section'))p.style.setProperty('zoom','1','important')});
 const metrics=await page.evaluate(()=>{
 const selectors=['.browser-cover-title','.browser-cover-signature','.browser-cover-line','.browser-cover-brand','.browser-cover-date','.paper-section-heading','.question-line','.options','.option','.question-answer-space','.browser-paper-footer','.browser-paper-qr','.browser-paper-watermark'];
 return [...document.querySelectorAll('#typstPreview > section')].map(p=>{
 const b=p.getBoundingClientRect(),ratio=210/b.width;
 return {width:b.width,height:b.height,elements:selectors.flatMap(s=>[...p.querySelectorAll(s)].map(e=>{let r=e.getBoundingClientRect(),c=getComputedStyle(e);return {selector:s,text:e.textContent.trim().slice(0,100),x:(r.x-b.x)*ratio,y:(r.y-b.y)*ratio,w:r.width*ratio,h:r.height*ratio,font:c.fontSize,lineHeight:c.lineHeight,marginTop:c.marginTop,marginBottom:c.marginBottom}}))};
 });
 });
 fs.writeFileSync('sample-pdfs/browser-reference-metrics.json',JSON.stringify(metrics,null,2));
 const pages=page.locator('#typstPreview > section');
 for(let i=0;i<await pages.count();i++)await pages.nth(i).screenshot({path:'sample-pdfs/browser-reference-'+(i+1)+'.png'});
 const [download]=await Promise.all([page.waitForEvent('download',{timeout:120000}),page.click('#printButton')]);
 await download.saveAs('sample-pdfs/Everflow-browser-reference.pdf');
 console.log('Original website reference captured.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
