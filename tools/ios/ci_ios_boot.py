"""macOS Simulator boot acceptance. Unsigned game process logs contain no signing secrets."""
import argparse
import datetime
import hashlib
import json
import os
import platform
import plistlib
import shutil
from pathlib import Path
import re
import subprocess
import struct
import time
import zlib
import ci_verify_godot_ios as verify

ENGINE_COMMIT='ed1daf0bf001b61586d9930840f2f1394092c079'
ACCEPTANCE_SECONDS=20
OBSERVATION_LIMIT_SECONDS=45
DIAGNOSTIC_BUDGET_SECONDS=10

def simulator_source(source, metadata, output, mode, arch):
    """Build the missing ARM Simulator slice from the same pinned Godot version.

    The official 4.7.2 plist advertises ARM while its Simulator archive is x86.
    Original input hashes and device libraries remain intact for IPA signing.
    """
    library=Path('SevenDistrict.xcframework/ios-arm64_x86_64-simulator/libgodot.a')
    arches=subprocess.check_output(['xcrun','lipo','-archs',str(source/library)],text=True).split()
    if arch in arches:return source
    if arch!='arm64':raise RuntimeError('Official Simulator library lacks the host architecture')
    scratch=Path(os.environ['RUNNER_TEMP'])/('boot-engine-'+mode)
    scratch.mkdir()
    engine=scratch/'godot'
    log=output/'engine-build.log'
    started=time.monotonic()
    with log.open('wb') as stream:
        run(['git','clone','--depth=1','--branch','4.7.2-stable','https://github.com/godotengine/godot.git',engine],stdout=stream,stderr=subprocess.STDOUT,timeout=600)
        commit=subprocess.check_output(['git','rev-parse','HEAD'],cwd=engine,text=True).strip()
        if commit!=ENGINE_COMMIT:raise RuntimeError('Godot source commit differs from the approved 4.7.2 version')
        environment=scratch/'venv'
        run(['python3','-m','venv',environment],stdout=stream,stderr=subprocess.STDOUT)
        python=environment/'bin/python3'
        run([python,'-m','pip','install','--disable-pip-version-check','--no-cache-dir','SCons==4.10.1'],stdout=stream,stderr=subprocess.STDOUT)
        command=[str(python),'-m','SCons','platform=ios','arch=arm64','simulator=yes',
                 'target=template_'+mode,'debug_symbols=no','lto=none','metal=no','vulkan=no','-j3']
        run(command,cwd=engine,stdout=stream,stderr=subprocess.STDOUT,timeout=5400)
    built=engine/('bin/libgodot.ios.template_'+mode+'.arm64.simulator.a')
    arches=subprocess.check_output(['xcrun','lipo','-archs',str(built)],text=True).split()
    if arches!=['arm64']:raise RuntimeError('Built Simulator library does not contain the required ARM slice')
    shutil.copy2(built,output/'simulator-library.a')
    derived=Path(os.environ['RUNNER_TEMP'])/('boot-simulator-'+mode)
    shutil.copytree(source,derived)
    shutil.copy2(built,derived/library)
    data=json.loads(metadata.read_text())
    original=next(x for x in data['files'] if x['path']==library.as_posix())
    before=original['sha256']
    original.update(bytes=built.stat().st_size,sha256=hashlib.sha256(built.read_bytes()).hexdigest())
    data.pop('zip',None)
    data['derivedFromMetadataSha256']=hashlib.sha256(metadata.read_bytes()).hexdigest()
    data['simulatorEngine']={'sourceRepository':'https://github.com/godotengine/godot','commit':commit,
                            'target':'template_'+mode,'architecture':'arm64','platform':'iOS Simulator',
                            'originalLibrarySha256':before,'builtLibrarySha256':original['sha256'],
                            'buildArguments':command[3:],'buildSeconds':time.monotonic()-started,
                            'deviceLibrariesChanged':False,'gamePckChanged':False}
    record=output/'simulator-source.json'
    record.write_text(json.dumps(data,indent=2)+'\n')
    verify.verify_source(derived,record,'seven-district-reckoning')
    return derived

