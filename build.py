from pathlib import Path
root=Path(__file__).resolve().parent
parts=['Core','Toast','TradeBackup','Native','Integration','Prompt','Shop','Catalog','GearCards','GearStats','Dupe','Menu','Hud','PassViews','PlayersRoster','Finish']
source='\n'.join((root/'src'/f'{part}.luau').read_text(encoding='utf-8') for part in parts)
archive=root/'src/ToastTemplate.json'
value='[==['+archive.read_text(encoding='utf-8')+']==]' if archive.exists() else 'nil'
source=source.replace('-- NATIVE_TOAST_ARCHIVE','local archivedToast='+value)
trade=(root/'src/TradeLayout.json').read_text(encoding='utf-8')
source=source.replace('-- TRADE_LAYOUT_ARCHIVE','local archivedTradeLayout=[==['+trade+']==]')
source=source.replace('-- TRADE_RENDERER_BRIDGE',(root/'src/TradeBridge.luau').read_text(encoding='utf-8'))
header,body=source.split('\n',1)
source=header+'\nlocal function startCatalog()\n'+body+'''\nend
local ok,result=xpcall(startCatalog,debug.traceback)
if not ok then
 local failed=getgenv().APLPreview
 if failed and type(failed.abort)=='function'then failed:abort()end
 error('Catalog Pixel startup failed: '..tostring(result),0)
end
return result
'''
(root/'client.lua').write_text(source,encoding='utf-8',newline='\n')
print(f'Built client.lua: {len(source.encode())} bytes')
