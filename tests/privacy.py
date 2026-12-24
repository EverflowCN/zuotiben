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