def run(args, **kwargs):
    return subprocess.run([str(x) for x in args], check=True, timeout=kwargs.pop('timeout',180), **kwargs)

def png_info(path):
    """Validate complete native RGB/RGBA PNG chunks and decoded scanline data."""
    try:
        data=path.read_bytes()
        if data[:8]!=b'\x89PNG\r\n\x1a\n' or len(data)>64*1024*1024:return None
        offset=8;header=None;compressed=[];ended=False
        while offset+12<=len(data):
            length=struct.unpack_from('>I',data,offset)[0]
            if offset+12+length>len(data):return None
            kind=data[offset+4:offset+8];body=data[offset+8:offset+8+length]
            crc=struct.unpack_from('>I',data,offset+8+length)[0]
            if zlib.crc32(kind+body)&0xffffffff!=crc:return None
            if header is None:
                if kind!=b'IHDR' or length!=13:return None
                header=struct.unpack('>IIBBBBB',body)
            elif kind==b'IHDR':return None
            if kind==b'IDAT':compressed.append(body)
            offset+=length+12
            if kind==b'IEND':
                ended=length==0 and offset==len(data)
                break
        if not ended or header is None:return None
        width,height,depth,color,compression,filter_mode,interlace=header
        if not 0<width<=4096 or not 0<height<=4096 or depth!=8 or color not in [2,6] or (compression,filter_mode,interlace)!=(0,0,0):return None
        decoder=zlib.decompressobj()
        raw=decoder.decompress(b''.join(compressed),64*1024*1024)
        if not decoder.eof or decoder.unused_data or decoder.unconsumed_tail:return None
        stride=width*(3 if color==2 else 4)+1
        if len(raw)!=stride*height or any(raw[y*stride]>4 for y in range(height)):return None
        return {'width':width,'height':height,'sha256':hashlib.sha256(data).hexdigest()}
    except (OSError,ValueError,struct.error,zlib.error):return None

def write_json(path, value):
    path.write_text(json.dumps(value,indent=2)+'\n',encoding='utf8')

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def boot_metadata(path, mode):
    metadata=json.loads(path.read_text(encoding='utf8'))
    if metadata.get('exportMode')!=mode:
        raise RuntimeError('Boot source exportMode differs from the requested mode')
    if metadata.get('validationFeature')!='boot_validation':
        raise RuntimeError('Boot source must declare the boot_validation feature')
    return metadata

def build_provenance(arguments, metadata, source_report, source, app, app_report, arch):
    info=plistlib.loads((app/'Info.plist').read_bytes())
    executable=(app/str(info.get('CFBundleExecutable',''))).resolve()
    if not executable.is_relative_to(app.resolve()) or not executable.is_file():
        raise RuntimeError('Built App executable is outside the verified App')
    library=source/'SevenDistrict.xcframework/ios-arm64_x86_64-simulator/libgodot.a'
    library_sha=digest(library)
    engine_commit=None
    derived=arguments.output/'simulator-source.json'
    if derived.is_file():
        engine=json.loads(derived.read_text(encoding='utf8'))['simulatorEngine']
        if engine.get('builtLibrarySha256')!=library_sha:
            raise RuntimeError('Derived Simulator library provenance differs from the build input')
        engine_commit=engine.get('commit')
    elif metadata.get('reusedSimulatorLibrary'):
        reused=metadata['reusedSimulatorLibrary']
        if reused.get('librarySha256')!=library_sha:
            raise RuntimeError('Reused Simulator library provenance differs from the build input')
        engine_commit=reused.get('engineCommit')
    manifest=Path(__file__).resolve().parent/'SHA256SUMS'
    return {
        'project_id':app_report['projectId'],'app_id':app_report['appId'],
        'version':app_report['version'],'build':app_report['build'],
        'export_mode':metadata['exportMode'],'validation_feature':metadata['validationFeature'],
        'source_metadata_sha256':digest(arguments.metadata),
        'source_snapshot_sha256':metadata.get('sourceSnapshotSha256'),
        'source_zip_sha256':metadata.get('zip',{}).get('sha256'),
        'source_base_commit':metadata.get('baseCommit'),
        'pck_sha256':app_report['pckSha256'],'engine_version':source_report['engineVersion'],
        'simulator_library_sha256':library_sha,'simulator_engine_commit':engine_commit,
        'executable_sha256':digest(executable),'info_plist_sha256':digest(app/'Info.plist'),
        'helper_sha256':digest(Path(__file__)),
        'source_verifier_sha256':digest(Path(verify.__file__)),
        'input_manifest_sha256':digest(manifest) if manifest.is_file() else None,
        'sdk':app_report['sdk'],'architectures':app_report['architectures'],
        'host_architecture':arch,'mode':arguments.mode,
        'workflow_commit':os.environ.get('GITHUB_SHA'),
        'run_id':os.environ.get('GITHUB_RUN_ID'),'run_attempt':os.environ.get('GITHUB_RUN_ATTEMPT')}

