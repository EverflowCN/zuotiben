#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
npm install --prefix "$temp" --no-audit --no-fund --ignore-scripts --save-exact @jsfi/typst-wasm@0.1.0
rm -rf typst/vendor
mkdir -p typst/vendor/exam-zh-next typst/vendor/cjk
cp -a "$temp/node_modules/@jsfi/typst-wasm" typst/vendor/compiler
curl --fail --location --retry 3 --output "$temp/exam.tar.gz" https://packages.typst.org/preview/exam-zh-next-0.1.0.tar.gz
python3 - "$temp/exam.tar.gz" "$root/typst/vendor/exam-zh-next" <<'PY'
import sys,tarfile,pathlib
with tarfile.open(sys.argv[1]) as t:
    for member in t.getmembers():
        p=pathlib.PurePosixPath(member.name)
        if p.is_absolute() or '..' in p.parts or not (member.isfile() or member.isdir()):
            raise RuntimeError('Unsafe archive member: '+member.name)
    t.extractall(sys.argv[2])
PY
if [[ ! -f /usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc ]]; then
  sudo apt-get update
  sudo apt-get install -y fonts-noto-cjk
fi
for name in NotoSerifCJK-Regular NotoSerifCJK-Bold NotoSansCJK-Regular NotoSansCJK-Bold; do
  cp "/usr/share/fonts/opentype/noto/$name.ttc" typst/vendor/cjk/
done
cp /usr/share/doc/fonts-noto-cjk/copyright typst/vendor/cjk/LICENSE.txt
cat > "$temp/smoke.mjs" <<'JS'
import {readFile,writeFile,readdir} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import {Compiler,initSync} from '@jsfi/typst-wasm';
import {defaultFontUrls} from '@jsfi/typst-wasm/fonts';
const vendor=process.argv[2], pkgRoot=path.join(import.meta.dirname,'node_modules/@jsfi/typst-wasm');
const relative=u=>'compiler/'+path.relative(pkgRoot,fileURLToPath(u)).split(path.sep).join('/');
const wasmUrl=import.meta.resolve('@jsfi/typst-wasm/typst_wasm_bg.wasm');
const binding=relative(import.meta.resolve('@jsfi/typst-wasm')),wasm=relative(wasmUrl);
const fonts=[...defaultFontUrls.map(relative),...(await readdir(path.join(vendor,'cjk'))).filter(x=>x.endsWith('.ttc')).map(x=>'cjk/'+x)];
async function walk(dir,prefix=''){
 const result=[];for(const e of await readdir(dir,{withFileTypes:true})){
  const n=prefix+e.name;if(e.isDirectory())result.push(...await walk(path.join(dir,e.name),n+'/'));else if(e.isFile())result.push(n);
 }return result;
}
const packageFiles=await walk(path.join(vendor,'exam-zh-next'));
if(!packageFiles.includes('typst.toml'))throw Error('Invalid exam package');
const siteRoot=path.resolve(vendor,'../..');
const oldBase='paper/assets/vendor/typst/';
const everflowFonts=['FandolSong-Regular.otf','FandolSong-Bold.otf','FandolHei-Regular.otf','FandolHei-Bold.otf','FandolKai-Regular.otf','TeXGyreTermesX-Regular.otf','TeXGyreTermesX-Bold.otf','TeXGyreTermesX-Italic.otf','XITS-Regular.otf','XITS-Bold.otf','XITSMath-Regular.otf'].map(f=>oldBase+'fonts/'+f);
const everflowFiles=[
 {path:'/everflow-template.typ',url:'paper/editor/everflow-template.txt'},
 {path:'/zuotiben-qr.svg',url:'paper/assets/zuotiben-qr.svg'},
 ...(await walk(path.join(siteRoot,oldBase,'mitex'))).map(f=>({path:'/vendor/typst/mitex/'+f,url:oldBase+'mitex/'+f}))
];
const manifest={binding,wasm,fonts,packageFiles,everflowFonts,everflowFiles};
await writeFile(path.join(vendor,'manifest.json'),JSON.stringify(manifest));
initSync({module:await readFile(new URL(wasmUrl))});
const c=new Compiler();for(const f of fonts)c.addFont(await readFile(path.join(vendor,f)));
for(const f of packageFiles)c.addPackageFile('@preview/exam-zh-next:0.1.0','/'+f,await readFile(path.join(vendor,'exam-zh-next',f)));
c.addFile('/main.typ',await readFile(path.join(vendor,'../example.typ')));c.setMain('/main.typ');
for(const mode of ['student','teacher']){
 c.setInputs({'exam-mode':mode});const {pdf,diagnostics}=c.compilePdf({timestamp:0});console.log(mode,diagnostics);
 if(!pdf||Buffer.from(pdf.subarray(0,5)).toString()!=='%PDF-'||diagnostics.some(d=>d.severity==='error'))throw Error('Typst smoke test failed: '+mode);
 await writeFile(path.join(import.meta.dirname,mode+'.pdf'),pdf);
}
const student=await readFile(path.join(import.meta.dirname,'student.pdf')),teacher=await readFile(path.join(import.meta.dirname,'teacher.pdf'));
if(student.equals(teacher))throw Error('Student/teacher output identical');
JS
node "$temp/smoke.mjs" "$root/typst/vendor"
echo 'Typst vendor assets and student/teacher PDF smoke test complete.'
# Verify searchable text and real paper geometry, not just the PDF magic bytes.
if ! command -v pdftotext >/dev/null || ! command -v pdfinfo >/dev/null; then
  sudo apt-get update
  sudo apt-get install -y poppler-utils
