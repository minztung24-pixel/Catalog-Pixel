local env=getgenv();assert(not env.CatalogPixelFullTesting);env.CatalogPixelFullTesting=true
local H=game:GetService('HttpService');local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
local saved=H:JSONDecode(readfile(path))
if env.APLPreview then env.APLPreview.settings.showTeamGearCards=saved.showTeamGearCards;env.APLPreview:close()end
local original=readfile(path);local second=isfile(path..'.backup')and readfile(path..'.backup')
writefile(path..'.pre236-backup',original)
writefile(path..'.pre236-backup-meta',H:JSONEncode({hasBackup=second~=false and second~=nil,backup=second}))
local report={started=true}
writefile('pixel236-master.json',H:JSONEncode(report))
local ok,err=xpcall(function()
 for _,file in ipairs({'pixel236-test.luau','pixel236-suite.luau','pixel236-gear-test.luau'})do assert(loadstring(readfile(file),file))()end
end,debug.traceback)
if env.APLPreview then env.APLPreview:close()end
writefile(path,original);if second then writefile(path..'.backup',second)elseif isfile(path..'.backup')then delfile(path..'.backup')end
local data=require(R.Client.PlayerData).Get()
for _,refs in pairs(debug.getupvalues(require(R.Client.UI).SetHUD))do if type(refs)=='table'and refs.wave and refs.best then
 for _,key in ipairs({'gems','paidGems'})do if refs[key]then refs[key].Text=require(R.Client.UIKit).fmt((saved.hud or{})[key]or data[key]or 0)end end
 break
end end
report.ok=ok;report.error=err;report.restoredTestSettings=readfile(path)==original
report.restoredBackup=second and readfile(path..'.backup')==second or not second and not isfile(path..'.backup')
env.CatalogPixelFullTesting=nil;writefile('pixel236-master.json',H:JSONEncode(report))
