// Render exactly the PDF bytes used for download. Keep the old DOM renderer separate.
let active=null, serial=0;
let pdfjsPromise;
function library(){
 if(!pdfjsPromise)pdfjsPromise=import('./vendor/pdf.mjs').then(m=>{
  m.GlobalWorkerOptions.workerSrc=new URL('./vendor/pdf.worker.mjs',import.meta.url).href;
  return m;
 }).catch(e=>{pdfjsPromise=null;throw e});
 return pdfjsPromise;
}
export function disposeNativePreview(){
 serial++;
 const old=active;active=null;
 if(old){old.observer?.disconnect();old.doc?.destroy().catch(()=>{});}
}
export async function renderNativePreview(host,blob,isStale=()=>false){
 disposeNativePreview();
 const id=serial,pdfjs=await library();
 const task=pdfjs.getDocument({data:new Uint8Array(await blob.arrayBuffer()),isEvalSupported:false,useSystemFonts:false});
 const doc=await task.promise;
 if(id!==serial||isStale()){await doc.destroy();throw new DOMException('旧预览已取消','AbortError')}
 const run={doc,observer:null,pages:[],painting:new Set()};active=run;
 const fragment=document.createDocumentFragment();
 for(let n=1;n<=doc.numPages;n++){
  const page=await doc.getPage(n);
  if(id!==serial||isStale())throw new DOMException('旧预览已取消','AbortError');
  const size=page.getViewport({scale:1});
  const element=document.createElement('section');element.className='typst-page browser-paper-page everflow-native-page';
  element.dataset.page=String(n);element.style.setProperty('--paper-width',size.width/72*25.4+'mm');
  element.style.setProperty('--paper-height',size.height/72*25.4+'mm');
  element.setAttribute('aria-label','Typst PDF 第 '+n+' 页');
  const canvas=document.createElement('canvas');canvas.style.cssText='display:block;width:100%;height:100%;';element.appendChild(canvas);
  fragment.appendChild(element);run.pages.push({page,element,canvas});
 }
 if(!run.pages.length)throw Error('PDF 没有页面');
 if(id!==serial||isStale())throw new DOMException('旧预览已取消','AbortError');
 host.replaceChildren(fragment);
 async function paint(n){
  const entry=run.pages[n-1];if(!entry||entry.element.dataset.painted||run.painting.has(n)||id!==serial||isStale())return;
  run.painting.add(n);
  try{
   const scale=Math.min(2.2,Math.max(1.35,window.devicePixelRatio||1));
   const vp=entry.page.getViewport({scale:96/72*scale});
   entry.canvas.width=Math.ceil(vp.width);entry.canvas.height=Math.ceil(vp.height);
   await entry.page.render({canvasContext:entry.canvas.getContext('2d',{alpha:false}),viewport:vp,background:'#ffffff'}).promise;
   if(id===serial)entry.element.dataset.painted='true';
  }catch(e){if(id===serial){entry.element.dataset.renderError=String(e);throw e}}
  finally{run.painting.delete(n)}
 }
 await paint(1);
 if(id!==serial||isStale())throw new DOMException('旧预览已取消','AbortError');
 if('IntersectionObserver' in window){
  run.observer=new IntersectionObserver(entries=>entries.forEach(e=>{if(e.isIntersecting)paint(Number(e.target.dataset.page)).catch(console.error)}),{root:host,rootMargin:'400px 0px'});
  run.pages.forEach(p=>run.observer.observe(p.element));
 }else for(let n=2;n<=doc.numPages;n++)await paint(n);
 return {status:'ready',pageCount:doc.numPages,scales:{},engine:'typst-native'};
}
