"""The boot gate must reject incomplete screenshot evidence."""
from pathlib import Path
import contextlib
import hashlib
import json
import plistlib
import struct
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zlib

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools/ios'))
import ci_ios_boot as boot
from ci_ios_boot import png_info

def chunk(kind,data):
    return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)

def png(width=1,pixels=b'\x00\x00\x00\x00\xff',compressed=None):
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',width,1,8,6,0,0,0))+
            chunk(b'IDAT',zlib.compress(pixels) if compressed is None else compressed)+chunk(b'IEND',b''))

class EvidenceChecks(unittest.TestCase):
    def read(self,data):
        with tempfile.TemporaryDirectory(prefix='seven-png-unit-') as folder:
            path=Path(folder)/'screen.png';path.write_bytes(data)
            return png_info(path)
    def test_complete_png(self):
        self.assertEqual(self.read(png())['width'],1)
    def test_truncated_iend(self):
        self.assertIsNone(self.read(png()[:-8]))
    def test_truncated_pixel_stream_with_valid_chunks(self):
        self.assertIsNone(self.read(png(compressed=zlib.compress(b'\x00\x00\x00\x00\xff')[:-2])))
    def test_bad_crc(self):
        data=bytearray(png());data[40]^=1
        self.assertIsNone(self.read(bytes(data)))
    def test_wrong_scanline_length(self):
        self.assertIsNone(self.read(png(width=2)))
    def test_invalid_filter(self):
        self.assertIsNone(self.read(png(pixels=b'\x05\x00\x00\x00\xff')))
    def test_trailing_bytes(self):
        self.assertIsNone(self.read(png()+b'not part of the screenshot'))

class FakeClock:
    def __init__(self):
        self.value=0.0
        self.on_sleep=lambda _:None
    def monotonic(self):return self.value
    def sleep(self,seconds):
        self.value=round(self.value+seconds,6)
        self.on_sleep(self.value)

class FakeProcess:
    def __init__(self,clock,pid=501,exit_at=None,exit_code=7):
        self.clock=clock;self.pid=pid;self.exit_at=exit_at;self.exit_code=exit_code;self.returncode=None
    def poll(self):
        if self.returncode is None and self.exit_at is not None and self.clock.value>=self.exit_at:
            self.returncode=self.exit_code
        return self.returncode
    def wait(self,timeout=None):
        if self.returncode is None:self.returncode=-15
        return self.returncode
    def terminate(self):self.returncode=-15
    def kill(self):self.returncode=-9