def app_id_line(line, app_id):
    return re.search(r'(?<![A-Za-z0-9_.-])'+re.escape(app_id)+r'(?![A-Za-z0-9_.-])',line) is not None

def diagnostic_text(text, limit=8192):
    text=re.sub(r'/(?:Users|private|var|Volumes|home)/[^\s\"<>]+','<path>',text)
    text=re.sub(r'[\x00-\x08\x0b-\x1f\x7f]',' ',text)
    return text[-limit:]

def console_pid(text, app_id):
    match=re.search(r'(?<![A-Za-z0-9_.-])'+re.escape(app_id)+r': (\d+)',text) or re.search(r'SevenDistrict\[(\d+):',text)
    return int(match[1]) if match and int(match[1])>0 else None

def failure_diagnostics(device, app_id, output, moment, app_pid=None):
    """Post-measurement only. Retain scoped evidence, never infer a crash cause."""
    started=time.monotonic()
    record={'diagnostic_only':True,'measurement_frozen_before_diagnostics':True,
            'budget_seconds':DIAGNOSTIC_BUDGET_SECONDS,'app_pid_from_console':app_pid,'commands':{}}
    def command(label, args, timeout):
        remaining=DIAGNOSTIC_BUDGET_SECONDS-(time.monotonic()-started)
        if remaining<=0:
            record['commands'][label]={'skipped':'diagnostic_budget_exhausted'}
            return ''
        before=time.monotonic()
        try:
            result=subprocess.run(args,capture_output=True,timeout=min(timeout,remaining))
            stdout=result.stdout.decode('utf8','replace') if isinstance(result.stdout,bytes) else result.stdout or ''
            stderr=result.stderr.decode('utf8','replace') if isinstance(result.stderr,bytes) else result.stderr or ''
            record['commands'][label]={'exit_code':result.returncode,'timed_out':False,
                'seconds':time.monotonic()-before,'stdout_bytes':len(stdout.encode('utf8')),
                'stderr':diagnostic_text(stderr,2000)}
            return stdout
        except subprocess.TimeoutExpired:
            record['commands'][label]={'exit_code':None,'timed_out':True,'seconds':time.monotonic()-before}
        except OSError as error:
            record['commands'][label]={'exit_code':None,'error_type':type(error).__name__,'seconds':time.monotonic()-before}
        return ''
    listed=command('app_process',['xcrun','simctl','spawn',device,'launchctl','list'],3)
    matches=[line for line in listed.splitlines() if app_id_line(line,app_id)]
    record['app_process_lines']=[diagnostic_text(line,1000) for line in matches][:10]
    candidates={int(match[1]) for line in matches if (match:=re.match(r'^\s*(\d+)\s+',line)) and int(match[1])>0}
    pid=next(iter(candidates)) if len(candidates)==1 else None
    if app_pid is not None and candidates and candidates!={app_pid}:
        record['pid_disagreement']=True
        pid=None
    if not candidates:record['app_process_not_confirmed']=True
    record['app_pid_for_diagnostics']=pid
    predicate='process == "SevenDistrict" OR eventMessage CONTAINS "'+app_id+'"'
    log=command('app_system_log',['xcrun','simctl','spawn',device,'log','show','--last','60s','--style','compact','--predicate',predicate],3)
    pid_pattern=re.compile(r'\['+str(pid)+r'(?=[:\]])') if pid is not None else None
    selected=[line for line in log.splitlines() if app_id_line(line,app_id) or pid_pattern is not None and pid_pattern.search(line)]
    record['app_system_log']=diagnostic_text('\n'.join(selected))
    if pid is not None:
        stacks=output/(moment+'-stacks.txt')
        command('app_sample',['sample',str(pid),'2','10','-file',str(stacks)],4)
        if stacks.is_file():
            raw=stacks.read_bytes()
            record['sample_original_bytes']=len(raw)
            record['sample_original_sha256']=hashlib.sha256(raw).hexdigest()
            text=diagnostic_text(raw.decode('utf8','replace'),16384)
            stacks.write_text(text,encoding='utf8')
            record['sample_retained_sha256']=digest(stacks)
    else:record['commands']['app_sample']={'skipped':'no_unique_app_id_bound_pid'}
    record['seconds']=time.monotonic()-started
    write_json(output/(moment+'-diagnostics.json'),record)
    return record

