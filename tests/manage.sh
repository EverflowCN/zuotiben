#!/usr/bin/env bash
set -euo pipefail
node --check --input-type=module < site/assets/index.js
grep -Fq 'href:"/feedback/"' site/assets/index.js
grep -Fq 'children:"通用"' site/assets/index.js
tmp=$(mktemp -d)
cp -R site "$tmp/web"
cd "$tmp/web"
# The fake transport lives in this throwaway copy only. Production files stay intact.
python3 - <<'PY'
from pathlib import Path
p=Path("manage/index.html")
script="""<script>
const get=id=>document.getElementById(id);
const assert=(ok,label)=>{if(!ok)throw new Error(label)};
assert(get('workspace').hidden,'initial gate');
sessionStorage.setItem('ztb-access','fixture');
const books=[{name:'代数练习',category:'数学',state:'live',year:2026,id:'test',created_at:'2026-01-01',priority:0}];
window.confirm=()=>true;
let created=false,invited=false;
window.fetch=async(url,opts)=>{
 const {op,args}=JSON.parse(opts.body);
 if(url.endsWith('ztb-admin-accounts')){
  if(op==='create')created=args.name==='demo_123'&&args.password.length>=12;
  if(op==='invite')invited=args.email==='test@example.org';
  return Response.json({ok:true})
 }
 if(url.endsWith('ztb_notes'))return Response.json(['error','want'].map(kind=>({kind,id:kind,rev:1,subject:'sample',created:'2026-01-01',body:'private sample',display_text:'',reply:''})));
 if(url.endsWith('ztb_import_admin')&&op==='switch'){
  if(!window.checkedSwitch){window.checkedSwitch=true;return new Response('{}',{status:400})}
  window.importEnabled=args.enabled;
 }
 if(url.endsWith('ztb_import_admin'))return Response.json({enabled:!!window.importEnabled,today:0,count:1,accounts:[{uid:'demo',email:'admin@example.org',used:0}],pending:[{id:'1',email:'demo',item:{url:'https://pan.baidu.com/s/example',year:2026,name:'示例',cover:'https://example.org/image.jpg',tags:[{"icon":"作者","color":"#345ca5","bg":"#e6efff","symbol":"","radius":8,"outline":false,"text":"李林"},{"icon":"书本","color":"#b7394b","bg":"#ffe9ed","symbol":"","radius":8,"outline":false,"text":"王道"},{"icon":"作者","color":"#7042dc","bg":"#eee8ff","symbol":"","radius":8,"outline":false,"text":"张宇"},{"icon":"自定","color":"#2468a9","bg":"#e6f2ff","symbol":"⭐","radius":8,"outline":false,"text":"考研"}]}}],secret:op==='issue'?'mock-key':null});
 if(url.endsWith('ztb_manage'))return Response.json({owner:true,style:{theme:'ink',cols:3,density:'regular'},accounts:window.demoAdmins||[],invitations:[]});
 if(!url.endsWith('ztb_books'))throw Error('unexpected route');
 if(op==='save')books[0]=args; if(op==='bulk_state')books[0].state=args.state;
 return Response.json(books)
};
addEventListener('load',async()=>{
 try {
 const tick=()=>new Promise(done=>setTimeout(done,80));
 await tick();
 assert(!get('workspace').hidden&&get('login').hidden,'permission gate');
 assert(get('rows').textContent.includes('代数练习'),'books');
 const aligned=(selector,label)=>{
 const rects=[...document.querySelectorAll(selector)].filter(e=>e.getClientRects().length).map(e=>e.getBoundingClientRect());
 assert(rects.length>=2&&rects.every(r=>Math.abs(rects[0].top-r.top)<1&&Math.abs(rects[0].bottom-r.bottom)<1),label+' '+innerWidth+' '+rects.map(r=>r.top+'-'+r.bottom).join(','));
 };
 aligned('#books .bar button','filters');
 aligned('#rows .row:first-child .actions button','actions');
 const fit=()=>assert(document.documentElement.scrollWidth<=innerWidth+1,'overflow '+innerWidth);
 fit();
 document.querySelectorAll('.actions button')[1].click();await tick();
 assert(document.querySelector('.pin'),'pin');
 document.querySelector('[data-page="styleForm"]').click();
 fit();if(innerWidth>=360)aligned('#styleForm .ui-grid .pick-trigger','style');
 const themePick=document.querySelector('select[name=theme]').nextElementSibling.firstChild;themePick.click();
 const swatch=document.querySelector('[data-swatch="jade"]');assert(swatch,'theme swatch');swatch.click();
 assert(document.documentElement.style.getPropertyValue('--accent')==='#176554','live theme preview');
 get('resetStyle').click();assert(document.documentElement.style.getPropertyValue('--accent')==='#3979b9','restore saved theme');
 themePick.click();document.querySelector('[data-swatch="plum"]').click();document.querySelector('[data-page="books"]').click();
 assert(document.documentElement.style.getPropertyValue('--accent')==='#3979b9','discard unsaved preview');
 const bulk=label=>[...document.querySelectorAll('.bulk-bar button')].find(b=>b.textContent===label);
 assert([...document.querySelectorAll('select')].every(s=>s.hidden),'no native select visible');
 for(let i=1;i<=10;i++)books.push({...books[0],id:'fixture-'+i,url:'https://example.org/'+i});
 get('refresh').click();await tick();
 bulk('选本页').click();bulk('撤销勾选').click();assert(!get('rows').querySelector('input:checked'),'undo page');
 bulk('选本页').click();get('next').click();
 assert(!get('rows').querySelector('input:checked')&&document.querySelector('.bulk-bar span').textContent.includes('10 / 11'),'page scope');
 get('prev').click();assert(get('rows').querySelectorAll('input:checked').length===10,'selection preserved');
 get('resetBooks').click();
 get('stats').querySelector('[data-filter="trash"]').click();assert(!get('trashInfo').hidden,'trash info');
 get('resetBooks').click();
 get('missingLinks').click();assert(get('rows').children.length===1,'exclude linked');
 books.splice(1);get('refresh').click();await tick();
 assert(get('missingLinks').getAttribute('aria-pressed')==='true','missing filter');
 get('rows').querySelector('summary').click();await tick();assert(get('rows').textContent.includes('暂无简介'),'preview');
 bulk('选本页').click();assert(bulk('取消本页'),'page select');
 get('resetBooks').click();assert(!get('rows').querySelector('input:checked'),'reset');
 bulk('正选 / 全选').click();assert(get('rows').querySelector('input:checked'),'select all');
 bulk('反选').click();assert(!get('rows').querySelector('input:checked'),'invert selection');
 bulk('正选 / 全选').click();bulk('一键下架').click();await tick();assert(books[0].state==='offline','bulk offline');
 bulk('正选 / 全选').click();bulk('批量上架').click();await tick();assert(books[0].state==='live','bulk publish');fit();
 get('add').click();assert(get('drawer').open,'editor');
 const year=get('editor').elements.namedItem('year'),pick=year.nextElementSibling.firstChild;
 assert(!year.value&&pick.textContent==='请选择','placeholder');
 assert(get('markFace').nextElementSibling.firstChild.disabled,'disabled font');
 pick.click();document.querySelector('.pick-pop [role=option]').click();
 assert(year.value==='2026','year picked');pick.click();
 assert(document.querySelector('.pick-pop [aria-selected=true]'),'check mark');
 pick.click();
 const dt=new DataTransfer(), canvas=document.createElement('canvas');
 dt.items.add(new File([Uint8Array.from(atob(canvas.toDataURL().split(',')[1]),c=>c.charCodeAt(0))],'test.png',{type:'image/png'}));
 const dropData=new DataTransfer();dropData.items.add(dt.files[0]);
 get('thumbFile').files=dt.files;await get('thumbFile').onchange();
 assert(get('thumbView').src.startsWith('data:image/jpeg;base64,')&&get('thumbView').src.length<=8192,'thumbnail conversion');
 assert(!get('imageRow').hidden&&get('imageName').textContent==='test.jpg','file row');
 get('moreImage').click();assert(!get('imageActions').hidden,'upload menu');
 get('openImage').click();assert(get('imageZoom').open,'preview');get('closeZoom').click();
 get('removeImage').click();assert(get('imageRow').hidden,'remove file');
 await get('dropImage').ondrop(new DragEvent('drop',{dataTransfer:dropData,bubbles:true,cancelable:true}));
 assert(!get('imageRow').hidden,'dropped file '+get('thumbHint').textContent);
 get('thumbUrl').value='https://example.org/book.jpg';get('thumbUrl').oninput();
 get('thumbClear').click();assert(!get('thumbUrl').value&&get('thumbView').hidden,'thumbnail reset');
 for(const word of ['武','精选','数学二']){
 get('markText').value=word;get('markText').dispatchEvent(new Event('input',{bubbles:true}));
 const demo=get('markDemo');assert(demo.textContent===word&&demo.scrollHeight<=demo.clientHeight+1,'fit mark');
 }
 const tags=get('tagButtons').children;
 tags[6].click();tags[7].click();await tick();
 const icon=get('tagList').querySelector('.pick-trigger');icon.click();
 const lookup=document.querySelector('.pick-pop input');assert(lookup,'icon search');
 lookup.value='星标';lookup.dispatchEvent(new Event('input'));
 assert(document.querySelectorAll('.pick-pop [role=option]').length===1,'filter icons');
 document.querySelector('.pick-pop [role=option]').click();await tick();
 assert(get('tagList').querySelector('select').value==='星标','picked icon');
 assert(get('tagPreview').textContent==='李林王道','tag preview');
 get('tagList').querySelectorAll('button:not(.pick-trigger)')[1].click();
 assert(get('tagPreview').textContent==='王道李林','tag sort');
 get('tagList').querySelectorAll('button:not(.pick-trigger)')[2].click();
 assert(get('tagPreview').textContent==='李林','tag remove');
 get('markReset').click();assert(!get('markDemo').textContent,'reset mark');
 assert(get('bookJump').children.length===3,'editor navigation');
 const drawer=get('drawer'), body=get('drawerBody'), title=drawer.querySelector('header'), actions=drawer.querySelector('footer');
 assert(body&&body.scrollTop===0,'editor starts at top');
 for(const anim of drawer.getAnimations({subtree:true}))if(anim.effect.getTiming().iterations!==Infinity)anim.finish();
 await tick();
 aligned('#editor .drawer-pin .pin-toggle,#editor .drawer-pin input[type=number]','pin');
 if(innerWidth>=360)aligned('#markPanel .pair:first-of-type .pick-trigger,#markColor,#markFace+.pick-wrap button','mark');
 aligned('#tagList>div:first-child label:first-child input,#tagList>div:first-child .pick-trigger','tags');
 const initialHeader=title.getBoundingClientRect().top,initialFooter=actions.getBoundingClientRect().bottom;
 for(let i=0;i<4;i++)get('plus').click();
 assert(get('links').children.length===5,'add links');
 const first=get('links').firstElementChild;
 const [name,link,caption,remove]=first.children;
 assert(link.getBoundingClientRect().top>=name.getBoundingClientRect().bottom+7,'link row gap');
 assert(caption.getBoundingClientRect().top>=link.getBoundingClientRect().bottom+7,'caption row gap');
 assert(getComputedStyle(first).display==='grid','link card layout');
 assert(body.scrollHeight>body.clientHeight,'drawer body scrolls');
 assert(body.scrollWidth<=body.clientWidth+1,'no drawer body horizontal overflow');
 body.scrollTop=body.scrollHeight;await tick();
 assert(body.scrollTop>0,'editor scrolled');
 assert(Math.abs(title.getBoundingClientRect().top-initialHeader)<1,'header stays visible');
 assert(Math.abs(actions.getBoundingClientRect().bottom-initialFooter)<1,'save stays visible');
 assert(get('submit').getBoundingClientRect().bottom<=drawer.getBoundingClientRect().bottom,'save inside drawer');
 const order=first.querySelector('.link-order');
 order.children[2].click();assert(get('links').children[1]===first,'move link down');
 order.children[1].click();assert(get('links').firstElementChild===first,'move link up');
 remove.click();assert(get('links').children.length===4,'remove link');
 get('cancel').click();get('add').click();assert(body.scrollTop===0,'reopen resets scroll');get('cancel').click();
 assert(!get('drawer').open,'cancel');
 get('importTab').click();await tick();fit();
 assert(get('impPanel').textContent.includes('示例'),'import queue');
 const toggle=()=>get('impPanel').querySelector('button').click();
 toggle();await tick();assert(get('impInfo').textContent.includes('400')&&get('impInfo').textContent.includes('关闭'),'switch failure');
 toggle();await tick();assert(get('impPanel').textContent.includes('已开启'),'enabled');
 toggle();await tick();assert(get('impPanel').textContent.includes('已关闭'),'disabled');
 assert(get('impPanel').querySelectorAll('.ztb-tag').length===4&&get('impPanel').textContent.includes('预览封面')&&!get('impPanel').querySelector('img'),'tags and private preview');fit();
 [...get('impPanel').querySelectorAll('button')].find(b=>b.textContent==='生成密钥').click();await tick();
 assert(get('impPanel').querySelector('input').value==='mock-key','one-time key');
 const noticeName=get('impPanel').querySelector('details input'),noticeBody=get('impPanel').querySelector('details textarea');
 noticeName.value='314';noticeName.oninput();noticeName.closest('details').open=true;fit();
 assert(noticeBody.value.includes('314 管理员')&&noticeBody.value.includes('暂未开放')&&noticeBody.value.includes('"tags"')&&noticeBody.value.includes('"cover"')&&!noticeBody.value.includes('mock-key')&&!noticeBody.value.includes('admin@example.org'),'notice');
 document.querySelector('[data-page="books"]').click();assert(!get('impPanel').children.length,'key cleanup');
 for(const tab of document.querySelectorAll('nav button')){
 tab.click();assert(!document.querySelector('.desk-glide'),'no floating navigation line');await tick();assert(!get(tab.dataset.page).hidden,'navigation');fit()
 }
 assert(get('people').textContent.includes('暂无已授权管理员'),'empty administrator list');
 const refresh=[...get('accounts').querySelectorAll('button')].find(b=>b.textContent==='刷新管理员列表');
 window.demoAdmins=[{email:'demo@example.org',uid:'fixture',can_books:true}];
 assert(refresh,'administrator refresh');refresh.click();await tick();
 assert(get('msg').textContent.includes('管理员列表已刷新'),'administrator refresh result');
 const account=get('people').querySelector('[data-account]');
 account.querySelector('input').click();assert(account.classList.contains('modified'),'scope change');
 account.lastElementChild.click();assert(!account.classList.contains('modified'),'scope rollback');
 get('adminSearch').value='absent';get('adminSearch').dispatchEvent(new Event('input'));assert(account.hidden,'admin search');
 get('adminSearch').value='';get('adminSearch').dispatchEvent(new Event('input'));
 document.querySelector('[data-page="notes"]').click();await tick();
 get('noteKinds').children[1].click();assert(!document.querySelector('.desk-glide'),'no floating filter line');assert(get('noteList').querySelectorAll('article:not([hidden])').length===1,'note filter');
 const note=get('noteList').querySelector('article'),preview=note.querySelector('details');
 note.querySelector('textarea').value='safe summary';note.querySelector('textarea').dispatchEvent(new Event('input'));
 preview.open=true;fit();assert(preview.textContent.includes('safe summary')&&!preview.textContent.includes('private sample'),'preview privacy');
 get('reloadNotes').click();await tick();
 const restored=get('noteList').querySelector('article');
 assert(restored.querySelector('textarea').value==='safe summary','draft recovered');
 restored.querySelector('.note-meter button').click();assert(!restored.querySelector('textarea').value,'discard draft');
 document.querySelector('[data-page="accounts"]').click();await tick();fit();
 get('byName').click();
 assert(get('handle').value.startsWith('ztb_'),'generated name');
 get('handle').value='demo_123';get('createAdmin').click();await tick();
 assert(created&&!get('created').hidden&&get('createdPassword').value.length>=12,'username creation');fit();
 get('byMail').click();assert(!get('createdPassword').value,'clear secret');
 get('accounts').elements.namedItem('email').value='test@example.org';
 get('inviteMail').click();await tick();assert(invited,'invitation');fit();
 dispatchEvent(new PageTransitionEvent('pagehide',{persisted:true}));
 assert(get('workspace').hidden,'history');
 parent.document.body.dataset.smoke='passed';
 }catch(e){parent.document.body.dataset.smoke='failed-'+e.message}
});
</script>"""
p.write_text(p.read_text().replace('<script type="module"',script+'<script type="module"'))
PY
python3 -m http.server 8765 --bind 127.0.0.1 > /dev/null 2>&1 &
server=$!
trap 'kill "$server" || true' EXIT
sleep 1
chromedriver --port=9515 > /dev/null 2>&1 &
driver=$!
trap 'kill "$server" "$driver" || true' EXIT
for i in {1..40}; do
  if curl -fs http://127.0.0.1:9515/status >/dev/null; then break; fi
  sleep .25
done
python3 - <<'PY'
from urllib.request import Request,urlopen
import json,time
def cmd(path,body=None):
 req=Request('http://localhost:9515'+path,json.dumps(body).encode() if body is not None else None,{'Content-Type':'application/json'})
 return json.load(urlopen(req,timeout=30))['value']
for w in [390,768,1366,320]:
 open('check.html','w').write(f"<body><iframe src='/manage/' width='{w}' height='820'></iframe></body>")
 session=cmd('/session',{'capabilities':{'alwaysMatch':{'browserName':'chrome','goog:chromeOptions':{'args':['--headless','--disable-gpu',f'--window-size={w},860']}}}})
 root='/session/'+session['sessionId']
 cmd(root+'/url',{'url':'http://127.0.0.1:8765/check.html'})
 for _ in range(120):
  result=cmd(root+'/execute/sync',{'script':'return document.body.dataset.smoke || ""','args':[]})
  if result:break
  time.sleep(.1)
 print(w,result)
 urlopen(Request('http://localhost:9515'+root,method='DELETE'))
 assert result=='passed',result
PY
