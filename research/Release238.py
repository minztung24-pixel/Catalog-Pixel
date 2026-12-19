from pathlib import Path
import datetime,hashlib,json
root=Path(__file__).resolve().parents[1]
runtime=Path('C:/Users/Windows/AppData/Local/Potassium/workspace')
report=json.loads((runtime/'pixel238-regression.json').read_text(encoding='utf-8'))
assert report['ok'] and not report['runtimeErrors'] and not report['errors']
assert report['restoredTestSettings'] and report['restoredBackup']
assert all(v['ok'] for v in report['checks'].values())
source=(root/'client.lua').read_bytes();assert source==(runtime/'pixel238.lua').read_bytes()
assert report['clientBytes']==len(source)
validation={
 'version':'2.3.8','placeVersion':report['placeVersion'],
 'validatedAt':datetime.datetime.now(datetime.timezone.utc).isoformat(),
 'clientSha256':hashlib.sha256(source).hexdigest(),'clientBytes':len(source),
 'checks':report['checks'],'catalogs':report['catalogs'],
 'restoredTestSettings':True,'restoredBackup':True,'errors':[],
 'limitations':['All changes are local previews. No real payment, gift or trade is submitted.',
 'The live menu session had no battle pet; replacement rendering used an isolated owned display fixture.',
 'No real reconnect or legacy pre-update game instance was forced during verification.']}
(root/'validation-2.3.8.json').write_text(json.dumps(validation,indent=2)+'\n',encoding='utf-8')
paths=['client.lua','build.py','README.md','validation-2.3.8.json','research/Regression238.client.luau','research/Release238.py']
paths += [p.relative_to(root).as_posix() for p in sorted((root/'src').iterdir()) if p.is_file()]
entries=[];blobs={}
for path in paths:
 content=(root/path).read_text(encoding='utf-8-sig');raw=content.encode('utf-8')
 blobs[path]=hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest()
 entries.append({'path':path,'mode':'100644','type':'blob','content':content})
encoded=json.dumps({'entries':entries,'blobs':blobs,'validation':validation})
(root/'research/release238-pack.json').write_text(encoded,encoding='utf-8')
for i,start in enumerate(range(0,len(encoded),40000)):
 (root/f'research/release238-part-{i}.json').write_text(encoded[start:start+40000],encoding='utf-8')
print(json.dumps({'checks':len(report['checks']),'clientBytes':len(source),'files':len(entries),'parts':(len(encoded)+39999)//40000}))
