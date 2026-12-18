from pathlib import Path
import json
import sys
import time
from qa import HERE,adb,guard

assert guard()=='Plato_P5_API37.0'
package='vn.zenithas.plato.widgetdev'
activity=package+'/vn.zenithas.plato.widgets.WidgetDebugActivity'
for name in ['checks.json','dispatch.json']:
    adb('shell','run-as',package,'rm','-f','files/widget-ui-review/'+name)
started=adb('shell','am','start','-W','-S','-n',activity,'--ez','uiChecks','true').decode(errors='replace')
assert 'Status: ok' in started and 'WidgetDebugActivity' in started,started
adb('shell','input','keyevent','KEYCODE_BACK')
deadline=time.monotonic()+15
while time.monotonic()<deadline:
    try:
        data=json.loads(adb('exec-out','run-as',package,'cat','files/widget-ui-review/dispatch.json',check=False))
        break
    except ValueError:time.sleep(.2)
else:raise AssertionError('No lifecycle cancellation result')
assert data['completed'] is False and 0<data['turns']<210,data
time.sleep(.5)
adb('shell','run-as',package,'test','!','-e','files/widget-ui-review/checks.json')
(HERE/'cancellation.json').write_text(json.dumps(data,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'cancelled':True,'turnsBeforeDestroy':data['turns']}),flush=True)
