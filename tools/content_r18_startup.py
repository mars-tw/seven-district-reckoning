"""Isolated cached Windows startup checks, without claiming iOS validation."""
import argparse,json,os,re,subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
AUDIT=ROOT/'.audit-tmp/content-r18'
def main():
 p=argparse.ArgumentParser();p.add_argument('--godot',required=True);a=p.parse_args()
 env=os.environ.copy()
 for key in ['APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME']:
  path=AUDIT/'startup'/key.lower();path.mkdir(parents=True,exist_ok=True);env[key]=str(path)
 project=AUDIT/'source/godot';base=[a.godot,'--headless','--language','en','--path',str(project)]
 namespace=re.search(r'(?m)^config/name="([^"]+)"',(project/'project.godot').read_text(encoding='utf8'))[1]
 runs=[]
 for i,name in enumerate(['startup_streaming']*3+['responsive_startup']):
  proc=subprocess.run(base+['--script','../tests/'+name+'.gd','--','--test-user-dir='+namespace],env=env,capture_output=True,text=True,encoding='utf8',errors='replace',timeout=180)
  output=proc.stdout+proc.stderr;(AUDIT/f'startup-{i}.log').write_text(output,encoding='utf8')
  assert proc.returncode==0 and not re.search(r'ERROR:|SCRIPT ERROR:',output),name
  marker='STARTUP_STREAMING_TEST ' if name=='startup_streaming' else 'STARTUP_CANDIDATE_TEST '
  record=json.loads(next(line[len(marker):] for line in output.splitlines() if line.startswith(marker)))
  assert not record['failures'];runs.append(record)
 report={'status':'VERIFIED','method':'Windows Godot headless, isolated user-data, populated import cache, concurrent owner workload. No native rendering or iOS measurement.','runs':runs,'core_ms_median':sorted(r['core_ms'] for r in runs[:3])[1],'ios_30_seconds':'BLOCKED: requires macOS, Xcode simulator, rebuilt iOS package and playable-input timing','native_render_verified':False}
 (ROOT/'docs/content/r18/startup.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
 print(json.dumps({'status':'VERIFIED','core_ms_median':report['core_ms_median'],'responsive_startup':'VERIFIED'}))
if __name__=='__main__':main()
