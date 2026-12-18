"""Run the debug-only production renderer checks on the exact QA AVD, no DB access."""
from pathlib import Path
import json
import hashlib
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

from qa import HERE,REPO,adb,guard,tree,tap

PACKAGE='vn.zenithas.plato.widgetdev'
ACTIVITY=PACKAGE+'/vn.zenithas.plato.widgets.WidgetDebugActivity'
assert guard()=='Plato_P5_API37.0'
old_font=adb('shell','settings','get','system','font_scale').decode().strip()


def unobstructed(label):
    try:
        state=tree()
    except RuntimeError:
        # Font/config changes can leave UIAutomator briefly without an idle hierarchy.
        time.sleep(3)
        state=tree()
    if any(n.get('text')=="System UI isn't responding"for n in state.iter('node')):
        tap(next(n for n in state.iter('node')if n.get('text')=='Wait'))
        time.sleep(2)
        state=tree()
    assert not any("isn't responding"in n.get('text','')for n in state.iter('node'))
    (HERE/(label+'.xml')).write_bytes(ET.tostring(state,encoding='utf-8'))
    (HERE/(label+'.png')).write_bytes(adb('exec-out','screencap','-p'))
    return state


def pending_gallery():
    # NEW_TASK|MULTIPLE_TASK prevents Android reusing a completed probe Activity
    # and silently delivering the new extras only to onNewIntent().
    adb('shell','am','start','-f','0x18000000','-n',ACTIVITY,'--ez','uiGallery','true','--ez','uiPending','true')
    time.sleep(3)
    state=unobstructed('native-pending')
    labels=[n.get('text','')for n in state.iter('node')]
    assert sum(' · pending · 'in t for t in labels)==2 and not any(' · active · 'in t for t in labels)


if '--pending-only' in sys.argv:
    pending_gallery()
    raise SystemExit(0)

results=[]
try:
    for scale in [1,2]:
        adb('shell','settings','put','system','font_scale',str(scale))
        adb('shell','run-as',PACKAGE,'rm','-f','files/widget-ui-review/checks.json','files/widget-ui-review/dispatch.json')
        adb('shell','am','start','-S','-n',ACTIVITY,'--ez','uiChecks','true')
        deadline=time.monotonic()+300
        while time.monotonic()<deadline:
            raw=adb('exec-out','run-as',PACKAGE,'cat','files/widget-ui-review/checks.json',check=False)
            try:
                data=json.loads(raw)
                if 'cachedCaptionUpgrade'in data and abs(data['fontScale']-scale)<.02:break
            except (ValueError,UnicodeError):pass
            time.sleep(.5)
        else:raise AssertionError('No fresh native UI checks')
        folder=HERE/f'font{scale}';folder.mkdir(exist_ok=True)
        (folder/'checks.json').write_bytes(raw)
        assert len(data['cases'])==168 and data['failures']==0,[x for x in data['cases']if not x['pass']][:4]
        assert all(tier.get('sameIntensity') is True for group in data['brightness'] for tier in group['tiers'])
        assert all(x['pass']for x in data['cachedCaptionUpgrade'])
        dispatch_deadline=time.monotonic()+30
        while time.monotonic()<dispatch_deadline:
            try:
                dispatch=json.loads(adb('exec-out','run-as',PACKAGE,'cat','files/widget-ui-review/dispatch.json',check=False))
                if dispatch['completed']:break
            except (ValueError,KeyError):pass
            time.sleep(.2)
        else:raise AssertionError('No completed batched dispatch evidence')
        assert dispatch['turns']==210 and dispatch['receiverDispatchedDuringChecks'],dispatch
        assert dispatch['maxBatchMs']<5000,dispatch
        (folder/'dispatch.json').write_text(json.dumps(dispatch,indent=2)+'\n',encoding='utf-8')
        identical=0
        for weeks in [0,12,50,100,1000]:
            for done in ['true','false']:
                for size in ['2x1','2x2']:
                    name=f'{weeks}_{done}_{size}.png'
                    image=adb('exec-out','run-as',PACKAGE,'cat','files/widget-ui-review/'+name)
                    assert image.startswith(b'\x89PNG')
                    (folder/name).write_bytes(image)
                    manifest=json.loads((REPO/'plato_docs/assets/home-widgets/golden-sha256.json').read_text(encoding='utf-8'))
                    assert hashlib.sha256(image).hexdigest()==manifest[f'font{scale}/'+name],name
                    identical+=1
        results.append({'fontScale':scale,'layoutCases':len(data['cases']),'brightnessGroups':len(data['brightness']),'cachedCaptionUpgrade':data['cachedCaptionUpgrade'],'failures':0,'dispatch':dispatch,'unchangedPngs':identical})
        print(json.dumps(results[-1],ensure_ascii=True),flush=True)
        if scale==1:unobstructed('native-active')
    adb('shell','settings','put','system','font_scale','1')
    pending_gallery()
finally:
    adb('shell','settings','put','system','font_scale',old_font if old_font!='null'else'1')
(HERE/'native-ui-results.json').write_text(json.dumps(results,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