def observe(device, app_id, output, moment, frontend, limit=OBSERVATION_LIMIT_SECONDS, provenance=None):
    if limit!=OBSERVATION_LIMIT_SECONDS:
        raise ValueError('Boot observation limit must remain 45 seconds')
    console = output/(moment+'-console.log')
    receipt = None
    provenance=dict(provenance or {})
    # Container registration can lag behind simctl install on a freshly booted
    # runtime. These are bounded read-only readiness queries before the app's
    # cold-launch clock; never extend the 20-second game acceptance limit.
    preparation=time.monotonic();attempts=[];container=None
    for attempt in range(3):
        try:
            value=subprocess.check_output(['xcrun','simctl','get_app_container',device,app_id,'data'],text=True,timeout=60).strip()
            candidate=Path(value).resolve()
            parts=[p.lower() for p in candidate.parts]
            if not candidate.is_absolute() or not candidate.is_dir() or device.lower() not in parts or candidate.parent.name!='Application':raise ValueError('Unexpected App data container')
            container=candidate;attempts.append({'attempt':attempt+1,'ready':True});break
        except (subprocess.TimeoutExpired,subprocess.CalledProcessError,ValueError) as error:
            attempts.append({'attempt':attempt+1,'ready':False,'error':type(error).__name__})
    prepare_record={'seconds':time.monotonic()-preparation,'attempts':attempts,'game_launch_started':False,
                    'launch_request_started':False,'game_timing_started':False,
                    'frontend_pid':frontend.pid,'frontend_exit_code':frontend.poll()}
    write_json(output/(moment+'-preparation.json'),prepare_record)
    if container is None or frontend.poll() is not None:
        reason='app_container_not_ready' if container is None else 'frontend_exited'
        receipt={'moment':moment,'status':'BLOCKED_PREPARATION','failure_reason':reason,
                 'launch_to_verified_seconds':None,'observed_elapsed_seconds':None,
                 'acceptance_seconds':ACCEPTANCE_SECONDS,'observation_limit_seconds':limit,
                 'within_20_seconds':False,'playable_verified':None,'launch_request_started':False,
                 'game_launch_started':False,'app_process_confirmed':False,
                 'actual_simulator':True,'physical_device':False,'synthetic_engine_input':True,
                 'store_upload_performed':False,'original_png_valid':False,'original_png':None,
                 'preparation':prepare_record,'provenance':provenance}
        write_json(output/(moment+'-result.json'),receipt)
        return receipt
    for old in container.rglob('boot-events.log'):
        if old.resolve().is_relative_to(container):old.unlink()
    command = ['xcrun','simctl','launch','--console-pty','--terminate-running-process',device,app_id,'--audio-driver','Dummy']
    with console.open('wb') as stream:
        started = time.monotonic()
        process = subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT)
        prepare_record.update(launch_request_started=True,game_timing_started=True,
                              launch_command_started_at=datetime.datetime.now(datetime.timezone.utc).isoformat())
        write_json(output/(moment+'-preparation.json'),prepare_record)
        try:
            marker = None
            mirrored = ''
            text='';rows=[];terminal='observation_timeout';controller_exit=None
            while time.monotonic()-started < limit:
                text = console.read_text(encoding='utf8',errors='replace')
                mirrors=list(container.rglob('boot-events.log'))
                if mirrors:mirrored=mirrors[0].read_text(encoding='utf8',errors='replace')
                rows = []
                for line in (mirrored or text).splitlines():
                    if '[BOOT] ' in line:
                        try: rows.append(json.loads(line.split('[BOOT] ',1)[1]))
                        except json.JSONDecodeError: pass
                marker = next((x for x in rows if x.get('event')=='playable_verified'),None)
                controller_exit=process.poll()
                if marker:terminal='playable_verified';break
                if any(x.get('event')=='probe_failed' for x in rows):terminal='probe_failed';break
                if controller_exit is not None:terminal='launch_controller_exited';break
                time.sleep(min(.1,max(0,limit-(time.monotonic()-started))))
            elapsed = time.monotonic()-started
            # Freeze before native screenshot or any diagnostic subprocess.
            within=bool(marker) and elapsed < ACCEPTANCE_SECONDS
            pid=console_pid(text,app_id)
            prepare_record['game_launch_started']=bool(marker or pid)
            write_json(output/(moment+'-preparation.json'),prepare_record)
            (output/(moment+'-boot.log')).write_text(mirrored,encoding='utf8')
            write_json(output/(moment+'-boot.json'),rows)
            # Screenshot immediately on actual state, including a failure frame.
            capture_error=None
            try:
                with (output/(moment+'-capture.log')).open('wb') as log:
                    run(['xcrun','simctl','io',device,'screenshot','--type=png',output/(moment+'.png')],stdout=log,stderr=subprocess.STDOUT,timeout=60)
            except (subprocess.CalledProcessError,subprocess.TimeoutExpired) as error:
                capture_error=type(error).__name__
            png=output/(moment+'.png')
            png_record=png_info(png)
            expected=(1320,2868) if output.name=='iphone' else (2064,2752)
            valid_png=capture_error is None and png_record is not None and (png_record['width'],png_record['height']) in [expected,expected[::-1]]
            accepted=within and valid_png and controller_exit in (None,0)
            reason=None if accepted else ('late_playable' if marker and not within else
                'screenshot_invalid' if marker and not valid_png else
                'launch_controller_error' if marker and controller_exit not in (None,0) else terminal)
            receipt = {'moment':moment,'status':'VERIFIED' if accepted else 'BLOCKED','failure_reason':reason,
                       'observation_status':terminal,'launch_to_verified_seconds':elapsed,
                       'observed_elapsed_seconds':elapsed,'acceptance_seconds':ACCEPTANCE_SECONDS,
                       'observation_limit_seconds':limit,'within_20_seconds':within,
                       'launch_requested_at':prepare_record['launch_command_started_at'],
                       'launch_request_started':True,'game_launch_started':bool(marker or pid),
                       'app_process_confirmed':bool(marker or pid),'app_pid_from_console':pid,
                       'launch_controller_pid':process.pid,'launch_controller_exit_code_at_decision':controller_exit,
                       'playable_verified':marker,'actual_simulator':True,'physical_device':False,'synthetic_engine_input':True,
                       'store_upload_performed':False,'original_png_valid':valid_png,'original_png':png_record,
                       'capture_error':capture_error,'provenance':provenance}
            if not accepted:
                receipt['diagnostics']=failure_diagnostics(device,app_id,output,moment,pid)
            print(audit_line(output.name, receipt), flush=True)
            return receipt
        finally:
            try:subprocess.run(['xcrun','simctl','terminate',device,app_id],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=30)
            except subprocess.TimeoutExpired:pass
            try: process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                process.terminate()
                try: process.wait(timeout=5)
                except subprocess.TimeoutExpired: process.kill(); process.wait(timeout=5)
            stream.close()
            if receipt is not None:
                receipt['console_sha256']=digest(console)
                receipt['console_bytes']=console.stat().st_size
                receipt['launch_controller_exit_code_after_cleanup']=process.poll()
                write_json(output/(moment+'-result.json'),receipt)

