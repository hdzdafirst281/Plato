"""ADB operations limited to the explicitly named widget QA emulators."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

sys.stdout.reconfigure(encoding='utf-8')
sys.stderr.reconfigure(encoding='utf-8')

REPO = Path(__file__).resolve().parents[2]
HERE = REPO / 'work/widget-qa'
HERE.mkdir(parents=True, exist_ok=True)
local_properties = REPO / 'plato_gymapp/android/local.properties'
sdk_path = os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME')
if not sdk_path and local_properties.is_file():
    sdk_path = next((line.split('=', 1)[1].replace('\\:', ':').replace('\\\\', '\\')
                     for line in local_properties.read_text(encoding='utf-8').splitlines()
                     if line.startswith('sdk.dir=')), None)
if not sdk_path:
    raise RuntimeError('Set ANDROID_SDK_ROOT or configure android/local.properties')
SDK_ROOT = Path(sdk_path)
ADB = shutil.which('adb') or str(SDK_ROOT / 'platform-tools' / ('adb.exe' if os.name == 'nt' else 'adb'))
SERIAL = os.environ.get('ANDROID_SERIAL', 'emulator-5554')
PACKAGE = 'vn.zenithas.plato.widgetrelease'
assert SERIAL in ('emulator-5554', 'emulator-5556')


def adb(*args, check=True, timeout=45):
    result = subprocess.run([ADB, '-s', SERIAL, *args], capture_output=True, timeout=timeout)
    if check and result.returncode:
        raise RuntimeError(f'ADB {args}: {result.stderr.decode(errors="replace")}')
    return result.stdout


def guard():
    name = adb('emu', 'avd', 'name').decode().splitlines()[0].strip()
    assert name.startswith('Plato_P5_API') or name == 'Plato_Widget_Tablet_P0', name
    assert adb('shell', 'getprop', 'sys.boot_completed').strip() == b'1'
    return name


def tree():
    for _ in range(3):
        result = adb('shell', 'uiautomator', 'dump', '/data/local/tmp/plato-p5-tree.xml')
        if b'dumped to' in result:
            return ET.fromstring(adb('shell', 'cat', '/data/local/tmp/plato-p5-tree.xml'))
    raise RuntimeError('UI hierarchy unavailable')


def tap(node):
    x1,y1,x2,y2 = map(int,re.findall(r'\d+',node.get('bounds')))
    adb('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2))


def capture(label):
    assert re.fullmatch('[a-z0-9-]+', label)
    state=tree()
    (HERE/(label+'.xml')).write_bytes(ET.tostring(state,encoding='utf-8'))
    (HERE/(label+'.png')).write_bytes(adb('exec-out','screencap','-p'))
    return state


def package_logs(since=None):
    info=adb('shell','dumpsys','package',PACKAGE).decode(errors='replace')
    uid=re.search(r'(?:userId|appId)=(\d+)',info)
    assert uid,'QA package UID was not available'
    start=['-T',since] if since else []
    sdk=int(adb('shell','getprop','ro.build.version.sdk').decode().strip())
    if sdk>=26: identity=['--uid='+uid[1]]
    else:
        pid=adb('shell','pidof',PACKAGE,check=False).decode().strip()
        if not pid: return ''
        identity=['--pid='+pid.split()[0]]
    return adb('logcat','-d',*identity,*start,'-s','flutter:I','WM-WorkerWrapper:D','AndroidRuntime:E','*:S').decode(errors='replace')


def save(label, data):
    (HERE/(label+'.json')).write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(data,ensure_ascii=False),flush=True)


def widget_node(node, name):
    # API37 exposes the host namespace for views inflated from a remote package.
    return node.get('resource-id') in {PACKAGE+':id/'+name,'vn.zenithas.plato.widgetdev:id/'+name}


def widgets():
    use_host=os.environ.get('P5_USE_TEST_HOST')=='1'
    if use_host:
        state=tree()
        roots=[n for n in state.iter('node') if widget_node(n,'plato_widget_root')]
        quick=[n for n in state.iter('node') if widget_node(n,'plato_widget_quick_hit')]
        if len(roots)==2 and len(quick)==1: return state,roots,quick[0]
        adb('shell','am','start','-S','-n','vn.zenithas.plato.widgetdev/vn.zenithas.plato.widgets.WidgetDebugActivity','--ez','hostRelease','true')
    else: adb('shell','input','keyevent','KEYCODE_HOME')
    for _ in range(6):
        state=tree()
        roots=[n for n in state.iter('node') if widget_node(n,'plato_widget_root')]
        quick=[n for n in state.iter('node') if widget_node(n,'plato_widget_quick_hit')]
        if len(roots)==2 and len(quick)==1: return state,roots,quick[0]
        if use_host: time.sleep(1)
        else:
            screen=list(map(int,re.findall(r'\d+',next(state.iter('node')).get('bounds'))))
            adb('shell','input','swipe',str(int(screen[2]*.85)),str(int(screen[3]*.75)),str(int(screen[2]*.15)),str(int(screen[3]*.75)),'300')
    raise RuntimeError('The two isolated release widgets are not visible')


def widget_ids(package=PACKAGE):
    assert package in (PACKAGE, 'vn.zenithas.plato.widgetdev')
    dump=adb('shell','dumpsys','appwidget').decode(errors='replace')
    matches=list(re.finditer(r'\[\d+\]\s+id=(\d+)',dump))
    return sorted(int(m[1]) for i,m in enumerate(matches)
                  if package+'/' in dump[m.end():matches[i+1].start() if i+1<len(matches) else len(dump)])
