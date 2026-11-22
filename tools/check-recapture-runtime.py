#!/usr/bin/env python3
"""Local synthetic-window integration check; requires a debug build and Accessibility access.

Run ./build.sh --debug first. No applications are installed, no normal preferences are
changed. The display test is covered by an opaque synthetic window; no existing desktop content is recorded. The capture fixture is local to build/.
"""
import subprocess,os,time,json
from pathlib import Path
import plistlib,re
os.chdir(Path(__file__).resolve().parent.parent)
bundle=Path('build/RecaptureProbe.app');binary=bundle/'Contents/MacOS/recapture-probe'
binary.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['swiftc','tools/recapture_probe.swift','-o',str(binary)],check=True)
(bundle/'Contents/Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':'com.l2fprod.freeshots.capturefixture','CFBundleName':'RecaptureProbe','CFBundleExecutable':'recapture-probe','CFBundlePackageType':'APPL','NSPrincipalClass':'NSApplication','NSHighResolutionCapable':True,'LSMinimumSystemVersion':'26.0'}))
identities=subprocess.check_output(['security','find-identity','-v','-p','codesigning'],text=True)
identity=next(re.finditer(r'\b([0-9A-F]{40})\b',identities)).group(1)
subprocess.run(['codesign','--force','--sign',identity,str(bundle)],check=True)
Path('build/review/recapture-runtime').mkdir(parents=True,exist_ok=True)
out=Path('build/review/recapture-runtime').resolve();meta=out/'metadata.json';report=out/'captures.json'
meta.unlink(missing_ok=True);report.unlink(missing_ok=True)
(out/'apply-change').unlink(missing_ok=True);(out/'changed').unlink(missing_ok=True)
(out/'apply-fullscreen').unlink(missing_ok=True);(out/'fullscreen').unlink(missing_ok=True)
logs=[(out/'probe.log').open('w'),(out/'app.log').open('w')]
probe=subprocess.Popen(['open','-n','-W',str(Path('build/RecaptureProbe.app').resolve()),'--args','--test-window','--hold','--output',str(out)],stdout=logs[0],stderr=logs[0]);app=None;data={}
try:
 deadline=time.monotonic()+6
 while not meta.exists() and time.monotonic()<deadline and probe.poll() is None:time.sleep(.1)
 assert meta.exists(),'Probe metadata unavailable'
 data=json.loads(meta.read_text());print('probe identity', data.get('bundleID'),data.get('hasLaunchIdentity'),flush=True);start=time.monotonic()
 env=os.environ.copy();env.update(FREESHOTS_PREVIEW_EDITOR='1',FREESHOTS_PREVIEW_PAGE='recapture-ready',FREESHOTS_PREVIEW_REGISTER_HOTKEYS='1',FREESHOTS_PREVIEW_WINDOW_ID=str(data['windowID']),FREESHOTS_PREVIEW_WINDOW_PID=str(data['pid']),FREESHOTS_PREVIEW_AREA=','.join(map(str,data['area'])),FREESHOTS_PREVIEW_CAPTURE_REPORT=str(report))
 app=subprocess.Popen([str(Path('build/Freeshots.app/Contents/MacOS/Freeshots').resolve())],env=env,stdout=logs[1],stderr=logs[1])
 deadline=time.monotonic()+10
 while not report.exists() and time.monotonic()<deadline and app.poll() is None:time.sleep(.1)
 assert report.exists(),'Review app did not establish recapture targets'
 assert not json.loads(Path(str(report)+'.shortcuts.json').read_text()),'Test shortcuts conflict with an existing app; nothing was captured'
 def capture(code,count,selection=None):
  r=subprocess.run(['swift','tools/review-ui.swift',str(data['pid']),'global',str(code),f"{data['area'][0]+data['area'][2]/2},{data['area'][1]+data['area'][3]/2}"],capture_output=True,text=True,timeout=5)
  assert r.returncode==0,r.stdout+r.stderr
  if selection:
   label='Select a window' if selection=='window' else 'Select an area'
   deadline=time.monotonic()+6
   while time.monotonic()<deadline:
    check=subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'exists',label],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=5)
    if check.returncode==0:break
   assert check.returncode==0,'Selector did not appear'
   if selection=='window':
    x,y,w,h=data['area']
    subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'move',f'{x+w/2},{y+h/2}'],check=True)
    subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'expect','Select a window','Freeshots Synthetic Capture Probe'],check=True)
   if selection=='area':
    subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'drag',','.join(map(str,data['area']))],check=True)
   if selection=='area-adjustable':
    subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'drag',','.join(map(str,data['area'])),'shift'],check=True)
    subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'exists','Select an area'],check=True)
    assert len(json.loads(report.read_text()))==count-1,'Shift-drag captured before confirmation'
    x,y,w,h=data['area']
    subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'drag',f'{x+w},{y+h/2},10,0'],check=True)
    assert len(json.loads(report.read_text()))==count-1,'Resizing without Shift captured before confirmation'
   if selection in ('window','area-adjustable'):
    subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'key','36'],check=True)
  deadline=time.monotonic()+5
  while time.monotonic()<deadline:
   values=json.loads(report.read_text()) if report.exists() else []
   if len(values)>=count:return values
   time.sleep(.1)
  tree=subprocess.run(['swift','tools/review-ui.swift',str(app.pid),'dump'],capture_output=True,text=True,timeout=5).stdout
  (out/'failure-ui.txt').write_text(tree)
  print(tree[:2500])
  raise RuntimeError(f'No capture #{count}; logs retained locally')
 capture(19,1,'window');capture(18,2,'area');capture(23,3);capture(21,4)
 (out/'apply-change').touch()
 deadline=time.monotonic()+5
 while not (out/'changed').exists() and time.monotonic()<deadline:time.sleep(.1)
 assert (out/'changed').exists(),'Fixture did not change'
 capture(23,5);capture(21,6)
 (out/'apply-fullscreen').touch()
 deadline=time.monotonic()+5
 while not (out/'fullscreen').exists() and time.monotonic()<deadline:time.sleep(.1)
 assert (out/'fullscreen').exists(),'Synthetic display cover unavailable; no display capture attempted'
 capture(22,7)
 capture(18,8,'area-adjustable')
 after=capture(21,9)
 print(json.dumps(after,indent=2))
 assert [x['action'] for x in after]==['captureWindow','captureArea','recaptureWindow','recaptureArea','recaptureWindow','recaptureArea','recaptureScreen','captureArea','recaptureArea']
 assert after[0]['width']==800 and after[4]['width']==1000
 assert [(after[i]['width'],after[i]['height']) for i in (1,3,5)]==[(200,160),(200,160),(200,160)]
 assert after[0]['rgb'][2]>.5 and after[4]['rgb'][1]>.8
 assert after[1]['rgb'][2]>.5 and after[5]['rgb'][1]>.8
 assert [after[6]['width'],after[6]['height']]==data['screenPixels']
 assert after[6]['rgb'][1]>.8
 assert [(after[i]['width'],after[i]['height']) for i in (7,8)]==[(220,160),(220,160)]
 print('PASS drag-release capture; Shift-drag, resize without Shift, Return and adjusted-area recapture; real global keys; fresh changed pixels; independent targets; native full-screen capture of synthetic cover; one capture per key')
finally:
 if app is not None:
  app.terminate()
  try:app.wait(timeout=3)
  except subprocess.TimeoutExpired:app.kill();app.wait()
 if data.get('pid'):
  try:os.kill(data['pid'],15)
  except ProcessLookupError:pass
 probe.terminate()
 try:probe.wait(timeout=3)
 except subprocess.TimeoutExpired:probe.kill();probe.wait()
 for log in logs:log.close()
