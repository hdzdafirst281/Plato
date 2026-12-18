"""Native SharedPreferences/CAS and owned intent validation in the QA package."""
from qa import *

guard()
debug='vn.zenithas.plato.widgetdev'
activity=debug+'/vn.zenithas.plato.widgets.WidgetDebugActivity'
if len(widget_ids(debug))<2:
    assert int(adb('shell','getprop','ro.build.version.sdk'))>=26, 'Pin both QA widgets manually on API24/25 first'
    for kind in ('square','compact'):
        adb('shell','am','start','-f','0x18000000','-n',activity,'--es','pin',kind)
        for attempt in range(15):
            state=tree()
            # Launcher exposes text children with clickable=false; the parent
            # handles the tap, so use the visible action label's bounds.
            button=next((n for n in state.iter('node')if n.get('text','').casefold()in ('add to home screen','thêm vào màn hình chính','add automatically','add widget','add')),None)
            if button is not None:
                tap(button)
                break
            time.sleep(.5)
        else:raise AssertionError('QA pin dialog missing')
        time.sleep(1)
assert len(widget_ids(debug))>=2
adb('shell','run-as',debug,'rm','-f','files/widget-evidence/cache-checks.json')
adb('shell','am','start','-W','-S','-n',activity,'--ez','cacheChecks','true')
deadline=time.monotonic()+30
while time.monotonic()<deadline:
    try:
        data=json.loads(adb('exec-out','run-as',debug,'cat','files/widget-evidence/cache-checks.json',check=False))
        break
    except ValueError:time.sleep(.2)
else:raise AssertionError('No native cache result')
assert len(data['cases'])==25 and data['failures']==0,data
(HERE/'native-cache-checks.json').write_text(json.dumps(data,indent=2),encoding='utf-8')
print(json.dumps({'cacheAndIntentCases':len(data['cases']),'failures':0}),flush=True)
