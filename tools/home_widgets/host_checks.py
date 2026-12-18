"""Real provider resize, multiple instances and delete/re-add using a debug-only OS host."""
from qa import *

avd=guard()
assert avd.startswith('Plato_P5_API')
host_package='vn.zenithas.plato.widgetdev'
host_activity=host_package+'/vn.zenithas.plato.widgets.WidgetDebugActivity'
sdk=int(adb('shell','getprop','ro.build.version.sdk').decode())
old_font=adb('shell','settings','get','system','font_scale').decode().strip()
results=[]


def show(width=172,square=224,compact=104,pairs=1,multi=False,delete=False):
    adb('shell','am','start','-S','-n',host_activity,'--ez','hostRelease','true',
        '--ei','hostWidth',str(width),'--ei','hostSquareHeight',str(square),
        '--ei','hostCompactHeight',str(compact),'--ei','hostPairs',str(pairs),
        '--ez','multiSize',str(multi).lower(),'--ez','deleteHost',str(delete).lower())
    expected=0 if delete else pairs*2
    deadline=time.monotonic()+60
    while time.monotonic()<deadline:
        if len(widget_ids())==expected: break
        time.sleep(.5)
    else: raise AssertionError(('Host did not finish binding',expected,widget_ids()))
    time.sleep(2)


def check(label,width,square,compact):
    density_dump=adb('shell','wm','density').decode()
    density=int(re.findall(r'density:\s*(\d+)',density_dump)[-1])/160
    state=capture(label)
    roots=[n for n in state.iter('node') if widget_node(n,'plato_widget_root')]
    quick=[n for n in state.iter('node') if widget_node(n,'plato_widget_quick_hit')]
    assert len(roots)==2 and len(quick)==1,(len(roots),len(quick))
    bounds=[list(map(int,re.findall(r'\d+',n.get('bounds')))) for n in roots]
    assert all(abs((b[2]-b[0])/density-width)<=1 for b in bounds),bounds
    assert sorted(round((b[3]-b[1])/density) for b in bounds)==sorted([square,compact]),bounds
    hit=list(map(int,re.findall(r'\d+',quick[0].get('bounds'))))
    assert (hit[3]-hit[1])/density>=48-.1,hit
    assert all('12' in n.get('content-desc','') for n in roots)
    return {'label':label,'sdk':sdk,'boundsPx':bounds,'density':density,'quickHitHeightDp':(hit[3]-hit[1])/density,'pass':True}


try:
    for label,width,square,compact,font in [('minimum-font2',130,110,50,2),('wide',304,233,108,1),('maximum-font2',360,300,160,2)]:
        adb('shell','settings','put','system','font_scale',str(font))
        show(width,square,compact)
        results.append(check(f'api{sdk}-release-{label}',width,square,compact))
    adb('shell','settings','put','system','font_scale','1')
    show(pairs=4,multi=sdk>=31)
    ids=widget_ids()
    assert len(ids)==8,ids
    results.append({'label':'eight-real-widget-instances','sdk':sdk,'ids':ids,'responsiveSizeMap':sdk>=31,'pass':True})
    capture(f'api{sdk}-eight-instances')
    # Sample PSS during repeated real provider resize; this is an observed maximum,
    # not a kernel peak-PSS metric or a promise for every OEM.
    pss=[]
    for trial in range(6):
        show(width=130 if trial%2 else 360,square=110 if trial%2 else 300,
             compact=50 if trial%2 else 160,pairs=4,multi=sdk>=31)
        assert len(widget_ids())==8
        sample={'trial':trial+1}
        for package in (PACKAGE,host_package):
            dump=adb('shell','dumpsys','meminfo','-s',package).decode(errors='replace')
            value=re.search(r'TOTAL PSS:\s*(\d+)',dump) or re.search(r'(?m)^\s*TOTAL\s+(\d+)',dump)
            assert value, 'Missing PSS for '+package
            sample[package]=int(value[1])
        pss.append(sample)
    save(f'api{sdk}-pss-resize-stress',{'samples':pss,'eightInstances':True,
        'maxObservedProviderPssKiB':max(s[PACKAGE]for s in pss),
        'maxObservedHostPssKiB':max(s[host_package]for s in pss),'completed':True})
    jobs=adb('shell','dumpsys','jobscheduler',PACKAGE).decode(errors='replace')
    (HERE/f'api{sdk}-jobs-eight-widgets.txt').write_text(jobs,encoding='utf-8')
    show(delete=True)
    time.sleep(3)
    assert widget_ids()==[]
    after=adb('shell','dumpsys','jobscheduler',PACKAGE).decode(errors='replace')
    (HERE/f'api{sdk}-jobs-no-widgets.txt').write_text(after,encoding='utf-8')
    results.append({'label':'delete-last-widget','sdk':sdk,'ids':[],'pass':True})
    show()
    new_ids=widget_ids()
    assert len(new_ids)==2 and not set(ids)&set(new_ids),(ids,new_ids)
    results.append(check(f'api{sdk}-release-readded',172,224,104))
    results.append({'label':'re-added-new-owned-ids','sdk':sdk,'ids':new_ids,'pass':True})
    save(f'api{sdk}-host-checks',results)
finally:
    adb('shell','settings','put','system','font_scale',old_font if old_font!='null' else '1')
