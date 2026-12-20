from pathlib import Path
import datetime,hashlib,json
root=Path(__file__).resolve().parents[1]
runtime=Path('C:/Users/Windows/AppData/Local/Potassium/workspace')
report=json.loads((runtime/'pixel2312-regression.json').read_text(encoding='utf-8'))
assert report['ok'] and report['finished'] and not report['runtimeErrors']
assert report['settingsUnchanged'] and all(v['ok'] for v in report['checks'].values())
source=(root/'client.lua').read_bytes();assert source==(runtime/'pixel2312.lua').read_bytes()
assert report['clientBytes']==len(source)
validation={
 'version':'2.3.12','placeVersion':report['placeVersion'],
 'validatedAt':datetime.datetime.now(datetime.timezone.utc).isoformat(),
 'clientSha256':hashlib.sha256(source).hexdigest(),'clientBytes':len(source),
 'checks':report['checks'],'catalogs':report['catalogs'],
 'settingsWritesIsolated':True,'userSettingsUnchanged':True,'runtimeErrors':[],
 'visualChecks':['Unit/Gear toggles and Equip/Spawn controls viewed in Mini','Shop opens with no speed overlay covering it','Physical minus click shrinks Mini from 100% to 90%','Trade Open Heroes button viewed'],
 'limitations':['All changes remain local previews; no real purchase, gift, trade or server entitlement is submitted.',
 'Gear HP/ATK and bonus changes are local display previews using native Meta formulas. Battle/server HP and damage remain unchanged.',
 '3x affects the local presentation clock, not server simulation or rewards.',
 'Persistence was checked by reloading the script with isolated settings; no game reconnect was forced.']}
(root/'validation-2.3.12.json').write_text(json.dumps(validation,indent=2)+'\n',encoding='utf-8')
paths=['client.lua','build.py','README.md','validation-2.3.12.json','research/Regression2312.client.luau','research/Release2312.py']
paths += [p.relative_to(root).as_posix() for p in sorted((root/'src').iterdir()) if p.is_file()]
entries=[];blobs={}
for path in paths:
 content=(root/path).read_text(encoding='utf-8-sig');raw=content.encode('utf-8')
 blobs[path]=hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest()
 entries.append({'path':path,'mode':'100644','type':'blob','content':content})
encoded=json.dumps({'entries':entries,'blobs':blobs,'validation':validation})
(root/'research/release2312-pack.json').write_text(encoded,encoding='utf-8')
for i,start in enumerate(range(0,len(encoded),40000)):
 (root/f'research/release2312-part-{i}.json').write_text(encoded[start:start+40000],encoding='utf-8')
print(json.dumps({'checks':len(report['checks']),'clientBytes':len(source),'files':len(entries),'parts':(len(encoded)+39999)//40000}))
