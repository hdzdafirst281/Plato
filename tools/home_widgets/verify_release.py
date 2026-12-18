"""Audit and view the QA release using the OS AppWidget host; never open a workout."""
from pathlib import Path
import hashlib
import json
import re
import subprocess
import sys
import time
import zipfile
import xml.etree.ElementTree as ET

from qa import HERE,REPO,adb,guard,tree,widget_ids,widget_node,SDK_ROOT

PACKAGE='vn.zenithas.plato.widgetrelease'
HOST='vn.zenithas.plato.widgetdev'
ACTIVITY=HOST+'/vn.zenithas.plato.widgets.WidgetDebugActivity'
apk=REPO/'plato_gymapp/build/app/outputs/flutter-apk/app-release.apk'
assert apk.is_file()
aapt=str(sorted((SDK_ROOT/'build-tools').glob('*/aapt.exe' if sys.platform=='win32' else '*/aapt'),key=lambda p:tuple(int(x) for x in re.findall(r'\d+',p.parent.name)))[-1])
badging=subprocess.check_output([aapt,'dump','badging',str(apk)]).decode()
manifest=subprocess.check_output([aapt,'dump','xmltree',str(apk),'AndroidManifest.xml']).decode()
assert "package: name='"+PACKAGE+"'"in badging
assert "sdkVersion:'24'"in badging and "targetSdkVersion:'36'"in badging
assert not re.search(r'android:debuggable[^\n]*0xffffffff',manifest)
assert re.search(r'android:allowBackup[^\n]*0x0\b',manifest)
qa_names=[b'WidgetUiChecks',b'WidgetDebugActivity',b'NativeCacheChecks',b'WidgetFixture',b'WidgetQaBackupAgent']
assert 'WidgetDebugActivity'not in manifest
with zipfile.ZipFile(apk)as z:
    design=json.loads(z.read('assets/home_widgets/design.json'))
    assert design['unit']=='tuần'
    assert all('lib/'+abi+'/libapp.so'in z.namelist()for abi in ['arm64-v8a','x86_64'])
    assert all(b'widget_qa_bench_done' not in z.read('lib/'+abi+'/libapp.so')for abi in ['arm64-v8a','x86_64']), 'Rebuild lib/main.dart after seeding; fixture AOT must never be audited as the app entry'
    dex=[z.read(name)for name in z.namelist()if re.fullmatch(r'classes\d*\.dex',name)]
    assert all(not any(name in block for block in dex)for name in qa_names)
    assert z.read('assets/home_widgets/design.json')==(REPO/'plato_gymapp/android/app/src/main/assets/home_widgets/design.json').read_bytes()
result={'sha256':hashlib.sha256(apk.read_bytes()).hexdigest(),'bytes':apk.stat().st_size,'package':PACKAGE,
        'minSdk':24,'targetSdk':36,'entryPoint':'lib/main.dart','releaseR8':True,'debuggable':False,'allowBackup':False,
        'qaActivitiesAndChecksAbsent':True,'qaAotFixtureAbsent':True,'arm64AndX64AotPresent':True,'caption':'tuần','sources':{}}
for name in ['WidgetRenderer.kt','WidgetRuntime.kt','SnapshotDisplay.kt']:
    path=REPO/'plato_gymapp/android/app/src/main/kotlin/vn/zenithas/plato/widgets'/name
    result['sources'][name]=hashlib.sha256(path.read_bytes()).hexdigest()
(HERE/'release-audit.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('Release audit passed: '+result['sha256'],flush=True)
if '--audit-only' in sys.argv:
    raise SystemExit(0)
assert guard()=='Plato_P5_API37.0'
print(adb('install','-r',str(apk),timeout=180).decode(),flush=True)
adb('shell','appwidget','grantbind','--package',HOST,'--user','0')
try:
    adb('shell','am','start','-S','-n',ACTIVITY,'--ez','hostRelease','true','--ei','hostWidth','304','--ei','hostSquareHeight','233','--ei','hostCompactHeight','108')
    deadline=time.monotonic()+90
    while time.monotonic()<deadline:
        state=tree()
        units=[n for n in state.iter('node')if widget_node(n,'plato_widget_unit')]
        if len(units)==2 and all(n.get('text')=='tuần'for n in units):break
        time.sleep(2)
    else:raise AssertionError('Release providers did not show both updated captions')
    ids=widget_ids()
    assert len(ids)==2
    assert not any("isn't responding"in n.get('text','')for n in state.iter('node'))
    (HERE/'release-native-widgets.xml').write_bytes(ET.tostring(state,encoding='utf-8'))
    (HERE/'release-native-widgets.png').write_bytes(adb('exec-out','screencap','-p'))
    result.update(widgetIds=ids,nativeCaptionBothSizes=True,osHost=True,completed=True)
finally:
    adb('shell','am','start','-W','-S','-n',ACTIVITY,'--ez','hostRelease','true','--ez','deleteHost','true')
    adb('shell','appwidget','revokebind','--package',HOST,'--user','0')
    deadline=time.monotonic()+20
    while widget_ids() and time.monotonic()<deadline:time.sleep(.3)
    assert not widget_ids(),'QA host bindings should be removed'
    result['qaHostBindingsRemoved']=True
(HERE/'release-smoke.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'completed':True,'widgetIds':ids,'caption':'tuần','qaBindingsRemoved':True}),flush=True)
