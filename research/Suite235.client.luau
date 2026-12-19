local env=getgenv();assert(not env.CatalogPixelTesting,'A Catalog test is already running');env.CatalogPixelTesting=true
local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
if env.APLPreview then env.APLPreview:close()end
local original=readfile(path)
local originalBackup=isfile(path..'.backup')and readfile(path..'.backup')or nil
writefile(path..'.pre235-regression-backup',original)
local report={started=true}
local ok,err=xpcall(function()
 for _,file in ipairs({'pixel235-prior-test.luau','pixel235-regression-test.luau','pixel235-shop-test.luau'})do
  assert(loadstring(readfile(file),file))()
 end
end,debug.traceback)
if env.APLPreview then env.APLPreview:close()end
writefile(path,original)
if originalBackup then writefile(path..'.backup',originalBackup)elseif isfile(path..'.backup')then delfile(path..'.backup')end
local saved=H:JSONDecode(original)
local data=require(R.Client.PlayerData).Get()
local refs
for _,v in pairs(debug.getupvalues(require(R.Client.UI).SetHUD))do if type(v)=='table'and v.wave and v.best then refs=v;break end end
if refs then for _,key in ipairs({'gems','paidGems'})do
 local value=(saved.hud or{})[key]or data[key]or 0
 if refs[key]then refs[key].Text=require(R.Client.UIKit).fmt(value)end
end end
report.ok=ok;report.error=err;report.restoredTestSettings=readfile(path)==original
report.restoredBackup=originalBackup and readfile(path..'.backup')==originalBackup or not originalBackup and not isfile(path..'.backup')
env.CatalogPixelTesting=nil
writefile('pixel235-suite.json',H:JSONEncode(report))