class MeasurementChecks(unittest.TestCase):
    device='00000000-1111-2222-3333-444444444444'
    app_id='tw.mars.sevendistrictreckoning'

    @contextlib.contextmanager
    def launch(self,marker_at=None,console=True,exit_at=None,png_valid=True,capture_delay=0,diagnostic_delay=0):
        with tempfile.TemporaryDirectory(prefix='seven-observe-unit-') as folder:
            root=Path(folder)
            container=root/self.device/'data'/'Application'/'app-container';container.mkdir(parents=True)
            output=root/'iphone';output.mkdir()
            clock=FakeClock();events=[];controller=FakeProcess(clock,exit_at=exit_at);frontend=FakeProcess(clock,pid=99)
            mirror=container/'boot-events.log'
            def on_sleep(now):
                if marker_at is not None and now>=marker_at and not mirror.exists():
                    mirror.write_text('[BOOT] '+json.dumps({'event':'playable_verified','ticks_ms':int(now*1000)})+'\n',encoding='utf8')
            clock.on_sleep=on_sleep
            def start(args,stdout=None,stderr=None):
                events.append(('launch',clock.value,list(args)))
                if console:
                    stdout.write((self.app_id+': 4242\n').encode());stdout.flush()
                return controller
            def capture(args,**kwargs):
                events.append(('capture',clock.value))
                Path(args[-1]).write_bytes(b'fake native screenshot; PNG validity mocked separately')
                clock.value+=capture_delay
                return SimpleNamespace(returncode=0)
            def diagnose(*args):
                events.append(('diagnostics',clock.value))
                clock.value+=diagnostic_delay
                return {'diagnostic_only':True,'seconds':diagnostic_delay}
            def cleanup(args,**kwargs):
                self.assertEqual(args[:3],['xcrun','simctl','terminate'])
                events.append(('cleanup',clock.value))
                return SimpleNamespace(returncode=0,stdout=b'',stderr=b'')
            info={'width':1320,'height':2868,'sha256':'a'*64} if png_valid else None
            with contextlib.ExitStack() as stack:
                stack.enter_context(patch.object(boot.time,'monotonic',clock.monotonic))
                stack.enter_context(patch.object(boot.time,'sleep',clock.sleep))
                ready=stack.enter_context(patch.object(boot.subprocess,'check_output',return_value=str(container)))
                popen=stack.enter_context(patch.object(boot.subprocess,'Popen',side_effect=start))
                stack.enter_context(patch.object(boot.subprocess,'run',side_effect=cleanup))
                stack.enter_context(patch.object(boot,'run',side_effect=capture))
                stack.enter_context(patch.object(boot,'png_info',return_value=info))
                diagnostics=stack.enter_context(patch.object(boot,'failure_diagnostics',side_effect=diagnose))
                yield SimpleNamespace(clock=clock,events=events,output=output,container=container,
                    frontend=frontend,controller=controller,popen=popen,ready=ready,diagnostics=diagnostics)

    def observe(self,case):
        return boot.observe(self.device,self.app_id,case.output,'cold',case.frontend,
            provenance={'pck_sha256':'b'*64,'mode':'release'})

    def test_19_second_marker_passes_without_sampling_and_capture_time_is_excluded(self):
        with self.launch(marker_at=19,capture_delay=8) as case:
            result=self.observe(case)
            self.assertEqual(result['status'],'VERIFIED')
            self.assertEqual(result['observed_elapsed_seconds'],19)
            self.assertTrue(result['within_20_seconds'])
            self.assertTrue(result['app_process_confirmed'])
            self.assertEqual(result['app_pid_from_console'],4242)
            case.diagnostics.assert_not_called()
            self.assertEqual(case.events[0][2],['xcrun','simctl','launch','--console-pty','--terminate-running-process',self.device,self.app_id,'--audio-driver','Dummy'])
            saved=json.loads((case.output/'cold-result.json').read_text())
            self.assertEqual(saved['provenance']['pck_sha256'],'b'*64)
            self.assertEqual(saved['console_bytes'],len((self.app_id+': 4242\n').encode()))

    def test_20_second_marker_is_late_and_diagnostics_cannot_change_frozen_time(self):
        with self.launch(marker_at=20,capture_delay=2,diagnostic_delay=15) as case:
            result=self.observe(case)
            self.assertFalse(result['within_20_seconds'])
            self.assertEqual(result['status'],'BLOCKED')
            self.assertEqual(result['launch_to_verified_seconds'],20)
            names=[x[0] for x in case.events]
            self.assertLess(names.index('capture'),names.index('diagnostics'))
            self.assertEqual(case.events[names.index('diagnostics')][1],22)
            self.assertEqual(case.clock.value,37)

    def test_21_second_marker_remains_failed(self):
        with self.launch(marker_at=21,diagnostic_delay=4) as case:
            result=self.observe(case)
            self.assertEqual(result['observation_status'],'playable_verified')
            self.assertEqual(result['observed_elapsed_seconds'],21)
            self.assertFalse(result['within_20_seconds'])

    def test_empty_release_console_ends_at_45_seconds_without_claiming_app_process(self):
        with self.launch(console=False) as case:
            result=self.observe(case)
            self.assertEqual(result['observed_elapsed_seconds'],45)
            self.assertEqual(result['observation_status'],'observation_timeout')
            self.assertIsNone(result['playable_verified'])
            self.assertFalse(result['within_20_seconds'])
            self.assertFalse(result['game_launch_started'])
            self.assertFalse(result['app_process_confirmed'])
            self.assertTrue(result['launch_request_started'])
            self.assertEqual(result['console_bytes'],0)
            case.diagnostics.assert_called_once_with(self.device,self.app_id,case.output,'cold',None)

    def test_controller_exit_is_preserved_and_does_not_pass(self):
        with self.launch(console=False,exit_at=2) as case:
            result=self.observe(case)
            self.assertEqual(result['observation_status'],'launch_controller_exited')
            self.assertEqual(result['launch_controller_exit_code_at_decision'],7)
            self.assertEqual(result['observed_elapsed_seconds'],2)
            self.assertFalse(result['within_20_seconds'])

    def test_nonzero_controller_exit_cannot_pass_even_with_a_fast_marker(self):
        with self.launch(marker_at=2,exit_at=2) as case:
            result=self.observe(case)
            self.assertTrue(result['within_20_seconds'])
            self.assertEqual(result['status'],'BLOCKED')
            self.assertEqual(result['failure_reason'],'launch_controller_error')
            boot.save_results(case.output,[dict(result) for _ in range(4)],result['provenance'])
            self.assertEqual(json.loads((case.output/'summary.json').read_text())['status'],'BLOCKED')

    def test_valid_marker_with_invalid_native_png_is_blocked(self):
        with self.launch(marker_at=1,png_valid=False) as case:
            result=self.observe(case)
            self.assertTrue(result['within_20_seconds'])
            self.assertFalse(result['original_png_valid'])
            self.assertEqual(result['status'],'BLOCKED')
            case.diagnostics.assert_called_once()

    def test_observation_limit_cannot_be_extended(self):
        with self.launch() as case:
            with self.assertRaisesRegex(ValueError,'remain 45'):
                boot.observe(self.device,self.app_id,case.output,'cold',case.frontend,limit=60)
            case.ready.assert_not_called();case.popen.assert_not_called()

    def test_preparation_failure_has_structured_result_and_never_launches(self):
        with self.launch(console=False) as case:
            def timeout(*args,**kwargs):
                case.clock.value+=60
                raise subprocess.TimeoutExpired(args[0],60)
            case.ready.side_effect=timeout
            result=self.observe(case)
            self.assertEqual(result['status'],'BLOCKED_PREPARATION')
            self.assertEqual(result['failure_reason'],'app_container_not_ready')
            self.assertEqual(result['preparation']['seconds'],180)
            self.assertEqual(len(result['preparation']['attempts']),3)
            self.assertIsNone(result['observed_elapsed_seconds'])
            self.assertFalse(result['launch_request_started'])
            case.popen.assert_not_called();case.diagnostics.assert_not_called()
            self.assertEqual(json.loads((case.output/'cold-result.json').read_text())['status'],'BLOCKED_PREPARATION')

    def test_frontend_exit_has_structured_preparation_failure(self):
        with self.launch() as case:
            case.frontend.returncode=1
            result=self.observe(case)
            self.assertEqual(result['failure_reason'],'frontend_exited')
            case.popen.assert_not_called()

