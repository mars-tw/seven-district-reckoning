"""Export two isolated Godot iOS source packages; no signing/store calls."""
import argparse
import hashlib
import json
import os
import plistlib
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile
from validate_ios_boot import ROOT, snapshot

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--godot', required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--simulator-libraries', type=Path, help='Verified prior CI debug/release library and provenance folders')
    a = p.parse_args()
    a.output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='seven-ios-export-') as directory:
        base = Path(directory)
        project = snapshot(base)
        presets = project/'export_presets.cfg'
        # HEAD has no iOS preset. Never borrow the owner's uncommitted preset.
        text = (ROOT/'tools/ios/export-presets.cfg').read_text(encoding='utf8')
        presets.write_text(text, encoding='utf8')
        source_files = [{'path':x.relative_to(project).as_posix(),'sha256':sha(x)}
                        for x in sorted(project.rglob('*')) if x.is_file()]
        source_hash = hashlib.sha256(json.dumps(source_files,sort_keys=True,separators=(',',':')).encode()).hexdigest()
        env = os.environ.copy()
        # Use the portable editor's installed templates; isolate game saves.
        env['LOCALAPPDATA'] = str(base/'localappdata')
        def run(flags, label):
            proc = subprocess.run([a.godot, '--headless', '--audio-driver', 'Dummy', '--path', str(project), *flags],
                                  env=env, capture_output=True, encoding='utf8', errors='replace', timeout=600)
            output = proc.stdout+proc.stderr
            (a.output/(label+'.log')).write_text(output.replace(str(base), '<isolated-export>'), encoding='utf8')
            if proc.returncode or re.search(r'SCRIPT ERROR:|Parse Error:|^ERROR:', output, re.M):
                raise RuntimeError(label+' failed; see retained log')
        run(['--editor', '--import', '--quit'], 'import')
        for mode in ['debug', 'release']:
            target = base/mode
            target.mkdir()
            run(['--export-'+mode, 'iOS Xcode unsigned', str(target/'SevenDistrict.ipa')], mode+'-export')
            reused = None
            if a.simulator_libraries:
                origin = a.simulator_libraries/mode
                if not (origin/'simulator-source.json').is_file():
                    matches = list(a.simulator_libraries.glob('seven-ios-boot-'+mode+'-*/'+mode))
                    if len(matches) != 1: raise ValueError('Need exactly one prior CI artifact for '+mode)
                    origin = matches[0]
                proof = origin/'simulator-source.json'
                provenance = json.loads(proof.read_text(encoding='utf8'))['simulatorEngine']
                library = origin/'simulator-library.a'
                assert provenance['commit'] == 'ed1daf0bf001b61586d9930840f2f1394092c079'
                assert provenance['target'] == 'template_'+mode and provenance['architecture'] == 'arm64'
                assert provenance['platform'] == 'iOS Simulator' and 'simulator=yes' in provenance['buildArguments']
                assert sha(library) == provenance['builtLibrarySha256']
                shutil.copy2(library,target/'SevenDistrict.xcframework/ios-arm64_x86_64-simulator/libgodot.a')
                info = target/'SevenDistrict.xcframework/Info.plist'
                configuration = plistlib.loads(info.read_bytes())
                entries = [entry for entry in configuration['AvailableLibraries']
                           if entry['LibraryIdentifier'] == 'ios-arm64_x86_64-simulator' and entry.get('SupportedPlatformVariant') == 'simulator']
                if len(entries) != 1: raise ValueError('Simulator XCFramework slice must be unique')
                entries[0]['SupportedArchitectures'] = ['arm64']
                info.write_bytes(plistlib.dumps(configuration))
                reused = {'engineCommit':provenance['commit'],'architecture':'arm64','librarySha256':sha(library),
                          'provenanceSha256':sha(proof),'deviceLibraryChanged':False}
            files = sorted(x for x in target.rglob('*') if x.is_file())
            assert len(files) == 47, len(files)
            records = [{'path':x.relative_to(target).as_posix(),'bytes':x.stat().st_size,'sha256':sha(x)} for x in files]
            archive = a.output/('SevenDistrict-'+mode+'.zip')
            with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED, compresslevel=3) as z:
                for file, row in zip(files, records): z.write(file, row['path'])
            metadata = {'appId':'tw.mars.sevendistrictreckoning','nativeVersion':'1.0.0','nativeBuild':1,
                        'engineVersion':'4.7.2','project':'SevenDistrict.xcodeproj','scheme':'SevenDistrict',
                        'sourceFiles':47,'files':records,'exportMode':mode,'validationFeature':'boot_validation',
                        'ownerDraftsIncluded':False,'storeUploadPerformed':False,
                        'baseCommit':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
                        'sourceSnapshotSha256':source_hash,'sourceSnapshotFiles':source_files,
                        'reusedSimulatorLibrary':reused,
                        'zip':{'file':archive.name,'bytes':archive.stat().st_size,'sha256':sha(archive)}}
            (a.output/(mode+'-source.json')).write_text(json.dumps(metadata,indent=2)+'\n',encoding='utf8')
            print(mode+' export packaged: '+str(archive.stat().st_size),flush=True)
    for name in ['ci_ios_boot.py','ci_godot_ios_export.sh','ci_verify_godot_ios.py']:
        source = ROOT/'tools/ios'/name
        shutil.copy2(source,a.output/name)
    names = ['SevenDistrict-debug.zip','SevenDistrict-release.zip','debug-source.json','release-source.json','ci_ios_boot.py','ci_godot_ios_export.sh','ci_verify_godot_ios.py']
    sums = a.output/'SHA256SUMS'
    sums.write_text(''.join(sha(a.output/name)+'  '+name+'\n' for name in names),encoding='utf8')
    print('manifest_sha256='+sha(sums))

if __name__ == '__main__': main()
