import re, subprocess, pathlib
patterns={'mail':r'[\w.+-]+@(?!example\.|admin\.zuotiben\.invalid)[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}', 'contact':r'微信|联系方式|交流群|[加联]群|QQ群|公众号|小红书|彼时流年若水|t\.me/|qm\.qq\.com|weixin\.qq|qq\.com/|Q群|群号|加我|联系我|\bQQ\s*[:：]?\s*\d+', 'phone':r'(?<!\d)1[3-9]\d{9}(?!\d)'}
for repo in ['.','site']:
 for name in subprocess.check_output(['git','-C',repo,'ls-files','-z']).decode().split('\0'):
  if not name or name=='tests/privacy.py':continue
  p=pathlib.Path(repo,name)
  if p.is_symlink() or not p.is_file():continue
  try:s=p.read_text()
  except UnicodeError:continue
  for k,r in patterns.items():
   count=len(re.findall(r,s,re.I))
   if count:print('REVIEW',repo,name,k,count)
import collections
for repo in ['.','site']:
 names=subprocess.check_output(['git','-C',repo,'ls-files','-z']).decode().strip('\0').split('\0')
 print("FILES",repo,len(names),collections.Counter(pathlib.Path(n).suffix for n in names).most_common(22))
 for n in names:
  p=pathlib.Path(repo,n)
  if p.is_symlink() or n=='tests/privacy.py':continue
  if p.suffix.lower() in ('.webp','.png','.jpg','.jpeg','.gif','.avif','.pdf','.zip'):print("MEDIA",repo,n);continue
  try:s=p.read_text()
  except UnicodeError:continue
  s=re.sub(r'\\u([0-9a-fA-F]{4})',lambda m:chr(int(m[1],16)),s)
  for k,r in dict(patterns,other=r'(?i)(?<![a-z])(?:weixin|wechat|qq|wxid|vx|telegram|tel:|mailto:|discord\.gg|bilibili\.com/|weibo\.com/)|流年若水|二维码|粉丝群|进群|群聊|加群|群主|私信|客服|联系站长|个人主页|抖音|知乎').items():
   count=len(re.findall(r,s,re.I))
   if count: print("MATCH",repo,n,k,count)
from concurrent.futures import ThreadPoolExecutor
def check(p):
 qr=subprocess.run(['zbarimg','-q','--raw',str(p)],capture_output=True)
 raw=subprocess.run(['tesseract',str(p),'stdout','-l','chi_sim+eng','--psm','11'],capture_output=True)
 s=re.sub(r'\s+','',raw.stdout.decode(errors='ignore'))
 if qr.returncode==0 or raw.returncode or re.search(r'微信|公众号|群号|交流群|联系方式|加群|QQ[群:：0-9]|[\w.]+@\w+\.\w+|(?<!\d)1[3-9]\d{9}(?!\d)',s,re.I): print('CHECK_IMAGE',p.name,qr.returncode,raw.returncode)
with ThreadPoolExecutor(4) as pool:list(pool.map(check,[p for p in pathlib.Path('site/assets').rglob('*') if p.suffix in ('.jpg','.png')]))