class DiagnosticChecks(unittest.TestCase):
    app_id=MeasurementChecks.app_id
    def test_console_pid_does_not_accept_a_prefixed_app_identity(self):
        self.assertIsNone(boot.console_pid('evil.'+self.app_id+': 999',self.app_id))
        self.assertEqual(boot.console_pid(self.app_id+': 123',self.app_id),123)
        self.assertEqual(boot.console_pid('SevenDistrict[456:1] native log',self.app_id),456)
    def test_diagnostics_filter_exact_app_id_and_pid_and_never_sample_unrelated_process(self):
        with tempfile.TemporaryDirectory(prefix='seven-diag-unit-') as folder:
            output=Path(folder);calls=[]
            def run(args,**kwargs):
                calls.append((args,kwargs['timeout']))
                if args[-2:]==['launchctl','list']:
                    return SimpleNamespace(returncode=0,stdout=(f'123 0 UIKitApplication:{self.app_id}[abc]\n999 0 UIKitApplication:{self.app_id}.other[def]\n777 0 unrelated\n').encode(),stderr=b'')
                if 'log' in args:
                    text=f'2026 app SevenDistrict[123:1] app event\n2026 Other[999:1] unrelated\n2026 SpringBoard[7:1] {self.app_id} launch request\n2026 Other[9:1] {self.app_id}.other unrelated'
                    return SimpleNamespace(returncode=0,stdout=text.encode(),stderr=b'')
                self.assertEqual(args[:2],['sample','123'])
                return SimpleNamespace(returncode=0,stdout=b'',stderr=b'')
            with patch.object(boot.subprocess,'run',side_effect=run):
                result=boot.failure_diagnostics('device',self.app_id,output,'cold')
            self.assertEqual(result['app_pid_for_diagnostics'],123)
            self.assertEqual(len(result['app_process_lines']),1)
            self.assertIn('SevenDistrict[123:1]',result['app_system_log'])
            self.assertIn(self.app_id+' launch request',result['app_system_log'])
            self.assertNotIn('unrelated',result['app_system_log'])
            self.assertLessEqual(len(result['app_system_log']),8192)
            self.assertTrue(all(timeout<=4 for _,timeout in calls))

    def test_pid_disagreement_prevents_sampling(self):
        with tempfile.TemporaryDirectory(prefix='seven-diag-unit-') as folder:
            def run(args,**kwargs):
                if args[0]=='sample':self.fail('disagreeing PID must not be sampled')
                return SimpleNamespace(returncode=0,stdout=(f'123 0 UIKitApplication:{self.app_id}[abc]\n').encode(),stderr=b'')
            with patch.object(boot.subprocess,'run',side_effect=run):
                result=boot.failure_diagnostics('device',self.app_id,Path(folder),'cold',app_pid=555)
            self.assertTrue(result['pid_disagreement'])
            self.assertIsNone(result['app_pid_for_diagnostics'])
            self.assertEqual(result['commands']['app_sample']['skipped'],'no_unique_app_id_bound_pid')

    def test_console_pid_without_matching_app_process_is_not_sampled(self):
        with tempfile.TemporaryDirectory(prefix='seven-diag-unit-') as folder:
            def run(args,**kwargs):
                if args[0]=='sample':self.fail('unconfirmed console PID must not be sampled')
                return SimpleNamespace(returncode=0,stdout=b'777 0 unrelated\n',stderr=b'')
            with patch.object(boot.subprocess,'run',side_effect=run):
                result=boot.failure_diagnostics('device',self.app_id,Path(folder),'cold',app_pid=123)
            self.assertTrue(result['app_process_not_confirmed'])
            self.assertIsNone(result['app_pid_for_diagnostics'])

    def test_diagnostic_subprocess_timeouts_share_one_10_second_budget(self):
        with tempfile.TemporaryDirectory(prefix='seven-diag-unit-') as folder:
            clock=FakeClock();timeouts=[]
            def timeout(args,**kwargs):
                timeouts.append(kwargs['timeout']);clock.value+=kwargs['timeout']
                if args[-2:]==['launchctl','list']:
                    return SimpleNamespace(returncode=0,stdout=(f'123 0 UIKitApplication:{self.app_id}[abc]\n').encode(),stderr=b'')
                raise subprocess.TimeoutExpired(args,kwargs['timeout'])
            with patch.object(boot.time,'monotonic',clock.monotonic),patch.object(boot.subprocess,'run',side_effect=timeout):
                result=boot.failure_diagnostics('device',self.app_id,Path(folder),'cold',app_pid=123)
            self.assertEqual(timeouts,[3,3,4])
            self.assertEqual(result['seconds'],10)
            self.assertTrue(result['commands']['app_sample']['timed_out'])

