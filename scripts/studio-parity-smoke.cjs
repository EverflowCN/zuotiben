const assert=require('node:assert/strict');
const {chromium,webkit}=require('/tmp/studio-test/node_modules/playwright');
const questions=Array.from({length:12},(_,i)=>({id:'studio-'+i,type:'选择题',section:'一、选择题',content:i===1?'设矩阵 $A=\\begin{bmatrix}1&2\\\\3&4\\end{bmatrix}$，求行列式。':i===2?'计算 '+('这是验证长题干自动换行的文字。'.repeat(10)):'设函数 $f(x)=x^2$，求导数。',options:['$x$','$2x$','$x^2$','$2$'],showOptions:true}));
(async()=>{
 for(const [name,type] of [['chromium',chromium],['webkit',webkit]]){
 const browser=await type.launch({headless:true});
 try{
 for(const [width,height] of [[1440,1000],[390,844]]){
 const page=await browser.newPage({viewport:{width,height},deviceScaleFactor:1});
 await page.addInitScript(q=>localStorage.setItem('zuotiben-local-paper-v1',JSON.stringify({title:'原工作室修复测试',template:'exam',layout:'a4',questions:q})),questions);
 await page.goto('http://127.0.0.1:8765/paper/editor/',{waitUntil:'domcontentloaded'});
 if(width<768)await page.click('#previewModeButton');
 await page.waitForFunction(()=>document.querySelector('#typstPreview')?.dataset.layoutReady==='true',null,{timeout:120000});
 const result=await page.evaluate(()=>{
 const host=document.querySelector('#typstPreview'),status=document.querySelector('#pdfStatus'),toolbar=document.querySelector('.preview-toolbar');
 function baseline(el){
 const marker=document.createElement('span');
 marker.style.cssText='display:inline-block;width:0;height:0;padding:0;border:0;margin:0;vertical-align:baseline';
 el.prepend(marker);const y=marker.getBoundingClientRect().top;marker.remove();return y;
 }
 const labels=[...host.querySelectorAll('.question-number')];
 const rows=labels.map(e=>{
 const line=e.closest('.question-line'),body=line.querySelector('.question-body'),numberRect=e.getBoundingClientRect(),rowRect=line.getBoundingClientRect();
 return {text:e.textContent.trim(),align:getComputedStyle(e).textAlign,baseline:getComputedStyle(line).alignItems,left:numberRect.left-rowRect.left,bodyLeft:body.getBoundingClientRect().left-rowRect.left,baselineDelta:baseline(e)-baseline(body.querySelector('p,.semantic-content')||body)};
 });
 const b=status.getBoundingClientRect(),v=host.getBoundingClientRect(),t=toolbar.getBoundingClientRect();
 return {rows,statusPosition:getComputedStyle(status).position,statusBottom:b.bottom,hostTop:v.top,toolbarBottom:t.bottom,statusTop:b.top,hostHeight:v.height,overflow:document.documentElement.scrollWidth>innerWidth+1};
 });
 assert.ok(result.rows.length>=12,JSON.stringify(result));
 assert.ok(result.rows.every(r=>r.align==='left'&&r.baseline==='baseline'&&Math.abs(r.left)<1&&r.bodyLeft>0&&Math.abs(r.baselineDelta)<1),JSON.stringify(result.rows));
 assert.ok(result.statusPosition==='relative'&&result.statusBottom<=result.hostTop+1&&result.toolbarBottom<=result.statusTop+1&&result.hostHeight>100&&!result.overflow,JSON.stringify(result));
 console.log(name,width,'PASS',JSON.stringify(result));
 await page.close();
 }
 }finally{await browser.close()}
 }
})().catch(e=>{console.error(e);process.exitCode=1});
