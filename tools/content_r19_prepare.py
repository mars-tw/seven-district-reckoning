"""R19 tracked-source isolation; owner drafts are hash-locked and use HEAD."""
import argparse, hashlib, json, subprocess
from pathlib import Path
import content_r12_prepare as base
ROOT = Path(__file__).resolve().parents[1]
AUDIT = ROOT / '.audit-tmp/content-r19'
OUT = ROOT / 'docs/content/r19'
def ownership():
    AUDIT.mkdir(parents=True, exist_ok=True)
    file = AUDIT / 'ownership.json'
    if not file.exists():
        names = subprocess.check_output(['git','ls-files','--modified','--others','--exclude-standard','-z'],cwd=ROOT).decode('utf8').split('\0')
        protected = {n:hashlib.sha256((ROOT/n).read_bytes()).hexdigest() for n in names if n and (ROOT/n).is_file()}
        file.write_text(json.dumps({'protected':protected},ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    return json.loads(file.read_text(encoding='utf8'))
def main():
    p=argparse.ArgumentParser();p.add_argument('--build',action='store_true');p.add_argument('--godot');a=p.parse_args()
    ownership(); OUT.mkdir(parents=True,exist_ok=True)
    source=(ROOT/'tools/content_r12_prepare.py').read_text(encoding='utf8').replace('content-r12','content-r19').replace('docs/content/r12','docs/content/r19')
    scope={'__file__':str(__file__),'__name__':'r19_adapter'}
    exec(compile(source,'r19_adapter','exec'),scope)
    scope['EXTRA']=['tests/content_r19.gd','tools/content_r19_prepare.py','tools/content_r19_evidence.mjs','tools/content_r19_capture.py','godot/scripts/ui/archive_near_reading.gd','godot/scripts/ui/claim_contrast.gd','godot/scripts/ui/document_lock.gd']
    scope['snapshot']()
    if a.build:
        runtime=AUDIT/'web/game.wasm'
        if not runtime.exists() and runtime.with_suffix('.wasm.br').exists():
            subprocess.run(['node','-e',"const fs=require('fs'),z=require('zlib');fs.writeFileSync(process.argv[1],z.brotliDecompressSync(fs.readFileSync(process.argv[1]+'.br')))",str(runtime)],check=True)
        scope['build'](a.godot)
if __name__=='__main__':main()
