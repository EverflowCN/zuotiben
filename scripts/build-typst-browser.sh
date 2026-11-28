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
