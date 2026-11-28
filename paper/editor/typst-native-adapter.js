// Adapter for the existing Everflow editor. Never overwrite or mutate the old mother template.
import {buildTypstSource} from './typst-parity-source.js?v=20261012-layout4';

export function checkNativeCompatibility(state,spec,answerMode={}){
 const reasons=[];
 if(state.tocEnabled)reasons.push('目录页');
 if(spec.mixed)reasons.push('混合纸张');
 if(state.testVisualConfig)reasons.push('自定义视觉参数');
 if(answerMode.answers||answerMode.explanations)reasons.push('答案或解析显示');
 if(state.questions.some(q=>q.images?.length))reasons.push('题目图片');
 if(state.questions.some(q=>/!\[.*?\]\(|<img\b|\\includegraphics\b/.test([q.content,...(q.options||[])].join('\n'))))reasons.push('内嵌图片');
 if(reasons.length)throw Error('原生 Typst 适配尚未覆盖：'+reasons.join('、')+'。请暂用原有排版导出，避免遗漏内容。');
}
async function watermark(){
 const r=await fetch(new URL('../assets/watermark/water.png',import.meta.url));
 if(!r.ok)throw Error('无法读取原版水印');
 const bytes=new Uint8Array(await r.arrayBuffer());let str='';
 for(let i=0;i<bytes.length;i+=32768)str+=String.fromCharCode(...bytes.subarray(i,i+32768));
 return new TextEncoder().encode('<svg xmlns="http://www.w3.org/2000/svg" width="175" height="900" viewBox="0 0 175 900"><image href="data:image/png;base64,'+btoa(str)+'" width="175" height="900" opacity="0.09" preserveAspectRatio="xMidYMid meet"/></svg>');
}
export async function compileNativePdf(state,spec,answerMode,onProgress=()=>{}){
 checkNativeCompatibility(state,spec,answerMode);
 const source=buildTypstSource(state,spec),water=await watermark();
 return new Promise((resolve,reject)=>{
  let worker,timer;
  const finish=(error,value)=>{clearTimeout(timer);worker?.terminate();error?reject(error):resolve(value)};
  try{
   worker=new Worker(new URL('../../typst/compiler-worker.mjs',import.meta.url),{type:'module'});
   worker.onmessage=({data})=>{
    if(data.stage){onProgress(data.stage);return}
    if(data.error||!data.pdf){finish(Error(data.error||JSON.stringify(data.diagnostics)));return}
    if((data.diagnostics||[]).some(x=>x.severity==='error'||x.severity==='warning')){finish(Error('编译诊断：'+JSON.stringify(data.diagnostics)));return}
    const b=new Uint8Array(data.pdf);
    if(new TextDecoder().decode(b.subarray(0,5))!=='%PDF-'){finish(Error('无效 PDF'));return}
    finish(null,new Blob([b],{type:'application/pdf'}));
   };
   worker.onerror=e=>finish(Error(e.message||'Typst Worker 加载失败'));
   timer=setTimeout(()=>finish(Error('Typst 编译超时')),120000);
   worker.postMessage({profile:'everflow',source,mode:'student',files:[{path:'/watermark/water-9.svg',bytes:water}]});
  }catch(e){finish(e)}
 });
}
