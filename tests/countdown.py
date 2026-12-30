from playwright.sync_api import sync_playwright
with sync_playwright() as pw:
 b=pw.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
 for width in (320,390,768,1440):
  p=b.new_page(viewport=dict(width=width,height=760))
  p.set_default_timeout(6500)
  p.route('**/*supabase.co/**',lambda r:r.fulfill(json=[] if 'ztb_catalog' in r.request.url else {}))
  p.goto('http://localhost:8080/test/',wait_until='domcontentloaded')
  p.wait_for_selector('#examIntro[open]')
  assert p.locator('#digits .rotor-group').count()==4
  before=p.locator('.rotor-top').all_text_contents()
  p.wait_for_function("document.getElementById('typed').textContent==='zuotiben.top'")
  assert p.locator('.rotor-top').all_text_contents()!=before
  assert p.evaluate("digits.getBoundingClientRect().right<=innerWidth && digits.getBoundingClientRect().left>=0")
  assert p.evaluate('examIntro.scrollWidth<=examIntro.clientWidth+1')
  if width==390:p.wait_for_selector('#examIntro',state='hidden')
  else:p.click('#jump')
  p.wait_for_selector('.resource-page')
  p.reload(wait_until='domcontentloaded')
  assert not p.locator('#examIntro').is_visible()
  p.click('#examBar button')
  p.click('#enter')
  assert p.evaluate('document.documentElement.scrollWidth<=innerWidth+1')
  p.close()
 b.close()