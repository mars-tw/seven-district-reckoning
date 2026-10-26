"""Bounded GitHub CI dispatch with archive restoration and durable receipts. No store API."""
import argparse
import base64
import datetime
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import time

ROOT=Path(__file__).resolve().parents[1]
REPO='mars-tw/taiwan-train-math'
WORKFLOW='.github/workflows/all-games-godot-ios.yml'
GH=shutil.which('gh')
if not GH:raise RuntimeError('GitHub CLI must be available on PATH')
def now():return datetime.datetime.now(datetime.timezone.utc).isoformat()
def gh(args, payload=None):
    proc=subprocess.run([GH,*args],input=json.dumps(payload) if payload is not None else None,
                        capture_output=True,text=True,encoding='utf8',errors='replace',timeout=600)
    if proc.returncode:raise RuntimeError('GitHub operation failed: '+args[0]+'; private output withheld')
    return proc.stdout
def api(path,method=None,payload=None):
    args=['api',path]
    if method:args+=['-X',method]
    if payload is not None:args+=['--input','-']
    text=gh(args,payload)
    return json.loads(text) if text.strip() else None
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--tag',required=True)
    p.add_argument('--diagnostic',action='store_true')
    p.add_argument('--inputs',type=Path,default=ROOT/'deliverables/ios-boot-inputs')
    a=p.parse_args()
    evidence=ROOT/'docs/evidence/ios-boot';evidence.mkdir(parents=True,exist_ok=True)
    receipt=evidence/(a.tag+'-ci.json')
    if receipt.exists():raise RuntimeError('Dispatch receipt already exists; inspect the existing run, do not duplicate')
    state={'repository':REPO,'tag':a.tag,'started_at':now(),'store_upload_performed':False,'archive_events':[]}
    def save():receipt.write_text(json.dumps(state,indent=2)+'\n',encoding='utf8')
    archived=api('repos/'+REPO)['archived'];state['originally_archived']=archived;save()
    try:
        if archived:
            api('repos/'+REPO,'PATCH',{'archived':False})
            state['archive_events'].append({'at':now(),'archived':False});save()
        before=api('repos/'+REPO+'/contents/'+WORKFLOW)
        content=(ROOT/'tools/ios/all-games-godot-ios.yml').read_bytes()
        state['workflow_before_sha']=before['sha']
        change=api('repos/'+REPO+'/contents/'+WORKFLOW,'PUT',{'message':'修正七期 iOS 啟動驗證：保留日誌並驗證 debug 與 release [skip ci]','sha':before['sha'],'content':base64.b64encode(content).decode()})
        state['workflow_commit']=change['commit']['sha'];save()
        gh(['release','create',a.tag,'-R',REPO,'--draft','--title',a.tag,'--notes','七期 iOS 啟動驗證來源。僅 CI 建置與日誌；不送審、不上傳商店。'])
        assets=[x for x in a.inputs.iterdir() if x.name in {'SHA256SUMS','SevenDistrict-debug.zip','SevenDistrict-release.zip','debug-source.json','release-source.json','ci_ios_boot.py','ci_godot_ios_export.sh','ci_verify_godot_ios.py'}]
        assert len(assets)==8
        gh(['release','upload',a.tag,'-R',REPO,*map(str,assets)])
        pin=hashlib.sha256((a.inputs/'SHA256SUMS').read_bytes()).hexdigest();state['manifest_sha256']=pin;save()
        endpoint='repos/'+REPO+'/actions/workflows/all-games-godot-ios.yml'
        seen={x['id'] for x in api(endpoint+'/runs?per_page=20')['workflow_runs']}
        state['dispatch_intent_at']=now();save()
        api(endpoint+'/dispatches','POST',{'ref':'main','inputs':{'project_id':'seven-district-reckoning','release_tag':a.tag,'sums_sha256':pin,'boot_validation':'true','boot_diagnostic':str(a.diagnostic).lower()}})
        for attempt in range(20):
            candidates=[x for x in api(endpoint+'/runs?per_page=20')['workflow_runs'] if x['id'] not in seen and x['head_sha']==state['workflow_commit']]
            if candidates:break
            time.sleep(3)
        if len(candidates)!=1:raise RuntimeError('Dispatch acceptance uncertain; no repeat dispatch allowed')
        run=candidates[0];state.update(run_id=run['id'],run_url=run['html_url']);save()
        print('CI run '+run['html_url'],flush=True)
        while run['status']!='completed':
            print('CI '+str(run['id'])+': '+run['status']+' '+now(),flush=True)
            time.sleep(20)
            run=api('repos/'+REPO+'/actions/runs/'+str(run['id']))
        state.update(conclusion=run['conclusion'],completed_at=now());save()
        destination=ROOT/'deliverables/ios-boot'/('run-'+str(run['id']))
        destination.mkdir(parents=True,exist_ok=False)
        gh(['run','download',str(run['id']),'-R',REPO,'-D',str(destination)])
        print('CI completed: '+str(run['conclusion']),flush=True)
    finally:
        # Always restore the required terminal state, even when recovering
        # from an interrupted invocation that left this repository writable.
        restored=False
        for attempt in range(3):
            try:
                api('repos/'+REPO,'PATCH',{'archived':True})
                restored=api('repos/'+REPO)['archived']
                if restored: break
            except RuntimeError: pass
            time.sleep(2)
        state['archive_events'].append({'at':now(),'archived':restored});save()
        print('Repository re-archived: '+str(restored),flush=True)
        if not restored: raise RuntimeError('Repository archive restoration was not verified')
if __name__=='__main__':main()