fi
# Validate original Everflow assets separately; no private template data is used.
node --input-type=module - "$root" <<'JS'
import fs from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
import {execFileSync} from 'node:child_process';
const root=process.argv[2],vendor=path.join(root,'typst/vendor'),m=JSON.parse(fs.readFileSync(path.join(vendor,'manifest.json'),'utf8'));
const runtime=await import(pathToFileURL(path.join(vendor,m.binding)));
runtime.initSync({module:fs.readFileSync(path.join(vendor,m.wasm))});
const c=new runtime.Compiler();
const {adaptMother}=await import(pathToFileURL(path.join(root,'typst/everflow-parity.mjs')));
for(const f of m.everflowFonts)c.addFont(fs.readFileSync(path.join(root,f)));
for(const item of m.everflowFiles){
 let content=fs.readFileSync(path.join(root,item.url));
 if(item.path==='/everflow-template.typ')content=Buffer.from(adaptMother(content.toString('utf8')));
 c.addFile(item.path,content);
}
const watermark=fs.readFileSync(path.join(root,'paper/assets/watermark/water.png')).toString('base64');
c.addFile('/watermark/water-9.svg',new TextEncoder().encode('<svg xmlns="http://www.w3.org/2000/svg" width="175" height="900"><image href="data:image/png;base64,'+watermark+'" width="175" height="900" opacity="0.09"/></svg>'));
const {buildTypstSource}=await import(pathToFileURL(path.join(root,'paper/editor/typst-parity-source.js')));
globalThis.window=globalThis;
await import(pathToFileURL(path.join(root,'paper/editor/template-modes.js')));
const state={title:'Everflow 原模板公开测试',template:'exam',layout:'a4',exportDate:'2026-11-28',questions:[{content:'公开测试题：计算 $1+1$。',section:'选择题',options:['1','2','3','4'],showOptions:true}]};
for(const [template,layout] of [['exam','a4'],['exam','a3'],...['compact','standard','loose','single','padl','padp'].map(layout=>['book',layout])]){
 const spec=globalThis.EverflowTemplateModes?.mode(template,layout);
 if(!spec)throw Error('Unknown layout '+template+'/'+layout);
 c.addFile('/main.typ',new TextEncoder().encode(buildTypstSource({...state,template,layout},spec)));
 c.setMain('/main.typ');const {pdf,diagnostics}=c.compilePdf({timestamp:0});
 console.log('Original Everflow',template,layout,JSON.stringify(Array.from(diagnostics||[],d=>({severity:String(d.severity??''),message:String(d.message??''),path:String(d.path??d.file??''),line:d.line,hints:Array.from(d.hints||[],String),keys:Object.getOwnPropertyNames(Object.getPrototypeOf(d))})),null,2));
 if(!pdf||Buffer.from(pdf.subarray(0,5)).toString()!=='%PDF-'||diagnostics.some(d=>d.severity==='error'||d.severity==='warning'))throw Error('Everflow original-template compile failed');
 const extracted=execFileSync('pdftotext',['-','-'],{input:Buffer.from(pdf)}).toString('utf8').replace(/\s+/g,'');
 if(!extracted.includes('公开测试题'))throw Error('Missing searchable question text: '+template+'/'+layout);
 const info=execFileSync('pdfinfo',['-f','2','-l','2','-'],{input:Buffer.from(pdf)}).toString('utf8');
 const size=info.match(/Page\s+2\s+size:\s*([\d.]+)\s+x\s+([\d.]+)\s+pts/);
 if(!size)throw Error('Body page missing: '+info);
 const expected=[spec.widthMm*72/25.4,spec.heightMm*72/25.4];
 if(expected.some((v,i)=>Math.abs(v-Number(size[i+1]))>1))throw Error('Body page geometry mismatch: '+info);
 console.log('Verified searchable text and page geometry',template,layout,size[1],size[2]);
}
if(process.env.EVERFLOW_REVIEW_DIR){
 const review=path.resolve(process.env.EVERFLOW_REVIEW_DIR);
 fs.mkdirSync(review,{recursive:true});
 const questions=Array.from({length:12},(_,i)=>({
  content:i===1?'第二题题干：设矩阵 $A=\\begin{bmatrix}1&2\\\\3&4\\end{bmatrix}$，计算行列式。':i===2?'第三题题干：'+('这是需要自动换行并保持悬挂缩进的测试正文。'.repeat(7)):'题干测试 '+(i+1)+'：计算 $1+1$。',
  section:'选择题',options:['1','2','3','4'],showOptions:true
 }));
 const spec=globalThis.EverflowTemplateModes.mode('exam','a4');
 c.addFile('/main.typ',new TextEncoder().encode(buildTypstSource({...state,title:'题号对齐测试',questions},spec)));
 c.setMain('/main.typ');
 const {pdf,diagnostics}=c.compilePdf({timestamp:0});
 if(!pdf||diagnostics.some(d=>d.severity==='error'||d.severity==='warning'))throw Error('Numbering fixture: '+JSON.stringify(Array.from(diagnostics||[],d=>({severity:d.severity,message:d.message}))));
 fs.writeFileSync(path.join(review,'Everflow-numbering-A4.pdf'),pdf);
}
JS
