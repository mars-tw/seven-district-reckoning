"""Summarize measured stages and long waits without inferring success from silence."""
import argparse
import json
from pathlib import Path

def analyze(path):
    rows=[]
    for line in path.read_text(encoding='utf8',errors='replace').splitlines():
        if '[BOOT] ' not in line:continue
        try:rows.append(json.loads(line.split('[BOOT] ',1)[1]))
        except json.JSONDecodeError:pass
    resources=[r for r in rows if r.get('event')=='resource_end']
    waits=[]
    for before,after in zip(rows,rows[1:]):
        if 'ticks_ms' not in before or 'ticks_ms' not in after:continue
        waits.append({'from':before['event'],'to':after['event'],'phase':before.get('phase'),
                      'milliseconds':after['ticks_ms']-before['ticks_ms'],'after_ticks_ms':before['ticks_ms']})
    return {'boot_records':len(rows),'last_record':rows[-1] if rows else None,
            'phases':[r for r in rows if r['event'] in ['autoload_init','autoload_ready','main_scene_ready','phase','phase_end','core_ready','title_drawn','shader_warmup_begin','shader_warmup_end','playable_verified','probe_failed']],
            'longest_resource_loads':sorted(resources,key=lambda r:r['duration_ms'],reverse=True)[:10],
            'longest_gaps':sorted(waits,key=lambda r:r['milliseconds'],reverse=True)[:10],
            'absence_of_boot_is_not_proof_of_a_game_deadlock':not rows}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('input',type=Path)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args()
    paths=sorted(a.input.rglob('*-boot.log')) or sorted(a.input.rglob('*-console.log'))
    result={x.relative_to(a.input).as_posix():analyze(x) for x in paths}
    a.output.write_text(json.dumps(result,indent=2)+'\n',encoding='utf8')
    print(json.dumps({k:{'records':v['boot_records'],'last':v['last_record']} for k,v in result.items()}))
if __name__=='__main__':main()
