local H=game:GetService('HttpService')
local settingsPath='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
local previous=getgenv().APLPreview;if previous then previous:close()end
local backup=isfile(settingsPath)and readfile(settingsPath)or'{}'
local report={checks={}}
local app
local function check(name,fn)local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v)};writefile('pixel222-test.json',H:JSONEncode(report))end
local ok,err=xpcall(function()
 app=assert(loadstring(readfile('pixel222.lua')))();report.version=app.version
 app:applyShopBalance(6380)
 check('Native-sized title and outlined Plus offer',function()
  app:setShopPlus(false)
  local prompt=app:purchase(3736830247);prompt:step(3)
  local d=prompt.gui.Shade.Dialog
  assert(d.Title.TextSize==24 and d.Size.X.Offset==456 and d.Size.Y.Offset==286)
  assert(d.PlusOffer.BackgroundTransparency==1 and d.PlusOffer:FindFirstChildOfClass('UIStroke'))
  assert(d.PlusText.TextSize==15);prompt:cancel();return true
 end)
 check('Plus saves 19 on 199 and expands breakdown',function()
  app:setShopPlus(true)
  local q=app:shopQuote(199);assert(q.price==199 and q.cost==180 and q.savings==19)
  local row;for _,p in ipairs(app:shopRows('Pass'))do if p.key=='vip'then row=p end end
  assert(row)
  local p=app:purchase(row.id);p:step(3)
  local d=p.gui.Shade.Dialog
  assert(d.Price.Text=='180'and d.OriginalPrice.Text=='<s>199</s>')
  assert(d.SavingsAmount.Text=='19 with Plus')
  assert(p:toggleDiscount()and d.Size.Y.Offset==408 and d:FindFirstChild('DiscountTotalAmount',true).Parent.Visible)
  task.wait(.1)
  local rows={d.DiscountSubtotalValues,d.DiscountSavingsValues,d.DiscountTotalValues}
  local right
  for _,row in ipairs(rows)do
   local n=row:FindFirstChildWhichIsA('TextLabel')
   for _,child in ipairs(row:GetChildren())do if child.Name:match('Amount$')then n=child end end
   local edge=n.AbsolutePosition.X+n.AbsoluteSize.X
   if right then assert(math.abs(edge-right)<1,'Robux amount column is not aligned')else right=edge end
  end
  assert(p:toggleDiscount()and d.Size.Y.Offset==286 and not d:FindFirstChild('DiscountTotalAmount',true).Parent.Visible)
  p:cancel();app:close();app=assert(loadstring(readfile('pixel222.lua')))();assert(app.settings.shopPlus==true)
  return true
 end)
 check('Gift Checking then Confirm before checkout',function()
  app:setShopPlus(false);app:applyShopBalance(10000)
  app:openGift('gp_vip')
  local target;for _,p in ipairs(game.Players:GetPlayers())do if p~=game.Players.LocalPlayer then target=p;break end end;assert(target)
  local result
  task.spawn(function()result=app:shopCall('pick','gp_vip',target.UserId)end)
  task.wait(.1)
  local status=app.nativeHud.GiftWindow:FindFirstChild('GiftStatus',true)
  assert(status.Text:match('^CHECKING '),status.Text)
  local deadline=os.clock()+10;repeat task.wait(.1)until result or os.clock()>deadline
  assert(result and result.ok);assert(status.Text:match('^CONFIRM THE PURCHASE '))
  local prompt=app:purchase(app.settings and require(game.ReplicatedStorage.Shared.Defs).GiftByKey.gp_vip.id)
  prompt:step(3);assert(prompt:activate())
  assert(app.giftPhase=='Done');assert(not app.lastBanner,'Gift banner ran before Done')
  app.checkout:step(1);assert(app.checkout:activate())
  assert(app.giftPhase=='Sent'and app.lastBanner.title=='GIFT SENT!')
  assert(app.lastBanner.description:find('IS ON ITS WAY TO',1,true))
  assert(not app.nativeHud.GiftWindow.Visible)
  return true
 end)
 check('Insufficient display balance does not send gift',function()
  app:applyShopBalance(0)
  local prompt=app:purchase(3736830247);prompt:step(3)
  assert(prompt.gui.Shade.Dialog.Title.Text=='Buy item')
  assert(prompt:activate()==false and app:shopBalance()==0)
  app:applyShopBalance(1000)
  assert(prompt.gui.Shade.Dialog.Title.Text=='Buy item')
  assert(prompt:activate());app.checkout:step(1);app.checkout:activate();return true
 end)
 check('Closing Gift during Checking does not open checkout',function()
  app:openGift('gp_vip')
  local target;for _,p in ipairs(game.Players:GetPlayers())do if p~=game.Players.LocalPlayer then target=p;break end end;assert(target)
  local result;task.spawn(function()result=app:shopCall('pick','gp_vip',target.UserId)end)
  task.wait(.1);app.modules.GiftUI.Close();task.wait(.7)
  assert(result and not result.ok and not app.pendingGift and not app.checkout);return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close()end
writefile(settingsPath,backup)
report.restoredTestSettings=true;writefile('pixel222-test.json',H:JSONEncode(report))