def audit_line(device_kind, receipt):
    return json.dumps({'device':device_kind,'moment':receipt['moment'],'seconds':receipt['launch_to_verified_seconds'],
                       'within_20_seconds':receipt['within_20_seconds']})

def save_results(output, results, provenance, diagnostic=False, error=None):
    # Preserve the original list format and add an explicit partial-run summary.
    write_json(output/'results.json',results)
    accepted=len(results)==4 and all(x.get('status')=='VERIFIED' and x.get('within_20_seconds') and x.get('original_png_valid') for x in results)
    write_json(output/'summary.json',{'status':'VERIFIED' if accepted and not diagnostic and error is None else 'BLOCKED',
        'expected_cases':4,'recorded_cases':len(results),
        'launched_cases':sum(bool(x.get('launch_request_started')) for x in results),
        'acceptance_seconds':ACCEPTANCE_SECONDS,'observation_limit_seconds':OBSERVATION_LIMIT_SECONDS,
        'diagnostic_run':diagnostic,'error':error,'provenance':dict(provenance),'results_file':'results.json',
        'physical_device':False,'store_upload_performed':False})

def execute(arguments, results, provenance):
    a=arguments
    metadata=boot_metadata(a.metadata,a.mode)
    source_report=verify.verify_source(a.source,a.metadata,'seven-district-reckoning')
    provenance.update(source_metadata_sha256=digest(a.metadata),export_mode=metadata['exportMode'],
                      validation_feature=metadata['validationFeature'])
    project='seven-district-reckoning';name='SevenDistrict';app_id='tw.mars.sevendistrictreckoning'
    configuration=a.mode.capitalize()
    arch=platform.machine()
    if arch not in ['arm64','x86_64']:raise RuntimeError('Unsupported Simulator host architecture')
    excluded='x86_64' if arch=='arm64' else 'arm64'
    write_json(a.output/'simulator-host.json',{'host_architecture':arch,'simulator_architecture':arch,'physical_device':False})
    source=simulator_source(a.source,a.metadata,a.output,a.mode,arch)
    derived=Path(os.environ['RUNNER_TEMP'])/('derived-'+a.mode)
    with (a.output/'build.log').open('wb') as log:
        run(['xcodebuild','-project',source/(name+'.xcodeproj'),'-scheme',name,'-configuration',configuration,
             '-sdk','iphonesimulator','-destination','generic/platform=iOS Simulator','-derivedDataPath',derived,
             'CODE_SIGNING_ALLOWED=NO','ONLY_ACTIVE_ARCH=NO','ARCHS='+arch,'EXCLUDED_ARCHS='+excluded,'build'],
            stdout=log,stderr=subprocess.STDOUT,timeout=2400)
    app=derived/('Build/Products/'+configuration+'-iphonesimulator/'+name+'.app')
    report=verify.inspect_app(app,source,project,False)
    if report['architectures']!=[arch]:raise RuntimeError('Built Simulator architecture does not match the host')
    write_json(a.output/'app-verification.json',report)
    provenance.update(build_provenance(a,metadata,source_report,source,app,report,arch))
    write_json(a.output/'provenance.json',provenance)
    inventory=json.loads(subprocess.check_output(['xcrun','simctl','list','--json']))
    runtimes=sorted([r for r in inventory['runtimes'] if r.get('isAvailable') and r['identifier'].startswith('com.apple.CoreSimulator.SimRuntime.iOS-26')],key=lambda r:tuple(map(int,r['version'].split('.'))),reverse=True)
    assert runtimes,'iOS 26 runtime missing'
    models=[('iphone','iPhone 17 Pro Max'),('ipad','iPad Pro 13-inch (M4)')]
    for kind,model in (models[:1] if a.diagnostic else models):
        types=[d for d in inventory['devicetypes'] if d['name'].startswith(model)]
        assert types,model
        device=subprocess.check_output(['xcrun','simctl','create','SevenBoot-'+a.mode+'-'+kind,types[0]['identifier'],runtimes[0]['identifier']],text=True).strip()
        target=a.output/kind;target.mkdir()
        frontend=None
        frontend_log=None
        try:
            run(['xcrun','simctl','boot',device])
            simulator=Path(os.environ['DEVELOPER_DIR'])/'Applications/Simulator.app'
            frontend_log=(target/'simulator-frontend.log').open('wb')
            frontend=subprocess.Popen([str(simulator/'Contents/MacOS/Simulator'),'-CurrentDeviceUDID',device],stdout=frontend_log,stderr=subprocess.STDOUT)
            run(['xcrun','simctl','bootstatus',device,'-b'],timeout=600)
            frontend_status={'pid':frontend.pid,'exit_code_before_launch':frontend.poll(),'requested_device':device}
            write_json(target/'simulator-frontend.json',frontend_status)
            if frontend_status['exit_code_before_launch'] is not None:raise RuntimeError('Simulator front-end exited before app launch; inspect its log')
            run(['xcrun','simctl','install',device,app],timeout=360)
            for moment in (['cold'] if a.diagnostic else ['cold','relaunch']):
                bound=dict(provenance,device_udid=device,device_kind=kind,device_model=types[0]['name'],ios=runtimes[0]['version'])
                result=observe(device,app_id,target,moment,frontend,provenance=bound)
                result.update(kind=kind,model=types[0]['name'],ios=runtimes[0]['version'],mode=a.mode)
                results.append(result)
                write_json(target/(moment+'-result.json'),result)
                if result['status']=='BLOCKED_PREPARATION':
                    raise RuntimeError('Boot preparation failed; partial launch results preserved')
        finally:
            for action in ['shutdown','delete']:
                try:subprocess.run(['xcrun','simctl',action,device],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=60)
                except subprocess.TimeoutExpired:pass
            if frontend is not None:
                frontend.terminate()
                try:frontend.wait(timeout=10)
                except subprocess.TimeoutExpired:frontend.kill();frontend.wait(timeout=5)
            if frontend_log is not None:frontend_log.close()

def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source',type=Path,required=True)
    p.add_argument('--metadata',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--mode',choices=['debug','release'],required=True)
    p.add_argument('--diagnostic',action='store_true')
    a=p.parse_args(argv);a.output.mkdir(parents=True,exist_ok=True)
    results=[];provenance={'mode':a.mode,'helper_sha256':digest(Path(__file__)),
                          'source_metadata_sha256':digest(a.metadata) if a.metadata.is_file() else None};error=None
    try:
        execute(a,results,provenance)
    except BaseException as exception:
        error={'type':type(exception).__name__}
        raise
    finally:
        save_results(a.output,results,provenance,a.diagnostic,error)
    if a.diagnostic or len(results)!=4 or not all(x.get('status')=='VERIFIED' and x['within_20_seconds'] and x['original_png_valid'] for x in results): raise SystemExit('Boot acceptance incomplete or failed; diagnostic evidence preserved')

if __name__=='__main__': main()
