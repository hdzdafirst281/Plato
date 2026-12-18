"""Run the shipped debug-only probe against the production RemoteViews renderer."""
from qa import *
import argparse
from datetime import datetime, timedelta, timezone

p=argparse.ArgumentParser()
p.add_argument('label')
p.add_argument('--width',type=int,default=172)
p.add_argument('--square',type=int,default=224)
p.add_argument('--compact',type=int,default=104)
p.add_argument('--font',type=float,default=2)
p.add_argument('--require-current-probe',action='store_true')
args=p.parse_args()
assert re.fullmatch('[a-z0-9-]+',args.label)
guard()
debug='vn.zenithas.plato.widgetdev'
assert debug.endswith('.widgetdev')
epoch=int(adb('shell','date','+%s').decode().strip())
offset=adb('shell','date','+%z').decode().strip()
minutes=(1 if offset[0]=='+' else -1)*(int(offset[1:3])*60+int(offset[3:5]))
now=datetime.fromtimestamp(epoch,timezone(timedelta(minutes=minutes)))
monday=now.replace(hour=0,minute=0,second=0,microsecond=0)-timedelta(days=now.weekday())
cases=json.loads((HERE/'cases.json').read_bytes())
assert len(cases)==324
for case in cases:
    snapshot=case['snapshot']
    if snapshot.get('version')==1:
        snapshot.update(generatedAt=(epoch-1)*1000,localWeekStart=monday.strftime('%Y-%m-%d'),utcOffsetMinutes=minutes)
        if case['name']!='expired': snapshot['validUntil']=int((monday+timedelta(days=7)).timestamp()*1000)
source=HERE/'native-cases.json'
source.write_text(json.dumps(cases),encoding='utf-8')
adb('push',str(source),'/data/local/tmp/plato-p5-cases.json')
adb('shell','run-as',debug,'mkdir','-p','files')
adb('shell','run-as',debug,'cp','/data/local/tmp/plato-p5-cases.json','files/widget_cases.json')
old_font=adb('shell','settings','get','system','font_scale').decode().strip()
folder=HERE/args.label; folder.mkdir(exist_ok=True)
try:
    adb('shell','settings','put','system','font_scale',str(args.font))
    adb('shell','run-as',debug,'rm','-f','files/widget-evidence/checks.json')
    adb('shell','am','start','-S','-n',debug+'/vn.zenithas.plato.widgets.WidgetDebugActivity','--ei','width',str(args.width),'--ei','squareHeight',str(args.square),'--ei','compactHeight',str(args.compact))
    pid=adb('shell','pidof',debug,check=False).decode().strip()
    deadline=time.monotonic()+600
    while time.monotonic()<deadline:
        raw=adb('exec-out','run-as',debug,'cat','files/widget-evidence/checks.json',check=False)
        try: result=json.loads(raw); break
        except (ValueError,UnicodeError):
            if pid and not adb('shell','pidof',debug,check=False).strip():
                error=adb('logcat','-d','--pid='+pid,'-s','AndroidRuntime:E','*:S',check=False).decode(errors='replace')
                (folder/'native-failure.log').write_text(error,encoding='utf-8')
                raise RuntimeError('Native probe process exited: '+error[-2000:])
            time.sleep(1)
    else: raise RuntimeError('Native probe timeout')
    assert len(result['cases'])==650
    (folder/'checks.json').write_bytes(raw)
    if args.require_current_probe:
        assert result.get('probeVersion')==2,result.keys()
        assert all(c.get('legacyWeightValid') and c.get('legacyUnitWeightValid') and c.get('unitHeightFits') for c in result['cases'])
    assert result['width']==args.width and result['squareHeight']==args.square and result['compactHeight']==args.compact
    assert abs(result['fontScale']-args.font)<.02
    metadata={k:v for k,v in result.items() if k!='cases'}
    metadata.update(avd=guard(),density=adb('shell','wm','density').decode().strip(),offsetMinutes=minutes)
    (folder/'summary.json').write_text(json.dumps(metadata,indent=2)+'\n',encoding='utf-8')
    for name in ('vi_12_true_rank5','vi_50_true_rank5','vi_100_true_rank8','vi_1000_true_rank8','setupRequired'):
        for size in ('2x1','2x2'):
            image=adb('exec-out','run-as',debug,'cat',f'files/widget-evidence/{name}_{size}.png')
            assert image.startswith(b'\x89PNG')
            (folder/f'{name}_{size}.png').write_bytes(image)
    print(json.dumps(metadata),flush=True)
    assert result['failures']==0, [c for c in result['cases'] if not c['pass']][:8]
    deadline=time.monotonic()+30
    while time.monotonic()<deadline:
        try:
            dispatch=json.loads(adb('exec-out','run-as',debug,'cat','files/widget-evidence/dispatch.json',check=False))
            if dispatch.get('completed'):break
        except ValueError:pass
        time.sleep(.2)
    else:raise AssertionError('No completed native dispatch')
    assert dispatch['turns']==650 and dispatch['receiverDispatchedDuringChecks'],dispatch
    (folder/'dispatch.json').write_text(json.dumps(dispatch,indent=2),encoding='utf-8')
finally:
    adb('shell','settings','put','system','font_scale',old_font if old_font!='null' else '1.0')
    adb('shell','rm','-f','/data/local/tmp/plato-p5-cases.json')
