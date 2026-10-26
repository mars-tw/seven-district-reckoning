"""Isolated boot measurement. Owner drafts and real saves are never used."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def snapshot(destination):
    ledger = ROOT / 'docs/evidence/ios-boot/ownership-before.json'
    protected = json.loads(ledger.read_text(encoding='utf8'))['protected'] if ledger.exists() else {
        '.gitignore': '', 'godot/export_presets.cfg': '', 'godot/scripts/ui/touch_controls.gd': ''}
    tracked = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode('utf8').split('\0')
    added = ['tests/ios_boot.gd', 'tests/ios_boot_viewport.gd', 'godot/scripts/systems/boot_trace.gd', 'godot/scripts/systems/boot_probe.gd', 'godot/scripts/systems/software_render_budget.gd']
    for name in sorted(set(tracked + added)):
        if not name.startswith(('godot/', 'tests/', 'web/')) or not (ROOT / name).is_file():
            continue
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if name in protected:
            target.write_bytes(subprocess.check_output(['git', 'show', 'HEAD:' + name], cwd=ROOT))
        else:
            shutil.copy2(ROOT / name, target)
    return destination / 'godot'


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot', required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--fixture', choices=['ios_boot','ios_boot_viewport','startup_streaming'], default='ios_boot')
    p.add_argument('--pack-archive', type=Path, help='Check the actual exported PCK without claiming native iOS rendering')
    a = p.parse_args()
    a.output.mkdir(parents=True, exist_ok=True)
    result = {'owner_drafts_included': False, 'headless': True, 'native_render_verified': False}
    with tempfile.TemporaryDirectory(prefix='seven-ios-boot-') as directory:
        base = Path(directory)
        if a.pack_archive:
            project=base
            (base/'tests').mkdir()
            shutil.copy2(ROOT/'tests'/(a.fixture+'.gd'),base/'tests'/(a.fixture+'.gd'))
            pack=base/'SevenDistrict.pck'
            with zipfile.ZipFile(a.pack_archive) as archive:
                entry=archive.getinfo('SevenDistrict.pck')
                if entry.file_size>512*1024*1024:raise ValueError('PCK exceeds validation limit')
                with archive.open(entry) as src,pack.open('wb') as dst:shutil.copyfileobj(src,dst)
            result['pck_sha256']=hashlib.sha256(pack.read_bytes()).hexdigest()
            result['source_kind']='actual exported PCK on a headless host; not native iOS'
        else:
            project = snapshot(base)
        env = os.environ.copy()
        for key in ['APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME']:
            folder = base / key.lower()
            folder.mkdir()
            env[key] = str(folder)
        commands=[] if a.pack_archive else [('import',['--editor','--import','--quit'])]
        flags=(['--main-pack',str(pack)] if a.pack_archive else [])+['--script',str(base/'tests'/(a.fixture+'.gd'))]
        commands.append(('boot',flags))
        for label, flags in commands:
            start = time.monotonic()
            proc = subprocess.run([a.godot, '--headless', '--audio-driver', 'Dummy', '--path', str(project), *flags],
                                  env=env, capture_output=True, timeout=240, encoding='utf8', errors='replace')
            output = (proc.stdout+proc.stderr).replace(str(base), '<isolated-run>')
            (a.output/(label+'.log')).write_text(output, encoding='utf8')
            result[label] = {'exit_code': proc.returncode, 'wall_seconds': time.monotonic()-start}
            if proc.returncode or re.search(r'SCRIPT ERROR:|Parse Error:|^ERROR:', output, re.M):
                raise RuntimeError('Isolated '+label+' failed; see retained evidence')
            if label == 'boot':
                marker={'ios_boot':'IOS_BOOT_TEST ','ios_boot_viewport':'IOS_BOOT_VIEWPORT_TEST ','startup_streaming':'STARTUP_STREAMING_TEST '}[a.fixture]
                records = [json.loads(line.split(marker, 1)[1]) for line in output.splitlines() if line.startswith(marker)]
                assert len(records) == 1 and not records[0]['failures']
                result['measurement'] = records[0]
    (a.output/'measurement.json').write_text(json.dumps(result, indent=2)+'\n', encoding='utf8')
    print(json.dumps(result))


if __name__ == '__main__':
    main()
