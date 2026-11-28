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
 const errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
 await page.goto('http://127.0.0.1:8765/paper/editor/',{waitUntil:'domcontentloaded'});
 await page.waitForFunction(()=>!!window.EverflowEditor,null,{timeout:20000});
 if(width<768)await page.click('#previewModeButton');
 try{
 await page.waitForFunction(()=>document.querySelector('#typstPreview')?.dataset.layoutReady==='true'||document.querySelector('#typstPreview')?.dataset.layoutReady==='false',null,{timeout:30000,polling:100});
 if(await page.locator('#typstPreview').getAttribute('data-layout-ready')!=='true')throw Error('Layout rejected');
 }catch(e){
 console.error(name,width,'PREVIEW FAILURE',JSON.stringify({errors,status:await page.locator('#pdfStatus').textContent(),preview:await page.locator('#typstPreview').evaluate(el=>({hidden:el.hidden,ready:el.dataset.layoutReady,display:getComputedStyle(el).display,width:el.clientWidth,children:el.children.length})),mode:await page.locator('body').getAttribute('class')}));
 throw e;
 }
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
