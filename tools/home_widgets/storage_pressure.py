"""Real ENOSPC in a bounded 1 MiB QA-only prefs mount; never fill /data."""
from qa import *

HOST='vn.zenithas.plato.widgetdev'
ACTIVITY=HOST+'/vn.zenithas.plato.widgets.WidgetDebugActivity'
PREFS='/data/user/0/'+PACKAGE+'/shared_prefs'
ORIGINAL='/data/local/tmp/plato-widget-qa-original-prefs'
assert guard()=='Plato_P5_API37.0'
assert not widget_ids(), 'Start with no QA host bindings'
assert adb('shell','id','-u').strip()==b'2000'
result={'fault':'ENOSPC in a 1 MiB private tmpfs; /data is never filled'}
mounted=False
bound=False

def snapshot():
    raw=adb('shell','cat',PREFS+'/HomeWidgetPreferences.xml')
    item=ET.fromstring(raw).find("string[@name='plato_widget_snapshot_v1']")
    return json.loads(item.text) if item is not None else {}

def refresh():
    adb('shell','am','broadcast','--user','0','-f','0x20','-a','android.intent.action.TIMEZONE_CHANGED',
        '-n',PACKAGE+'/vn.zenithas.plato.widgets.WidgetRefreshReceiver')

try:
    adb('root')
    adb('wait-for-device')
    assert guard()=='Plato_P5_API37.0'
    assert adb('shell','id','-u').strip()==b'0'
    raw=ET.fromstring(adb('shell','cat',PREFS+'/FlutterSharedPreferences.xml'))
    profile=raw.find("string[@name='flutter.USER_PROFILE']")
    assert profile is not None and not json.loads(profile.text).get('id'), 'Anonymous QA profile only'
    assert ORIGINAL not in adb('shell','cat','/proc/mounts').decode()
    adb('shell','appwidget','grantbind','--package',HOST,'--user','0')
    bound=True
    adb('shell','am','start','-W','-S','-n',ACTIVITY,'--ez','hostRelease','true')
    deadline=time.monotonic()+90
    while time.monotonic()<deadline:
        before=snapshot()
        if len(widget_ids())==2 and before.get('weeklyStreak')==12:break
        time.sleep(1)
    else:raise AssertionError('Need the existing 12-week synthetic QA fixture')
    mode=adb('shell','stat','-c','%a',PREFS).decode().strip()
    owner=adb('shell','stat','-c','%u:%g',PREFS).decode().strip()
    context=adb('shell','ls','-Zd',PREFS).decode().split()[0]
    assert re.fullmatch(r'\d+:\d+',owner) and context.startswith('u:object_r:app_data_file:')
    adb('shell','am','force-stop',PACKAGE)
    adb('shell','test','!','-e',ORIGINAL)
    adb('shell','mkdir','-p',ORIGINAL)
    # A regular copy avoids shared-mount propagation changing a bind alias too.
    adb('shell','cp','-a',PREFS+'/.',ORIGINAL+'/')
    try:
        adb('shell','mount','-t','tmpfs','-o','size=1048576','tmpfs',PREFS)
        mounted=True
        adb('shell','cp','-a',ORIGINAL+'/.',PREFS+'/')
        adb('shell','chown',owner,PREFS)
        adb('shell','chmod',mode,PREFS)
        adb('shell','chcon','-R',context,PREFS)
        # Root writes only within the bounded mount; a kernel ENOSPC is required.
        fill=subprocess.run([ADB,'-s',SERIAL,'shell','dd','if=/dev/zero','of='+PREFS+'/.qa-fill','bs=4096','count=512'],capture_output=True,timeout=30)
        error=(fill.stdout+fill.stderr).decode(errors='replace')
        assert fill.returncode!=0 and 'No space left on device' in error,error
        result['boundedFilesystemFull']=True
        since=adb('shell','date','+%s').decode().strip()+'.000'
        refresh()
        deadline=time.monotonic()+100
        while time.monotonic()<deadline:
            logs=package_logs(since)
            if 'Worker result RETRY' in logs:break
            time.sleep(1)
        else:raise AssertionError('No worker RETRY during real ENOSPC: '+logs[-1200:])
        info=adb('shell','dumpsys','package',PACKAGE).decode()
        uid=re.search(r'(?:userId|appId)=(\d+)',info)[1]
        io=adb('logcat','-d','--uid='+uid,'-T',since,'-s','SharedPreferencesImpl:W','System.err:W','flutter:I','*:S').decode(errors='replace')
        assert 'ENOSPC' in io or 'No space left on device' in io, 'App must encounter ENOSPC, not just the filler'
        result['appEnospcObserved']=True
        result['workerRetryObserved']=True
    finally:
        adb('shell','am','force-stop',PACKAGE)
        if mounted:
            adb('shell','umount',PREFS)
            mounted=False
        adb('shell','rm','-rf',ORIGINAL)
    assert snapshot().get('revision')==before.get('revision')
    result['persistedSnapshotPreserved']=True
    refresh()
    deadline=time.monotonic()+120
    while time.monotonic()<deadline:
        after=snapshot()
        if after.get('revision',0)>before.get('revision',0) and after.get('weeklyStreak')==12:break
        time.sleep(1)
    else:raise AssertionError('No recovery after unmounting the full QA filesystem')
    result.update(recovered=True,completed=True,streak=12)
finally:
    if mounted:
        adb('shell','am','force-stop',PACKAGE)
        adb('shell','umount',PREFS)
    assert ORIGINAL not in adb('shell','cat','/proc/mounts').decode()
    adb('shell','rm','-rf',ORIGINAL)
    if bound:
        adb('shell','am','start','-W','-S','-n',ACTIVITY,'--ez','hostRelease','true','--ez','deleteHost','true')
        adb('shell','appwidget','revokebind','--package',HOST,'--user','0')
    adb('unroot')
    adb('wait-for-device')
    result['rootRestored']=adb('shell','id','-u').strip()==b'2000'
    result['mountsRemoved']=ORIGINAL not in adb('shell','cat','/proc/mounts').decode()
    save('storage-pressure',result)
assert result['rootRestored'] and result['mountsRemoved']
