"""Run every existing suite unchanged against tracked source, plus startup contracts."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from validate_ios_boot import ROOT, snapshot
import test_game

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot',required=True)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();a.output.mkdir(parents=True,exist_ok=True)
    destination=a.output.resolve()
    with tempfile.TemporaryDirectory(prefix='seven-ios-regressions-') as directory:
        base=Path(directory);project=snapshot(base)
        (base/'tools').mkdir()
        for name in test_game.JS_SUPPORT:shutil.copy2(ROOT/'tools'/name,base/'tools'/name)
        test_game.ROOT=base
        sys.argv=['test_game.py','--godot',a.godot,'--report-path',str(destination/'full-tests.json')]
        code=test_game.main()
        if code:return code
        checks=project/'_checks';checks.mkdir(exist_ok=True)
        # The normal runner has cleaned its own import cache. Import once for
        # the original additional startup fixtures, without editing a fixture.
        env=os.environ.copy()
        for key in ['APPDATA','LOCALAPPDATA','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME']:
            folder=base/key.lower();folder.mkdir(exist_ok=True);env[key]=str(folder)
        text=(project/'project.godot').read_text(encoding='utf8')
        (project/'project.godot').write_text(text.replace('[application]','[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="seven-ios-startup-checks"',1),encoding='utf8')
        results=[]
        commands=[('import',['--editor','--import','--quit'])]
        for name in ['responsive_startup','startup_streaming','mid_cancel_gap','ios_boot','ios_boot_viewport']:
            commands.append((name,['--script',str(base/'tests'/(name+'.gd')),'--','--test-user-dir=seven-ios-startup-checks']))
        for name,flags in commands:
            proc=subprocess.run([a.godot,'--headless','--audio-driver','Dummy','--path',str(project),*flags],env=env,capture_output=True,encoding='utf8',errors='replace',timeout=240)
            output=(proc.stdout+proc.stderr).replace(str(base),'<isolated-run>')
            (destination/(name+'.log')).write_text(output,encoding='utf8')
            import re
            passed=proc.returncode==0 and not re.search(r'SCRIPT ERROR:|Parse Error:|^ERROR:',output,re.M)
            results.append({'suite':name,'exit_code':proc.returncode,'passed':passed})
            print(name+': '+('PASS' if passed else 'FAIL'),flush=True)
        (destination/'startup-tests.json').write_text(json.dumps(results,indent=2)+'\n',encoding='utf8')
        return 0 if all(x['passed'] for x in results) else 1
if __name__=='__main__':raise SystemExit(main())
