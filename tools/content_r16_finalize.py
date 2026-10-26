"""Verify R16 original frames, source identity, owner boundaries and local staging."""
import argparse,hashlib,json,re,shutil,subprocess
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from fontTools.ttLib import TTFont
from scan_publication import scan_text
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'docs/content/r16';AUDIT=ROOT/'.audit-tmp/content-r16'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_text(encoding='utf8'))
def write(p,v):p.write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
def git(*args):return subprocess.check_output(['git',*args],cwd=ROOT,stderr=subprocess.PIPE).decode('utf8')
def main():
 p=argparse.ArgumentParser();p.add_argument('--capture',required=True);p.add_argument('--supplement');p.add_argument('--stage',action='store_true');a=p.parse_args()
 assert git('branch','--show-current').strip()=='main'
 protected=read(AUDIT/'ownership.json')['protected']
 for n,h in protected.items():assert (ROOT/n).is_file() and sha(ROOT/n)==h,n
 tests=read(OUT/'tests.json');assert len(tests)==47 and all(t['status']=='PASS' for t in tests)
 export=read(OUT/'export.json');assert all(t['source_fingerprint']['digest']==export['source_fingerprint']['digest'] for t in tests)
 assert sha(ROOT/'godot/assets/fonts/SevenDistrictSansTC-Regular.otf')==export['font_subset_sha256']
 assert export['pck_bytes']<=25*1024*1024
 data=read(ROOT/a.capture);assert data['status']=='VERIFIED' and not data['failures']
 assert data['pck_sha256']==export['pck_sha256']
 views={v['tag']:v for v in data['views']}
 assert set(views)=={'390x844','320x568','1290x2796','2064x2752','844x390','1024x768'}
 sources={(v['tag'],s['file']):(ROOT/a.capture).parent/s['file'] for v in views.values() for s in v['shots']}
 for v in views.values():
  v['shots']=list({s['file']:dict(s,capture_manifest=a.capture) for s in v['shots']}.values())
 if a.supplement:
  extra=read(ROOT/a.supplement)
  assert extra['status']=='VERIFIED' and not extra['failures'] and extra['pck_sha256']==export['pck_sha256']
  view=extra['views'][0];assert len(extra['views'])==1 and view['tag']=='390x844' and view['status']=='VERIFIED' and not view['errors']
  assert view['checks'][-1]['indexeddb_cold_reload']=='VERIFIED' and any(c.get('case')=='before_night' and c.get('completed') for c in view['checks'])
  selected={f'phone-before_night-attachment-{name}.png' for name in ['idle','dragging','over-target','wrong-target']}
  replacements={s['file']:dict(s,capture_manifest=a.supplement) for s in view['shots'] if s['file'] in selected}
  assert set(replacements)==selected
  merged={s['file']:s for s in views['390x844']['shots']};merged.update(replacements);views['390x844']['shots']=list(merged.values())
  for name in replacements:sources[('390x844',name)]=(ROOT/a.supplement).parent/name
  data['supplemental_captures']=[{'file':a.supplement,'sha256':sha(ROOT/a.supplement),'replacement_frames':sorted(selected),'reason':'The primary wrong-target PNG visibly showed the wrong target but its bridge snapshot lagged one update; replace the whole four-frame gesture using actual synchronized recapture, same PCK. Original primary capture retained locally.'}]
 images={}
 for tag,v in views.items():
  v['shots']=list({s['file']:s for s in v['shots']}.values())
  assert v['status']=='VERIFIED' and not v['errors']
  assert v['checks'][-1]['indexeddb_cold_reload']=='VERIFIED'
  assert {c['case'] for c in v['checks'] if c.get('completed')}=={'second_help','before_night','three_voices'}
  for s in v['shots']:
   source=sources[(tag,s['file'])];assert sha(source)==s['sha256']
   with Image.open(source) as im:assert im.size==tuple(map(int,tag.split('x')))
   shutil.copy2(source,OUT/s['file']);images[s['file']]={'sha256':sha(source),'size':list(map(int,tag.split('x')))}
 phone=views['390x844'];shots={s['file']:s for s in phone['shots']}
 def state(name):return shots['phone-'+name+'.png']['state']['investigations']
 for step in range(4):assert state('before_night-reveal-0-'+str(step))['ui']['reveal_steps'][0]==step
 for name,hover in [('dragging','dragging'),('over-target','correct'),('wrong-target','wrong')]:
  assert state('before_night-attachment-'+name)['ui']['attachment_hover']==hover
 # Four original consecutive drag states must be visually different, without
 # using any synthetic state image as evidence.
 drag=['idle','dragging','over-target','wrong-target'];deltas=[]
 for x,y in zip(drag,drag[1:]):
  with Image.open(OUT/f'phone-before_night-attachment-{x}.png') as ia,Image.open(OUT/f'phone-before_night-attachment-{y}.png') as ib:
   delta=sum(ImageStat.Stat(ImageChops.difference(ia.convert('RGB'),ib.convert('RGB'))).mean)/3
  assert delta>.35,(x,y,delta);deltas.append(delta)
 # Each archive is opened through a real projected world button; saved counts
 # and fixed world position are read back from the same captured game state.
 for case in ['second_help','before_night','three_voices']:
  left=state(case+'-board-left');right=state(case+'-board-right');opened=state(case+'-archive-open')
  assert left['street_objects']['at']==right['street_objects']['at']
  assert opened['ui']['archive_indices'] and len(opened['ui']['archive_indices'])==opened['street_result']['count']
  assert state(case+'-archive-original')['ui']['page']=='original'
  sealed=state(case+'-sealed')['progress']['records'][case]
  for suffix in ['sealed-reloaded','chain-reloaded','history-reloaded']:
   assert state(case+'-'+suffix)['progress']['records'][case]==sealed
 assert phone['performance']['p95_median']<=18
 # The eight mandated receipt states cannot fit a five-image-per-case split.
 # Preserve all eight here and disclose the 4/8/3 allocation in the closeout.
 selected=['second_help-review-locked','second_help-street-actual','second_help-street-payment-replay','second_help-street-latest-replay',
  *['before_night-reveal-0-'+str(i) for i in range(4)],
  *['before_night-attachment-'+s for s in drag],
  'three_voices-wrong-pin-with-two-preserved','three_voices-local-pin-repaired','three_voices-archive-open']
 review=OUT/'review-set';review.mkdir(exist_ok=True);index=[]
 for i,n in enumerate(selected,1):
  source=OUT/('phone-'+n+'.png');target=review/f'{i:02d}-{n}.png';shutil.copy2(source,target)
  index.append({'file':target.relative_to(ROOT).as_posix(),'original':source.relative_to(ROOT).as_posix(),'sha256':sha(target)})
 assert len(list(review.glob('*.png')))==15
 write(OUT/'review-set.json',{'status':'VERIFIED','images':index,'case_counts':[4,8,3],'resized_or_composited':False,'allocation_reason':'Four seal detents plus four drag states require eight distinct receipt frames; remaining seven split four/three. Full board orbit, archive originals and attachment-completed frames remain in r16 root. Equal five/five/five and all requested eight receipt states cannot both fit 15 images.'})
 store=[]
 for tag in ['1290x2796','2064x2752']:
  v=views[tag];source=OUT/next(s['file'] for s in v['shots'] if 'three_voices-sealed' in s['file'])
  target=ROOT/'docs/store/screenshots'/f'{tag}-content-r16-three_voices-record-links.png';shutil.copy2(source,target);store.append(target.relative_to(ROOT).as_posix())
 write(ROOT/'docs/store/screenshots/CONTENT_R16_STATUS.json',{'status':'VERIFIED','version':'0.30.0','new_screenshots':store,'existing_screenshots_deleted':False})
 art=read(OUT/'art-manifest.json');asset=art['assets'][0]
 asset.update(source_file='assets/art/content-r16/archive-board-source.png',source_sha256=sha(ROOT/'assets/art/content-r16/archive-board-source.png'),runtime_sha256=sha(ROOT/asset['file']),model_slug=None,license='MIT',webp_quality=74,godot_compress_mode=1,godot_lossy_quality=.7)
 write(OUT/'art-manifest.json',art)
 cmap=set().union(*(t.cmap for t in TTFont(ROOT/'godot/assets/fonts/SevenDistrictSansTC-Regular.otf')['cmap'].tables))
 missing=set()
 for path in (ROOT/'godot/scripts').rglob('*.gd'):
  missing.update(c for c in path.read_text(encoding='utf8') if 0x3400<=ord(c)<=0x9fff and ord(c) not in cmap)
 assert not missing,sorted(missing)
 cleanup=read(OUT/'cleanup.json');assert all(not (ROOT/e['path']).exists() for e in cleanup['delete'])
 cleanup['post_cleanup_tests']='VERIFIED: all 46 suites PASS after deletion';write(OUT/'cleanup.json',cleanup)
 write(OUT/'manifest.json',data)
 shutil.copy2((ROOT/a.capture).parent/'host-load.json',OUT/'host-load.json')
 write(OUT/'acceptance.json',{'status':'VERIFIED','images':images,'capture_manifest_sha256':sha(ROOT/a.capture),'source_fingerprint':export['source_fingerprint'],'pck_sha256':export['pck_sha256'],'drag_pixel_mean_differences':deltas,'missing_cjk_glyphs':0})
 summary={'status':'VERIFIED','version':'0.30.0','suites':len(tests)-1,'checks':sum(t['reported_checks'] for t in tests),'failures':0,'web_views':6,'review_images':15,'review_allocation':[4,8,3],'new_generated_assets':1,'store_images':store,'protected_files_unchanged':len(protected),'deleted_files':cleanup['deleted_files'],'released_bytes':cleanup['released_bytes'],'performance':phone['performance'],'pck_bytes':export['pck_bytes'],'source_fingerprint':export['source_fingerprint'],'native_ios_startup':'BLOCKED','external_rescore':'BLOCKED'}
 summary['equal_review_distribution']='BLOCKED: eight mandatory receipt frames cannot fit a five/five/five split in fifteen images'
 write(OUT/'verification.json',summary)
 # Exact allowlist, including removals; no pre-existing untracked owner file.
 own=set(filter(None,git('diff','--name-only','-z').split('\0')))-set(protected)
 allowed={'CREDITS.md','LICENSE-ASSETS.md','README.md','web/shell.html','docs/store/LISTING_ZH_TW.md','godot/project.godot','godot/assets/fonts/SevenDistrictSansTC-Regular.otf','godot/scripts/content/content_investigations.gd','godot/scripts/content/investigation_field.gd','godot/scripts/ui/investigation_panel.gd','godot/scripts/ui/investigation_rail.gd','godot/scripts/ui/investigation_time_mask.gd','godot/scripts/main.gd','godot/scripts/world/rescue.gd','godot/scripts/world/taiwan_expansion.gd','tests/content_r1.gd','tests/content_r11.gd','tools/test_game.py'}|{e['path'] for e in cleanup['delete']}
 assert own<=allowed,sorted(own-allowed)
 own.update(p.relative_to(ROOT).as_posix() for p in OUT.rglob('*') if p.is_file())
 own.update(p.relative_to(ROOT).as_posix() for folder in ['assets/art/content-r16','godot/assets/art/content-r16'] for p in (ROOT/folder).rglob('*') if p.is_file())
 own.update(p.relative_to(ROOT).as_posix() for p in (ROOT/'tools').glob('content_r16_*') if p.suffix in ['.py','.mjs'])
 own.update(['godot/scripts/ui/investigation_drop_feedback.gd','tests/content_r16.gd','docs/OPTIM_PLAN_CONTENT_R16.md','docs/CODEX_RESPONSE_CONTENT_R16.md',*store,'docs/store/screenshots/CONTENT_R16_STATUS.json'])
 assert not own&set(protected)
 findings=[];pattern=r'sk-proj-[A-Za-z0-9_-]{20}|sk-[a-z0-9]{40}'
 tracked=set(filter(None,git('ls-files','-z').split('\0')))
 for n in sorted(tracked|own):
  path=ROOT/n
  if not path.is_file() or path.suffix.lower() in {'.png','.jpg','.webp','.glb','.blend','.wav','.otf','.zip'}:continue
  try:text=(subprocess.check_output(['git','show','HEAD:'+n],cwd=ROOT) if n in protected and n in tracked else path.read_bytes()).decode('utf8')
  except UnicodeError:continue
  findings.extend(scan_text(path,text))
  findings.extend({'file':n,'line':text.count('\n',0,m.start())+1,'type':'specified_api_pattern'} for m in re.finditer(pattern,text))
 write(OUT/'secrets-scan.json',{'status':'VERIFIED' if not findings else 'BLOCKED','findings':findings,'scope':'Prospective tracked public source; protected owner drafts read from HEAD; no credential directory accessed'});assert not findings,findings[:5]
 own.add('docs/content/r16/secrets-scan.json');own=sorted(own);write(AUDIT/'owned-files.json',own)
 if a.stage:
  assert not git('diff','--cached','--name-only').strip(),'Unrelated files already staged'
  for i in range(0,len(own),10):subprocess.run(['git','add','--',*own[i:i+10]],cwd=ROOT,check=True,capture_output=True)
  assert set(filter(None,git('diff','--cached','--no-renames','--name-only','-z').split('\0'))) == set(own)
 print(json.dumps(summary,ensure_ascii=False,indent=2))
if __name__=='__main__':main()
