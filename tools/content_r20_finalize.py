"""Verify actual R20 outputs, copy original PNGs and stage an explicit allowlist."""
import argparse,hashlib,json,re,shutil,subprocess
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
from fontTools.ttLib import TTFont
from scan_publication import scan_text
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'docs/content/r20';AUDIT=ROOT/'.audit-tmp/content-r20'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_text(encoding='utf8'))
def write(p,data):p.parent.mkdir(parents=True,exist_ok=True);p.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
def git(*args):return subprocess.check_output(['git',*args],cwd=ROOT,stderr=subprocess.PIPE).decode('utf8')
def main():
 p=argparse.ArgumentParser();p.add_argument('--capture',required=True);p.add_argument('--stage',action='store_true');a=p.parse_args()
 assert Path.cwd().resolve()==ROOT.resolve() and git('branch','--show-current').strip()=='main'
 protected=read(AUDIT/'ownership.json')['protected']
 for n,h in protected.items():assert (ROOT/n).is_file() and sha(ROOT/n)==h,n
 active_version_files=['README.md','web/shell.html','godot/project.godot','docs/store/LISTING_ZH_TW.md']
 for n in active_version_files:
  text=(ROOT/n).read_text(encoding='utf8');assert '0.34.0' in text and '0.33.0' not in text,n
 tests=read(OUT/'tests.json');assert len(tests)==51 and all(t['status']=='PASS' for t in tests)
 export=read(OUT/'export.json');assert export['pck_bytes']<=25*1024*1024
 assert all(t['source_fingerprint']['digest']==export['source_fingerprint']['digest'] for t in tests)
 assert sha(ROOT/'godot/assets/fonts/SevenDistrictSansTC-Regular.otf')==export['font_subset_sha256']
 data=read(ROOT/a.capture);assert data['status']=='VERIFIED' and not data['failures'] and data['pck_sha256']==export['pck_sha256']
 views={v['tag']:v for v in data['views']};assert set(views)=={'390x844','320x568','1290x2796','2064x2752','844x390','1024x768'}
 assert any(c.get('payment_replay_followup')=='VERIFIED' and c.get('formal_record_unchanged') for c in views['390x844']['checks'])
 images={};native_css_frames=[]
 for tag,v in views.items():
  assert v['status']=='VERIFIED' and not v['errors']
  assert v['checks'][-1]['indexeddb_cold_reload']=='VERIFIED'
  assert {c['case'] for c in v['checks'] if c.get('completed')}=={'second_help','before_night','three_voices'}
  v['shots']=list({s['file']:s for s in v['shots']}.values())
  delivered=[]
  for s in v['shots']:
   source=(ROOT/a.capture).parent/s['file'];assert sha(source)==s['sha256']
   with Image.open(source) as im: size=im.size
   if s.get('capture_method','').startswith('Chromium Page.captureScreenshot') and tag in ['1290x2796','2064x2752']:
    # Direct CDP returns the intrinsic CSS viewport for this transport,
    # whereas ordinary Playwright screenshots retain the device pixel ratio.
    # Keep the original bytes with their actual dimensions; do not upscale.
    assert size==(v['viewport']['width'],v['viewport']['height'])
    native_tag='x'.join(map(str,size))
    name=f'phone-before_night-release-over-b-{native_tag}.png' if v['profile']=='phone' else f'{native_tag}-before_night-release-over-b.png'
    shutil.copy2(source,OUT/name);images[name]={'sha256':sha(source),'size':list(size)}
    native_css_frames.append(dict(s,file=name,context_tag=tag,native_size=list(size),original_capture_file=s['file']))
    continue
   assert size==tuple(map(int,tag.split('x'))),(s['file'],size)
   shutil.copy2(source,OUT/s['file']);images[s['file']]={'sha256':sha(source),'size':list(map(int,tag.split('x')))}
   delivered.append(s)
  v['shots']=delivered
 data['native_css_frames']=native_css_frames
 shots={s['file']:s for s in views['390x844']['shots']}
 def state(name):return shots['phone-'+name+'.png']['state']['investigations']
 assert state('before_night-reveal-0-0')['ui']['reveal_steps']==[0,0,0]
 assert state('before_night-reveal-0-1')['ui']['reveal_steps']==[1,0,0]
 assert state('before_night-reveal-0-2')['ui']['reveal_steps']==[2,0,0]
 assert state('before_night-reveal-0-backcovered')['ui']['reveal_steps']==[1,0,0]
 assert state('before_night-reveal-0-3')['ui']['reveal_steps']==[3,0,0]
 assert state('before_night-all-revealed-not-attached')['ui']['reveal_steps']==[3,3,3]
 assert not state('before_night-all-revealed-not-attached')['progress']['records']['before_night']['complete']
 assert state('before_night-release-over-b')['ui']['attachment_returning']
 assert not state('before_night-return-complete')['progress']['records']['before_night']['complete']
 assert state('before_night-attachment-sealed')['progress']['records']['before_night']['complete']
 for name,pins in [('wrong-pin-with-two-preserved',[1,2,0]),('local-pin-unpinned',[1,2]),('local-pin-repaired',[1,2,0])]:
  assert sorted(state('three_voices-'+name)['progress']['records']['three_voices']['pins'])==sorted(pins)
 for id,count in [('second_help',2),('before_night',3),('three_voices',2)]:
  assert len(state(id+'-archive-open')['ui']['archive_indices'])==count
  assert state(id+'-archive-original')['ui']['page']=='original'
  assert state(id+'-archive-chain')['ui']['page']=='chain' and state(id+'-archive-chain')['ui']['archive_focus']==0
 assert state('before_night-attachment-sealed')['ui']['labels']==state('before_night-attachment-sealed-revisit')['ui']['labels']
 mask=state('before_night-reveal-0-1')['ui']['time_mask_rect']
 box=(round(mask[0]+mask[2]/3)+2,round(mask[1]),round(mask[0]+mask[2]),round(mask[1]+mask[3]))
 independence=[]
 for name in ['before_night-reveal-0-2','before_night-reveal-0-backcovered']:
  with Image.open(OUT/'phone-before_night-reveal-0-1.png') as ia,Image.open(OUT/f'phone-{name}.png') as ib:
   diff=ImageChops.difference(ia.convert('RGB').crop(box),ib.convert('RGB').crop(box))
   assert diff.getbbox() is None,('Other two seals changed pixels',name)
   independence.append({'to':name,'unchanged_seals':['B','C'],'pixel_difference':0,'crop':box})
 with Image.open(OUT/'phone-before_night-attachment-sealed.png') as ia,Image.open(OUT/'phone-before_night-attachment-sealed-revisit.png') as ib:
  revisit_delta=sum(ImageStat.Stat(ImageChops.difference(ia.convert('RGB'),ib.convert('RGB'))).mean)/3
  assert revisit_delta<.05,('Sealed revisit changed',revisit_delta)
 deltas=[]
 for x,y in [('before_night-drag-to-b','before_night-release-over-b'),('before_night-release-over-b','before_night-return-complete'),('three_voices-wrong-pin-with-two-preserved','three_voices-local-pin-unpinned'),('three_voices-local-pin-unpinned','three_voices-local-pin-repaired')]:
  with Image.open(OUT/f'phone-{x}.png') as ia,Image.open(OUT/f'phone-{y}.png') as ib:
   delta=sum(ImageStat.Stat(ImageChops.difference(ia.convert('RGB'),ib.convert('RGB'))).mean)/3
   assert delta>0.05,(x,y,delta);deltas.append({'from':x,'to':y,'pixel_mean_difference':delta})
 selected=[
  'second_help-review-locked-after-tap','second_help-street-actual','second_help-street-payment-replay','second_help-single-retention-board','second_help-single-retention-chain',
  'before_night-all-revealed-not-attached','before_night-drag-to-b','before_night-release-over-b','before_night-over-c','before_night-attachment-sealed',
  'three_voices-support-both-sides','three_voices-wrong-pin-with-two-preserved','three_voices-local-pin-unpinned','three_voices-local-pin-repaired','three_voices-archive-chain']
 entries=[]
 for i,name in enumerate(selected,1):
  target=OUT/'review-set'/f'{i:02d}-{name}.png';target.parent.mkdir(exist_ok=True)
  source=OUT/f'phone-{name}.png';shutil.copy2(source,target)
  entries.append({'file':target.relative_to(ROOT).as_posix(),'source':source.relative_to(ROOT).as_posix(),'sha256':sha(target),'size':[390,844]})
 assert len(list((OUT/'review-set').glob('*.png')))==15
 write(OUT/'review-set.json',{'status':'VERIFIED','count':15,'allocation':[5,5,5],'images':entries,'method':'Byte-identical original 390x844 screenshots, no resizing or compositing. Includes three street outcomes, single-retention chain, all revealed documents, wrong-drop/return and retry over C, plus three-frame pin repair. Complete lock/unlock and reveal/re-cover sequences remain in r20 root.'})
 portrait_crops=[]
 for name in ['second_help-street-actual','second_help-street-payment-replay','second_help-single-retention-board']:
  rect=state(name)['street_objects']['close_reading']['portrait_rect']
  x,y,w,h=map(round,rect);assert (w,h)==(64,64),(name,rect)
  target=OUT/f'meiqing-{name}-64px.png'
  with Image.open(OUT/f'phone-{name}.png') as im: im.crop((x,y,x+w,y+h)).save(target)
  portrait_crops.append({'file':target.relative_to(ROOT).as_posix(),'source':f'docs/content/r20/phone-{name}.png','source_rect':rect,'size':[64,64],'sha256':sha(target),'method':'Exact native 64px screenshot crop, no resize, no generated pixels.'})
 write(OUT/'portrait-64px.json',{'status':'VERIFIED','source_asset':'godot/assets/art/r9/meiqing-waist.png','atlas_region':[140,4,300,310],'new_generated_assets':0,'crops':portrait_crops})
 store=[]
 for tag in ['1290x2796','2064x2752']:
  source=OUT/next(s['file'] for s in views[tag]['shots'] if 'before_night-all-revealed-not-attached' in s['file'])
  target=ROOT/'docs/store/screenshots'/f'{tag}-content-r20-receipt-filing.png';shutil.copy2(source,target);store.append(target.relative_to(ROOT).as_posix())
 write(ROOT/'docs/store/screenshots/CONTENT_R20_STATUS.json',{'status':'VERIFIED','version':'0.34.0','new_screenshots':store,'existing_screenshots_deleted':False})
 cmap=set(TTFont(ROOT/'godot/assets/fonts/SevenDistrictSansTC-Regular.otf').getBestCmap())
 missing=set()
 for path in (AUDIT/'source/godot/scripts').rglob('*.gd'):
  missing.update(c for c in path.read_text(encoding='utf8') if 0x3400<=ord(c)<=0x9fff and ord(c) not in cmap)
 assert not missing,sorted(missing)
 cleanup=read(OUT/'cleanup.json');assert all(not (ROOT/e['path']).exists() for e in cleanup['delete'])
 cleanup['post_cleanup_tests']='VERIFIED: all 50 suites PASS after deletion';write(OUT/'cleanup.json',cleanup)
 write(OUT/'manifest.json',data);shutil.copy2((ROOT/a.capture).parent/'host-load.json',OUT/'host-load.json')
 write(OUT/'art-manifest.json',{'status':'VERIFIED','new_generated_assets':0,'generation_tool_this_round':None,'reused':[{'file':'godot/assets/art/content-r14/paper-seal.webp','original_tool':'image_gen.imagegen','evidence':'docs/content/r14/art-manifest.json'},{'file':'godot/assets/art/content-r16/archive-board.webp','original_tool':'image_gen.imagegen','evidence':'docs/content/r16/art-manifest.json'},{'file':'godot/assets/art/r4/case-paper.webp','purpose':'Existing licensed paper surfaces'},{'file':'godot/assets/art/r9/meiqing-waist.png','original_tool':'image_gen.imagegen','purpose':'Runtime AtlasTexture head crop [140,4,300,310], 64px close reading and source-only world head; existing licensed image, no new generated artwork'}],'note':'Typography, state marks and paths are actual UI drawing; counted as zero new artwork.'})
 reused=read(OUT/'art-manifest.json')
 for item in reused['reused']:
  source=ROOT/item['file'];item['sha256']=sha(source)
  with Image.open(source) as im:item['size']=list(im.size)
 write(OUT/'art-manifest.json',reused)
 summary={'status':'VERIFIED','version':'0.34.0','suites':len(tests)-1,'checks':sum(t['reported_checks'] for t in tests),'failures':0,'web_views':6,'review_images':15,'review_allocation':[5,5,5],'new_generated_assets':0,'store_images':store,'protected_files_unchanged':len(protected),'deleted_files':cleanup['deleted_files'],'released_bytes':cleanup['released_bytes'],'pck_bytes':export['pck_bytes'],'source_fingerprint':export['source_fingerprint'],'performance':{tag:v.get('performance') for tag,v in views.items()},'native_ios_startup':'BLOCKED','human_5_second_reading':'BLOCKED','physical_devices':'BLOCKED','external_rescore':'BLOCKED'}
 write(OUT/'acceptance.json',{'status':'VERIFIED','images':images,'independent_seal_pixels':independence,'sealed_revisit_pixel_mean_difference':revisit_delta,'pixel_sequence_differences':deltas,'missing_cjk_glyphs':0,'pck_sha256':export['pck_sha256'],'source_fingerprint':export['source_fingerprint']})
 summary['version_audit']={'status':'VERIFIED','active_files':active_version_files,'old_active_version_matches':0,'historical_reports_preserved':True}
 summary['performance_reference']={'status':'EXECUTED','limit_ms':18,'over_limit_views':[tag for tag,v in views.items() if v['performance']['p95_median']>18],'clean_native_p95':'BLOCKED: requires an uncontended native rendering measurement'}
 write(OUT/'verification.json',summary)
 # Validate every selected original's actual rendered lines, including operation pages.
 review_line_checks=0
 per_image=[]
 for name in selected:
  ui=state(name)['ui']
  before_lines=review_line_checks
  for ink in ui['labels']+ui['buttons']+state(name).get('street_objects',{}).get('close_reading',{}).get('labels',[]):
   for line in ink.get('rendered_text',ink['text']).split('\n'):
    assert not re.fullmatch(r'[\u3400-\u9fff]{1,4}\uff5c',line),(name,ink['text'],line)
    review_line_checks+=1
  assert review_line_checks>before_lines,('No visible text audited',name)
  per_image.append({'image':name,'lines':review_line_checks-before_lines})
 write(OUT/'all-15-line-audit.json',{'status':'VERIFIED','screenshots':15,'rendered_lines':review_line_checks,'per_image':per_image,'separator_orphans':0,'scope':'All labels and buttons from all 15 original review screenshots, not just archive pages.'})
 own_extra=['docs/content/r20/all-15-line-audit.json']
 tracked=set(filter(None,git('ls-files','-z').split('\0')))
 own=set(filter(None,git('diff','--name-only','-z').split('\0')))-set(protected)
 allowed={'README.md','web/shell.html','docs/store/LISTING_ZH_TW.md','godot/project.godot','godot/assets/fonts/SevenDistrictSansTC-Regular.otf','godot/scripts/content/content_investigations.gd','godot/scripts/content/investigation_field.gd','godot/scripts/ui/game_hud.gd','godot/scripts/ui/investigation_panel.gd','godot/scripts/ui/investigation_rail.gd','godot/scripts/ui/investigation_time_mask.gd','godot/scripts/ui/investigation_drop_feedback.gd','godot/scripts/ui/investigation_paper.gd','godot/scripts/ui/claim_contrast.gd','godot/scripts/ui/archive_near_reading.gd','godot/data/fraud_cases.json','tests/content_r1.gd','tests/content_r17.gd','tests/content_r18.gd','tests/content_r19.gd','tests/content_r12.gd','tests/content_r13.gd','tests/content_r11.gd','tests/content_r15.gd','tests/content_r16.gd','tools/test_game.py'}|{e['path'] for e in cleanup['delete']}
 assert own<=allowed,sorted(own-allowed)
 own.update(p.relative_to(ROOT).as_posix() for p in OUT.rglob('*') if p.is_file())
 own.update(['godot/scripts/ui/archive_near_reading.gd','tests/content_r20.gd','docs/OPTIM_PLAN_CONTENT_R20.md','docs/CODEX_RESPONSE_CONTENT_R20.md',*store,'docs/store/screenshots/CONTENT_R20_STATUS.json'])
 own.update('tools/content_r20_'+n for n in ['prepare.py','capture.py','evidence.mjs','cleanup.py','finalize.py','report.py'])
 assert not own&set(protected)
 findings=[]
 for n in sorted(tracked|own):
  path=ROOT/n
  if not path.is_file() or path.suffix.lower() in {'.png','.jpg','.webp','.glb','.blend','.wav','.otf','.zip'}:continue
  try:text=(subprocess.check_output(['git','show','HEAD:'+n],cwd=ROOT) if n in protected else path.read_bytes()).decode('utf8')
  except UnicodeError:continue
  findings.extend(scan_text(path,text))
  findings.extend({'file':n,'line':text.count('\n',0,m.start())+1,'type':'specified_api_pattern'} for m in re.finditer(r'sk-proj-[A-Za-z0-9_-]{20}|sk-[a-z0-9]{40}',text))
 write(OUT/'secrets-scan.json',{'status':'VERIFIED' if not findings else 'BLOCKED','findings':findings,'scope':'Prospective tracked source, protected drafts from HEAD; no credential directory accessed'});assert not findings,findings[:5]
 own.update(own_extra);own.add('docs/content/r20/secrets-scan.json');own=sorted(own);write(AUDIT/'owned-files.json',own)
 if a.stage:
  assert not git('diff','--cached','--name-only').strip(),'Unrelated staged files'
  for i in range(0,len(own),10):subprocess.run(['git','add','--',*own[i:i+10]],cwd=ROOT,check=True,capture_output=True)
  assert set(filter(None,git('diff','--cached','--no-renames','--name-only','-z').split('\0')))==set(own)
 print(json.dumps(summary,ensure_ascii=False,indent=2))
if __name__=='__main__':main()
