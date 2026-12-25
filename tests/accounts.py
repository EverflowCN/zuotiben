from playwright.sync_api import sync_playwright
import json
with sync_playwright() as w:
 b=w.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
 p=b.new_page();p.set_default_timeout(6000)
 base='http://localhost:8080'
 outage=False;notes=[];owner=False;scope=None;settings={"site_title":"模拟题本","new_label":"29 届","new_year":"2029","old_label":"28 届","old_year":"2028","font_size":"17"};errors=[];calls=[];books=[]
 def route(r):
  url=r.request.url
  if url.startswith(base):return r.continue_()
  if url.startswith('https://model.example.org/'):return r.fulfill(json={'choices':[{'message':{'content':'test answer'}}]},headers={'Access-Control-Allow-Origin':'*'})
  if 'supabase.co' not in url:return r.fulfill(body='')
  path=url.split('/')[-1];body=r.request.post_data_json or {} if r.request.post_data else {}
  calls.append(path)
  data={};status=200
  if path=='user':
   if r.request.headers.get('authorization')=='Bearer stale':status=401
   data={'email':'test@example.org','email_confirmed_at':'now'}
  if path=='verify' or path.startswith('token'):data={'access_token':'ok','refresh_token':'rr'}
  if path=='ztb_manage':
   if not owner and not scope:status=403
   data={'can_feedback':scope=='review','can_books':scope=='books','can_style':scope=='style','owner':owner,'style':{'cols':3,'density':'normal','theme':'ink'}}
  if path=='ztb_notes':
   a=body['args'];op=body['op']
   if op=='submit':notes.append(dict(**a,id=len(notes),state='pending',rev=1,created='2026-12-25',reply='',display_text=''))
   if op=='list':data=[n for n in notes if n['state']==a['state']]
   if op=='public':notes[a['id']].update(**a,state='public')
   if op=='wall':data=[dict(category=n['category'],material=n['material'],public_title=n['public_title'],kind=n['kind'],display_text=n['display_text'],reply=n['reply'],day='2026-12-25') for n in notes if n['state']=='public']
  if outage and path in ('ztb_style','ztb_catalog'):return r.abort()
  if path=='ztb_style':data=settings
  if path=='ztb_access':data=[dict(email='test@example.org',uid='abc')]
  if path=='ztb_books':
   if body.get('op')=='save':body['args']['year']=int(body['args']['year']);books.append({**body['args'],'id':1,'created_at':'2026-01-01'})
   if body.get('op') in ['trash','restore']:
    assert len(body['args']['items'])==1
    books[0]['deleted_at']='2026-12-24' if body['op']=='trash' else None
   data=books
  if path=='ztb_catalog':data=books
  r.fulfill(status=status,json=data,headers={'Access-Control-Allow-Origin':'*'})
 p.route('**/*',route);p.on('pageerror',lambda e:(errors.append(str(e)),print(e)));p.on('dialog',lambda d:d.accept())
 def go(url):p.goto(base+url);p.wait_for_timeout(180)
 def size(x,y):p.set_viewport_size(dict(width=x,height=y))
 def fit():print(p.url,p.evaluate('[innerWidth,document.documentElement.scrollWidth]'));assert p.evaluate('document.documentElement.scrollWidth<=innerWidth')
 size(360,780);go('/account/?manage=1');fit()
 p.click('[data-register-panel] summary')
 for k,v in [('email','test@example.org'),('password','Example123!'),('password-confirm','Example123!')]:p.fill('[data-register-'+k+']',v)
 p.click('[data-register-send]');p.fill('[data-register-otp-boxes] input:first-child','123456');p.click('[data-register-verify]');p.wait_for_selector('#noAccess');p.click('#apply');p.wait_for_timeout(130);assert 'ztb_access' in calls;fit()
 p.evaluate("sessionStorage.setItem('ztb-access','stale')");go('/account/');assert 'token?grant_type=refresh_token' in calls and p.evaluate("sessionStorage.getItem('ztb-access')")== 'ok'
 p.click('#logout');p.fill('[data-auth-email]','test@example.org');p.fill('[data-auth-password]','Example123!');p.click('[data-login-password]');p.wait_for_selector('#apply')
 owner=True;p.click('#check');p.click('#panel');p.wait_for_selector('#add');fit();p.click('#role');p.click('#requests button:first-of-type');p.click('[data-page=books]');p.click('#add');p.fill('[name=name]','Test');p.fill('#links input[type=url]','https://pan.baidu.com/s/test');p.click('#plus');p.fill('#links div:last-child input:first-child','备用');p.fill('#links div:last-child input[type=url]','https://pan.quark.cn/s/test');p.fill('#links div:last-child input:nth-child(3)','复制备用');p.click('#submit');p.wait_for_timeout(200);print('save',len(books),p.inner_text('#error'));assert books
 scope='style';owner=False;go('/manage/');assert p.is_visible('#styleForm') and not p.is_visible('#add') and not p.is_visible('#role');fit()
 scope='books';go('/manage/');assert p.is_visible('#add') and not p.is_visible('[data-page=styleForm]')
 p.click('.actions .bulk-danger');p.click('[data-filter=trash]');p.wait_for_selector('.actions button');assert books[0]['deleted_at'];p.click('.actions button');p.click('[data-filter=""]');p.wait_for_selector('.actions .bulk-danger');assert not books[0]['deleted_at'];fit()
 go('/');p.wait_for_selector('text=29 届');assert p.title()=='模拟题本';assert p.get_by_placeholder('搜索 2029 年资料...').count()==1;print(p.locator('body').inner_text()[:245]);p.context.grant_permissions(['clipboard-read','clipboard-write']);p.wait_for_selector('.card-links button');assert p.locator('.card-links a').count()==2
 for name,href in [('复制链接','https://pan.baidu.com/s/test'),('复制备用','https://pan.quark.cn/s/test')]:
  p.get_by_role('button',name=name,exact=True).click();p.wait_for_function('(v)=>navigator.clipboard.readText().then(s=>s===v)',arg=href)
 fit();p.click('#open');p.wait_for_selector('article a');assert p.locator('article a').count()==2
 p.click('#ai')
 for x,y in [(320,640),(390,844),(768,1024),(1024,768),(700,390)]:
  size(x,y);p.wait_for_timeout(90);fit();box=p.locator('aside iframe').bounding_box();print(box);assert box['width']>=x-4 and box['height']>y-100
 assert p.locator('aside iframe').get_attribute('src').endswith('/chat/')
 go('/chat/');p.click('#show');p.set_input_files('#file',[dict(name='old.md',mimeType='text/markdown',buffer=b'old'),dict(name='second.txt',mimeType='text/plain',buffer=b'next')]);p.wait_for_selector('.item');assert p.locator('.item').count()==2
 p.click('#bulk');p.click('#all');p.click('#move');p.reload();p.click('#show');p.click('#bin');assert p.locator('.item').count()==2
 p.click('#bulk');p.click('#all');p.click('#move');p.click('#bin');p.click('#bulk');p.click('#old');assert p.locator('.item').count()==0
 p.click('#bin');p.click('#bulk');p.click('#all');p.click('#purge');assert p.locator('.item').count()==0;fit()
 p.click('#hide');p.click('#config');p.fill('#endpoint','https://model.example.org/v1/chat/completions');p.fill('#model','fixture');p.fill('#key','fixture');p.click('#settings .primary');p.fill('textarea','question');p.click('#composer button');p.wait_for_selector('article.assistant');assert p.inner_text('article.assistant')=='test answer';fit()
 size(360,780);go('/');p.click('a[href="/feedback/"]');fit()
 for i in range(3):
  p.locator('nav button').nth(i).click();p.click('#open');fit()
  if not i:p.click('#types button:nth-of-type(2)');p.fill('#chapter','P25 第3题')
  p.fill('#subject','高数');p.fill('#body','测试说明'+str(i));p.click('#send');p.wait_for_selector('section [role=status]')
 assert len(notes)==3 and not p.locator('article').count()
 scope='review';go('/manage/');p.wait_for_selector('#noteList article');fit();assert not p.is_visible('#books') and not p.is_visible('#role')
 p.locator('#noteList article input').first.fill('公开书名');p.locator('#noteList textarea').first.fill('审核后的摘要');p.get_by_text('审核并公开').first.click();p.wait_for_timeout(250)
 go('/feedback/');p.wait_for_selector('.book');assert not p.is_visible('article');p.click('.book summary');p.wait_for_selector('article');assert '审核后的摘要' in p.inner_text('section') and '测试说明' not in p.inner_text('section')
 p.click('#categories button:nth-child(2)');assert not p.locator('.book').count();p.fill('#search','公开书名');assert p.is_visible('article');fit()
 size(1280,800);fit();p.click('#open');fit();p.click('#cancel')
 outage=True
 go('/');p.wait_for_selector('#catalog-error');assert p.get_by_placeholder('搜索 2029 年资料...').count()==1
 p.evaluate("localStorage.removeItem('ztb-public-settings-v21')")
 go('/');p.wait_for_selector('#catalog-error');assert p.get_by_placeholder('搜索 2028 年资料...').count()==1;assert '2026 年资料' not in p.inner_text('body')
 p.get_by_text('27 届',exact=True).click();assert p.get_by_placeholder('搜索 2027 年资料...').count()==1
 p.get_by_text('资料服务暂不可用，请刷新重试。',exact=True).wait_for()
 p.wait_for_timeout(500);assert p.is_visible('#catalog-error button')
 outage=False
 p.click('#catalog-error button');p.wait_for_selector('.card-links button')
 print('Fallback and recovery passed')
 assert not errors,errors
