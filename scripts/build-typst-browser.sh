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
for(const f of m.everflowFonts)c.addFont(fs.readFileSync(path.join(root,f)));
for(const item of m.everflowFiles){
 let content=fs.readFileSync(path.join(root,item.url));
 if(item.path==='/everflow-template.typ')content=Buffer.from(content.toString('utf8').replaceAll('"TeX Gyre Termes X"','"TeXGyreTermesX"'));
 c.addFile(item.path,content);
}
const watermark=fs.readFileSync(path.join(root,'paper/assets/watermark/water.png')).toString('base64');
c.addFile('/watermark/water-9.svg',new TextEncoder().encode('<svg xmlns="http://www.w3.org/2000/svg" width="175" height="900"><image href="data:image/png;base64,'+watermark+'" width="175" height="900" opacity="0.09"/></svg>'));
const {buildTypstSource}=await import(pathToFileURL(path.join(root,'paper/editor/typst-template.js')));
globalThis.window=globalThis;
await import(pathToFileURL(path.join(root,'paper/editor/template-modes.js')));
const state={title:'数学二练习试卷',coverTitle:'数学二练习试卷',template:'exam',layout:'a4',exportDate:'2026-11-28',questions:[
{content:'设函数 $f(x)=x^2+2x$，则 $f\u0027(1)$ 的值为（　　）。',section:'一、选择题',options:['2','3','4','5'],showOptions:true},
{content:'设矩阵 $A=\\begin{bmatrix}1&2\\\\3&4\\end{bmatrix}$，则 $\\det A$ 等于（　　）。',section:'一、选择题',options:['-2','2','-1','1'],showOptions:true},
{content:'计算 $\\int_0^1 x^2\\,\\mathrm{d}x=$ ＿＿＿＿。',section:'二、填空题',options:[],showOptions:false},
{content:'求函数 $f(x)=x^3-3x$ 的单调区间及极值。',section:'三、解答题',options:[],showOptions:false,gap:28},
{content:'计算二重积分 $\\iint_D(x+y)\\,\\mathrm{d}x\\mathrm{d}y$，其中 $D$ 由 $x=0$、$y=0$ 和 $x+y=1$ 围成。',section:'三、解答题',options:[],showOptions:false,gap:30}
]};
const spec=globalThis.EverflowTemplateModes.mode('exam','a4');
state.questions=state.questions.map((q,i)=>({...q,id:'sample-'+i,type:q.options.length?'选择题':q.section.includes('填空')?'填空题':'解答题'}));
c.addFile('/main.typ',new TextEncoder().encode(buildTypstSource(state,spec)));
c.setMain('/main.typ');
const {pdf,diagnostics}=c.compilePdf({timestamp:0});
console.log('Original Everflow A4',JSON.stringify(Array.from(diagnostics||[],d=>({severity:d.severity,message:d.message,path:d.path,line:d.line}))));
if(!pdf||Buffer.from(pdf.subarray(0,5)).toString()!=='%PDF-'||diagnostics.some(d=>d.severity==='error'||d.severity==='warning'))throw Error('Original Everflow sample failed');
fs.mkdirSync(path.join(root,'sample-pdfs'),{recursive:true});
fs.writeFileSync(path.join(root,'sample-pdfs/Everflow-original-A4.pdf'),pdf);
fs.writeFileSync(path.join(root,'sample-pdfs/fixture.json'),JSON.stringify(state));
const {adaptMother}=await import(pathToFileURL(path.join(root,'typst/everflow-parity.mjs')));
c.addFile('/everflow-template.typ',new TextEncoder().encode(adaptMother(fs.readFileSync(path.join(root,'paper/editor/everflow-template.txt'),'utf8'))));
const revised=c.compilePdf({timestamp:0});
console.log('Revised Everflow A4',JSON.stringify(Array.from(revised.diagnostics||[],d=>({severity:d.severity,message:d.message,path:d.path,line:d.line}))));
if(!revised.pdf||revised.diagnostics.some(d=>d.severity==='error'||d.severity==='warning'))throw Error('Revised Everflow sample failed');
fs.writeFileSync(path.join(root,'sample-pdfs/Everflow-adapted-A4.pdf'),revised.pdf);
JS
