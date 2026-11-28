import {adaptMother} from './everflow-parity.mjs';
// Typst 0.15.1 WASM; all project content is handled in this worker.
const manifestUrl=new URL('./vendor/manifest.json',import.meta.url);
const base=new URL('./vendor/',import.meta.url);
async function bytes(url){const r=await fetch(url);if(!r.ok)throw Error('资源加载失败: '+r.status+' '+url);return new Uint8Array(await r.arrayBuffer())}
self.onmessage=async({data})=>{
 try{
  const r=await fetch(manifestUrl);if(!r.ok)throw Error('编译资源尚未部署，请检查 Pages 构建。');
  const m=await r.json();const {default:init,Compiler}=await import(new URL(m.binding,base).href);
  await init({module_or_path:new URL(m.wasm,base)});
  const c=new Compiler();
  self.postMessage({stage:'正在加载中文及数学字体…'});
  const legacy=data.profile==='everflow';
  const site=new URL('../../',base);
  for(const path of legacy?m.everflowFonts:m.fonts)c.addFont(await bytes(new URL(path,legacy?site:base)));
  if(legacy){
   for(const item of m.everflowFiles){
    let content=await bytes(new URL(item.url,site));
    if(item.path==='/everflow-template.typ'){
     // Use the legacy family name (name ID 1) exposed by the original font.
     content=new TextEncoder().encode(adaptMother(new TextDecoder().decode(content)));
    }
    c.addFile(item.path,content);
   }
   for(const item of data.files||[])c.addFile(item.path,new Uint8Array(item.bytes));
  }
  self.postMessage({stage:'正在加载 exam-zh-next 0.1.0…'});
  for(const path of m.packageFiles)c.addPackageFile('@preview/exam-zh-next:0.1.0','/'+path,await bytes(new URL('exam-zh-next/'+path,base)));
  c.addFile('/main.typ',new TextEncoder().encode(data.source));c.setMain('/main.typ');c.setInputs({'exam-mode':data.mode==='teacher'?'teacher':'student'});
  self.postMessage({stage:'正在生成 PDF…'});
  const {pdf,diagnostics:raw}=c.compilePdf();
  // WASM-backed Diagnostic instances must be materialized before crossing Worker boundaries.
  const diagnostics=Array.from(raw||[],d=>({severity:String(d.severity??''),message:String(d.message??''),path:String(d.path??d.file??''),line:d.line==null?null:Number(d.line),hints:Array.from(d.hints||[],String)}));
  if(pdf){const copy=Uint8Array.from(pdf);self.postMessage({pdf:copy,diagnostics},[copy.buffer])}else self.postMessage({diagnostics});
 }catch(e){self.postMessage({error:String(e)})}
};