class SourceAndSummaryChecks(unittest.TestCase):
    def test_mode_and_feature_mismatch_rejected_before_source_build_or_launch(self):
        for data in [{'exportMode':'debug','validationFeature':'boot_validation'}, {'exportMode':'release','validationFeature':'ordinary'}]:
            with self.subTest(data=data),tempfile.TemporaryDirectory(prefix='seven-contract-unit-') as folder:
                root=Path(folder);meta=root/'source.json';meta.write_text(json.dumps(data));output=root/'output'
                with patch.object(boot.verify,'verify_source') as source,patch.object(boot,'run') as build,patch.object(boot.subprocess,'Popen') as launch:
                    with self.assertRaises(RuntimeError):
                        boot.main(['--source',str(root),'--metadata',str(meta),'--output',str(output),'--mode','release'])
                source.assert_not_called();build.assert_not_called();launch.assert_not_called()
                self.assertEqual(json.loads((output/'results.json').read_text()),[])
                self.assertEqual(json.loads((output/'summary.json').read_text())['status'],'BLOCKED')

    def test_main_finally_preserves_partial_results_when_later_preparation_fails(self):
        with tempfile.TemporaryDirectory(prefix='seven-summary-unit-') as folder:
            root=Path(folder);source=root/'source';source.mkdir();meta=root/'source.json'
            meta.write_text(json.dumps({'exportMode':'release','validationFeature':'boot_validation'}));output=root/'output'
            report={'architectures':['arm64']}
            inventory={'runtimes':[{'isAvailable':True,'identifier':'com.apple.CoreSimulator.SimRuntime.iOS-26-2','version':'26.2'}],
                'devicetypes':[{'name':'iPhone 17 Pro Max','identifier':'iphone-model'},{'name':'iPad Pro 13-inch (M4)','identifier':'ipad-model'}]}
            def checked(args,**kwargs):
                if args[2:]==['list','--json']:return json.dumps(inventory)
                if args[2]=='create':return MeasurementChecks.device
                self.fail('unexpected simulator query '+str(args))
            cold={'moment':'cold','status':'VERIFIED','within_20_seconds':True,'original_png_valid':True,'launch_request_started':True}
            relaunch={'moment':'relaunch','status':'BLOCKED_PREPARATION','within_20_seconds':False,'original_png_valid':False,'launch_request_started':False}
            frontend=FakeProcess(FakeClock(),pid=99)
            with contextlib.ExitStack() as stack:
                stack.enter_context(patch.dict(boot.os.environ,{'RUNNER_TEMP':str(root),'DEVELOPER_DIR':str(root)}))
                stack.enter_context(patch.object(boot.platform,'machine',return_value='arm64'))
                stack.enter_context(patch.object(boot.verify,'verify_source',return_value={'engineVersion':'4.7.2'}))
                stack.enter_context(patch.object(boot.verify,'inspect_app',return_value=report))
                stack.enter_context(patch.object(boot,'simulator_source',return_value=source))
                stack.enter_context(patch.object(boot,'build_provenance',return_value={'pck_sha256':'c'*64}))
                stack.enter_context(patch.object(boot,'run',return_value=SimpleNamespace(returncode=0)))
                stack.enter_context(patch.object(boot.subprocess,'check_output',side_effect=checked))
                stack.enter_context(patch.object(boot.subprocess,'Popen',return_value=frontend))
                stack.enter_context(patch.object(boot.subprocess,'run',return_value=SimpleNamespace(returncode=0)))
                observed=stack.enter_context(patch.object(boot,'observe',side_effect=[cold,relaunch]))
                with self.assertRaisesRegex(RuntimeError,'Boot preparation failed'):
                    boot.main(['--source',str(root),'--metadata',str(meta),'--output',str(output),'--mode','release'])
                self.assertEqual(observed.call_count,2)
            results=json.loads((output/'results.json').read_text());summary=json.loads((output/'summary.json').read_text())
            self.assertEqual(len(results),2)
            self.assertEqual(summary['recorded_cases'],2)
            self.assertEqual(summary['launched_cases'],1)
            self.assertEqual(summary['error'],{'type':'RuntimeError'})
            self.assertEqual(summary['provenance']['pck_sha256'],'c'*64)
            self.assertEqual(summary['status'],'BLOCKED')

    def test_provenance_binds_actual_bytes_without_inventing_engine_commit(self):
        with tempfile.TemporaryDirectory(prefix='seven-provenance-unit-') as folder:
            root=Path(folder);source=root/'source';app=root/'SevenDistrict.app';output=root/'output'
            library=source/'SevenDistrict.xcframework/ios-arm64_x86_64-simulator/libgodot.a';library.parent.mkdir(parents=True);library.write_bytes(b'actual simulator library')
            app.mkdir();output.mkdir();(app/'SevenDistrict').write_bytes(b'actual executable')
            (app/'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':'SevenDistrict'}))
            metadata={'exportMode':'release','validationFeature':'boot_validation','sourceSnapshotSha256':'d'*64,'zip':{'sha256':'e'*64},'baseCommit':'f'*40}
            meta=root/'source.json';meta.write_text(json.dumps(metadata))
            arguments=SimpleNamespace(metadata=meta,output=output,mode='release')
            report={'projectId':'seven-district-reckoning','appId':MeasurementChecks.app_id,'version':'1.0.0','build':1,'pckSha256':'b'*64,'sdk':'iphonesimulator26.2','architectures':['arm64']}
            result=boot.build_provenance(arguments,metadata,{'engineVersion':'4.7.2'},source,app,report,'arm64')
            self.assertEqual(result['source_metadata_sha256'],hashlib.sha256(meta.read_bytes()).hexdigest())
            self.assertEqual(result['simulator_library_sha256'],hashlib.sha256(library.read_bytes()).hexdigest())
            self.assertEqual(result['executable_sha256'],hashlib.sha256((app/'SevenDistrict').read_bytes()).hexdigest())
            self.assertEqual(result['helper_sha256'],boot.digest(Path(boot.__file__)))
            self.assertEqual(result['sdk'],'iphonesimulator26.2')
            self.assertEqual(result['architectures'],['arm64'])
            self.assertEqual(result['validation_feature'],'boot_validation')
            self.assertIsNone(result['simulator_engine_commit'])

if __name__=='__main__':unittest.main()
