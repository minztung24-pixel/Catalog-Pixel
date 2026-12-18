local H=game:GetService('HttpService')
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
local prior=getgenv().APLPreview;if prior then prior:close()end
local backup=isfile(path)and readfile(path)or '{}'
local report={checks={}}
local app
local function check(name,fn)local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v)}end
local ok,err=xpcall(function()
 app=assert(loadstring(readfile('pixel221.lua')))()
 assert(app.version=='2.2.1');report.version=app.version
 check('Every Shop card has native icon',function()
  app.navigate('Shop')
  local list=app.gui.Window.Page.ShopProducts
  local count=0
  for _,n in ipairs(list:GetChildren())do if n:IsA('Frame')then local icon=n:FindFirstChild('ProductIcon');assert(icon and icon:IsA('ImageLabel')and icon.Image~='',n.Name);count+=1 end end
  assert(count==#app:shopRows());return count
 end)
 check('Shop has Robux Apply and Reset controls',function()
  local p=app.gui.Window.Page
  assert(p.RobuxInput and p.ApplyRobux and p.ResetRobux)
  app:applyShopBalance('12,345');assert(app:shopBalance()==12345)
  return true
 end)
 check('Buy and Gift use applied balance and deduct locally',function()
  local row=app:shopRows('Bundle')[1]
  local prompt=app:purchase(row.id);assert(prompt.gui.Shade.Dialog.Balance.Text=='12,345')
  prompt:cancel()
  local target
  for _,p in ipairs(game.Players:GetPlayers())do if p~=game.Players.LocalPlayer then target=p;break end end
  assert(target)
  app:shopCall('pick',row.gift.key,target.UserId)
  local gift=app:purchase(row.gift.id);assert(gift.gui.Shade.Dialog.Balance.Text=='12,345')
  local price=tonumber((gift.gui.Shade.Dialog.Price.Text:gsub(',','')));gift:step(3);gift:activate()
  assert(app:shopBalance()==12345-price)
  app.checkout:step(1);app.checkout:activate();return true
 end)
 check('Reset zero and applied balance persist across reload',function()
  app:resetShopBalance();assert(app:shopBalance()==0)
  app:applyShopBalance(9876);app:close();app=assert(loadstring(readfile('pixel221.lua')))()
  assert(app:shopBalance()==9876);app.navigate('Shop');assert(app.gui.Window.Page.RobuxInput.Text=='9876');return true
 end)
 check('Join always uses account handle',function()
  local bot=app:spawnBot('@ripcookie670');assert(bot.name=='ripcookie670')
  local label=assert(app.joinNotice:FindFirstChild('ToastTitle',true))
  assert(label.Text=='@ripcookie670 joined you')
  task.wait(1.5);assert(label.Text=='@ripcookie670 joined you')
  app:removeBot();return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close()end
writefile(path,backup)
report.restoredTestSettings=true
writefile('pixel221-test.json',H:JSONEncode(report))
