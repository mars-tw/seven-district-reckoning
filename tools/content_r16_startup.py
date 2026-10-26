"""Read actual startup milestones from isolated native headless process logs."""
import argparse,json,os,subprocess,re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
AUDIT=ROOT/'.audit-tmp/content-r16'
OUT=ROOT/'docs/content/r16'
def parse(text):
 records=[json.loads(line.split('SEVEN_STARTUP ',1)[1]) for line in text.splitlines() if line.startswith('SEVEN_STARTUP ')]
 result=json.loads(next(line.split('STARTUP_STREAMING_TEST ',1)[1] for line in text.splitlines() if line.startswith('STARTUP_STREAMING_TEST ')))
 phases=[r for r in records if r['event'] in ['phase','core_ready','complete']]
 result['phases']=phases
 return result
def main():
 p=argparse.ArgumentParser();p.add_argument('--godot',required=True);a=p.parse_args()
 env=os.environ.copy()
 for key in ['APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME']:
  path=AUDIT/'startup-after'/key.lower();path.mkdir(parents=True,exist_ok=True);env[key]=str(path)
 base=[a.godot,'--headless','--language','en','--path',str(AUDIT/'source/godot')]
 runs=[]
 for i in range(3):
  proc=subprocess.run(base+['--script','../tests/startup_streaming.gd'],capture_output=True,text=True,encoding='utf8',errors='replace',env=env,timeout=180)
  text=proc.stdout+proc.stderr;(AUDIT/f'startup-after-{i}.log').write_text(text,encoding='utf8')
  assert proc.returncode==0 and not re.search(r'ERROR:|SCRIPT ERROR:',text)
  result=parse(text);assert not result['failures'];runs.append(result)
 project=(AUDIT/'source/godot/project.godot').read_text(encoding='utf8')
 namespace=re.search(r'(?m)^config/name="([^"]+)"',project)[1]
 proc=subprocess.run(base+['--script','../tests/responsive_startup.gd','--','--test-user-dir='+namespace],capture_output=True,text=True,encoding='utf8',errors='replace',env=env,timeout=180)
 text=proc.stdout+proc.stderr;(AUDIT/'responsive-startup.log').write_text(text,encoding='utf8')
 assert proc.returncode==0 and not re.search(r'ERROR:|SCRIPT ERROR:',text)
 before=parse((AUDIT/'startup-before.log').read_text(encoding='utf8'))
 report={'status':'VERIFIED','platform':'Windows Godot headless; process-start, populated imported-resource cache; concurrent owner workload','before':before,'after_runs':runs,'after_core_ms_median':sorted(r['core_ms'] for r in runs)[1],'ios_30_second_gate':'BLOCKED: requires macOS Xcode iOS simulator and a rebuilt native app; Windows headless timings do not prove iOS readiness','responsive_startup':'PASS','native_render_verified':False}
 (OUT/'startup.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
 print(json.dumps({k:v for k,v in report.items() if k not in ['before','after_runs']},ensure_ascii=False))
if __name__=='__main__':main()
