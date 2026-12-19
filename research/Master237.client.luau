local env=getgenv();assert(not env.CatalogPixelFullTesting);env.CatalogPixelFullTesting=true
local H=game:GetService('HttpService');local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
if env.APLPreview then env.APLPreview:close()end
local original=readfile(path);local second=isfile(path..'.backup')and readfile(path..'.backup');local saved=H:JSONDecode(original)
writefile(path..'.pre237-master',original);writefile(path..'.pre237-master-meta',H:JSONEncode({backup=second}))
local report={started=true,results={}}
local function flush()writefile('pixel237-master.json',H:JSONEncode(report))end
flush()
local all=true
for _,test in ipairs({{'pixel237-test.luau','pixel237-test.json'},{'pixel237-heroes-test.luau','pixel237-heroes-test.json'},{'pixel237-prior-test.luau','pixel237-prior-test.json'},{'pixel237-regression-test.luau','pixel237-regression-regression.json'},{'pixel237-shop-test.luau','pixel237-shop-test.json'},{'pixel237-gear-test.luau','pixel237-gear-test.json'}})do
 local ok,err=xpcall(function()
  assert(loadstring(readfile(test[1]),test[1]))()
  local result=H:JSONDecode(readfile(test[2]));assert(result.ok,result.error)
  for name,check in pairs(result.checks)do assert(check.ok,name..': '..tostring(check.result))end
  assert(not result.errors or #result.errors==0,table.concat(result.errors,'; '))
 end,debug.traceback)
 report.results[test[1]]={ok=ok,error=err};if not ok then all=false end;flush()
end
if env.APLPreview then env.APLPreview:close()end
writefile(path,original);if second then writefile(path..'.backup',second)elseif isfile(path..'.backup')then delfile(path..'.backup')end
local real=require(R.Client.PlayerData).Get()
for _,refs in pairs(debug.getupvalues(require(R.Client.UI).SetHUD))do if type(refs)=='table'and refs.wave and refs.best then
 for _,key in ipairs({'gems','paidGems','power'})do if refs[key]then refs[key].Text=require(R.Client.UIKit).fmt((saved.hud or{})[key]or(key=='power'and require(R.Shared.Meta).TeamPower(real))or real[key]or 0)end end
 break
end end
report.ok=all;report.restoredTestSettings=readfile(path)==original;report.restoredBackup=second and readfile(path..'.backup')==second or not second and not isfile(path..'.backup')
env.CatalogPixelFullTesting=nil;env.CatalogPixelTesting=nil;flush()
