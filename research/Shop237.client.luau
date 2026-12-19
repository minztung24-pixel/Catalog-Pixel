local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local P=game.Players
local Pets=require(R.Shared.Pets)
local Defs=require(R.Shared.Defs)
local Meta=require(R.Shared.Meta)
local path='CatalogPixel-v2-'..P.LocalPlayer.UserId..'.json'
local old=getgenv().APLPreview;if old then old:close()end
local backup=isfile(path)and readfile(path)or nil
local report={checks={}}
local app
local function flush()writefile('pixel237-shop-test.json',H:JSONEncode(report))end
local function check(name,fn)local before=app.dead;local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v),deadBefore=before,deadAfter=app.dead};flush()end
local function fire(b)
 assert(b and b.Interactable~=false,'Missing or disabled button')
 local n=0;for _,c in ipairs(getconnections(b.Activated))do if c.Function then c.Function();n+=1 end end;assert(n>0)
end
local function product(key)for _,r in ipairs(app:shopRows())do if r.key==key then return r end end;error('Missing product '..key)end
local function done()
 local p=app.checkout;p:step(3);assert(p:activate());assert(app.checkout.gui:GetAttribute('Phase')=='Completed')
 app.checkout:step(1);app.checkout:activate()
end
local function count(t)local n=0;for _ in pairs(t)do n+=1 end;return n end
local ok,err=xpcall(function()
 app=assert(loadstring(readfile('pixel237.lua')))();report.version=app.version
 local close=app.close;app.close=function(self,...)report.closeTrace=debug.traceback();return close(self,...)end
 local realPasses=Defs.HasPass(require(R.Client.PlayerData).Get(),'bag')
 local baseGear=Meta.GearCap;local basePet=Pets.BagCap
 check('Storage upgrades use native capacities and do not stack',function()
  app:setStorageUpgrade('Gear',true);app:setStorageUpgrade('Pet',true)
  for _=1,3 do app:setStorageUpgrade('Gear',true);app:setStorageUpgrade('Pet',true)end
  assert(select(2,app:storageValue('Gear'))==baseGear+Meta.BagBonus)
  assert(select(2,app:storageValue('Pet'))==basePet+Pets.BagBonus)
  assert(Defs.HasPass(require(R.Client.PlayerData).Get(),'bag')==realPasses,'Real pass modified')
  return true
 end)
 check('Pins clamp against upgraded capacity; native windows agree',function()
  app:setStoragePin('Gear',true,99999);app:setStoragePin('Pet',true,99999)
  local gear,cap=app:storageValue('Gear');assert(gear==cap and cap==350)
  local pet,pcap=app:storageValue('Pet');assert(pet==pcap and pcap==200)
  app.openNative('Gear');task.wait(.2)
  local text=false;for _,n in ipairs(app.nativeHud.Gear:GetDescendants())do if n:IsA('TextLabel')and n.Text:find('BAG 350 / 350',1,true)then text=true;assert(n.Text:find('FULL!',1,true))end end;assert(text)
  app.openNative('Pet');task.wait(.2)
  local bar=assert(app.nativeHud.Pets:FindFirstChild('PetBar',true));assert(bar.Text:find('200 / 200',1,true))
  app:setStoragePin('Gear',false);app:setStoragePin('Pet',false);return true
 end)
 check('Shop controls work in both layouts and expose both upgrades',function()
  for _,mode in ipairs({'Mini','Full'})do
   app:setLayout(mode);app.navigate('Shop')
   local toggle=app.gui.Window.Page.ShopToolsToggle
   if toggle.Text=='Bot / Storage'then fire(toggle)end
   local tools=app.gui.Window.Page.ShopTools
   assert(tools.ShopBotUsername and tools.ShopBotJoin and tools.ShopBotRemove)
   assert(tools.UseStorage_Gear and tools.UseStorage_Pet)
   assert(tools.AbsoluteSize.Y>180)
  end
  return true
 end)
 check('Bot appears once in native Gift with username and avatar',function()
  app:spawnBot('ripcookie670');app.bot.avatarId=1
  local row=product('bag');app:openGift(row.gift.key)
  local list=app.nativeHud.GiftWindow:FindFirstChild('GiftList',true)
  local giftRow=assert(list:FindFirstChild('GiftRow_-100'))
  assert(giftRow:FindFirstChild('GiftTo_-100',true))
  assert(giftRow.Avatar.Image~='' and not giftRow.Avatar.Image:find('id=-100',1,true))
  local found=false;for _,n in ipairs(giftRow:GetDescendants())do if n:IsA('TextLabel')and n.Text=='@RIPCOOKIE670'then found=true end end;assert(found)
  local n=0;for _,p in ipairs(app:giftRecipients())do if p.UserId==-100 then n+=1 end end;assert(n==1)
  assert(app.friendPercent>=5);return true
 end)
 check('Native Gift button reaches Checking then local checkout and Sent',function()
  app:applyShopBalance(100000);app:setShopPlus(false)
  local row=product('bag');app:openGift(row.gift.key)
  local btn=app.nativeHud.GiftWindow:FindFirstChild('GiftTo_-100',true)
  fire(btn);task.wait(.05);assert(app.giftPhase=='Checking')
  for _=1,35 do if app.checkout then break end;task.wait(.1)end
  assert(app.checkout and app.checkoutGiftTarget==-100)
  done();assert(app.giftPhase=='Sent'and app.lastPurchase.gift.target==-100)
  return true
 end)
 check('Removing bot refreshes open Gift and cancels pending checkout',function()
  local row=product('bag');app:openGift(row.gift.key)
  local result=app:shopCall('pick',row.gift.key,-100);assert(result.ok,result.msg);app:purchase(row.gift.id)
  app:removeBot();task.wait(.1)
  assert(not app.bot and not app.friendChip and not app.checkout)
  assert(not app.nativeHud.GiftWindow:FindFirstChild('GiftRow_-100',true))
  assert(not app:shopCall('pick',row.gift.key,-100).ok)
  return true
 end)
 check('Removing during Checking cannot open a stale gift',function()
  app:spawnBot('ripcookie670');local row=product('petbag');app:openGift(row.gift.key)
  local result;task.spawn(function()result=app:shopCall('pick',row.gift.key,-100)end)
  task.wait(.05);app:removeBot();task.wait(.8)
  assert(result and not result.ok and not app.pendingGift)
  return true
 end)
 check('Rejoining replaces the shared bot rather than stacking +5%',function()
  app:spawnBot('ripcookie670');local percent=app.friendPercent
  app:spawnBot('ripcookie670');assert(app.friendPercent==percent)
  local n=0;for _,p in ipairs(app:giftRecipients())do if p.UserId==-100 then n+=1 end end;assert(n==1)
  app:removeBot();assert(count(app:giftRecipients())==#P:GetPlayers());return true
 end)
 check('Applied gems synchronize HUD and native Shop',function()
  app:applyHUD('paidGems',10000);app:applyHUD('gems',123756)
  assert(app.data().paidGems==10000 and app.data().gems==123756)
  app:openShop('gems');task.wait(.2)
  local found=false;for _,n in ipairs(app.nativeHud.Shop:GetDescendants())do if n:IsA('TextLabel')and n.Text=='10,000'then found=true end end;assert(found,'Paid Gems header differs')
  app.syncData();assert(app.data().paidGems==10000 and app.data().gems==123756);return true
 end)
 check('Gem purchase grants first bonus once, then base amount; cancel grants nothing',function()
  local row=app:shopRows('Gem')[1];local key=tostring(row.id)
  app.data().packs=app.data().packs or{};app.data().packs[key]=0;app.save()
  app:applyShopBalance(100000);local before=app.data().paidGems
  app:purchase(row.id);done()
  assert(app.data().paidGems==before+row.def.gems*Defs.FirstPackBonus)
  assert(app.data().packs[key]==1 and app.settings.hud.paidGems==app.data().paidGems)
  app:purchase(row.id);done();assert(app.data().paidGems==before+row.def.gems*(Defs.FirstPackBonus+1))
  local held=app.data().paidGems;app:purchase(row.id):cancel();assert(app.data().paidGems==held)
  return true
 end)
 check('Buying own storage activates it while gifting does not grant to sender',function()
  app:setStorageUpgrade('Gear',false)
  local row=product('bag');app:purchase(row.id);done();assert(select(2,app:storageValue('Gear'))==350)
  app:setStorageUpgrade('Pet',false);local before=select(2,app:storageValue('Pet'))
  app:spawnBot('ripcookie670');row=product('petbag');app:openGift(row.gift.key)
  assert(app:shopCall('pick',row.gift.key,-100).ok);app:purchase(row.gift.id);done()
  assert(select(2,app:storageValue('Pet'))==before)
  app:removeBot();return true
 end)
 check('Every item icon renders, including Crest',function()
  for key in pairs(app.itemDefinitions)do local root=Instance.new('Frame');root.Parent=app.gui;app.catalogIcon(root,'Item',key,48,UDim2.new());root:Destroy()end
  assert(#app.errors==0,table.concat(app.errors,'; '));return true
 end)
 check('Upgrades currencies and first purchase record survive reload',function()
  app:setStorageUpgrade('Gear',true);app:setStorageUpgrade('Pet',true)
  local paid,gems=app.data().paidGems,app.data().gems;local pack=app:shopRows('Gem')[1].id
  local bought=app.data().packs[tostring(pack)]
  app:close();app=assert(loadstring(readfile('pixel237.lua')))()
  assert(app.data().paidGems==paid and app.data().gems==gems and app.data().packs[tostring(pack)]==bought)
  assert(select(2,app:storageValue('Gear'))==350 and select(2,app:storageValue('Pet'))==200)
  return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close();for _,c in ipairs(app.connections)do assert(not c.Connected)end end
if backup then writefile(path,backup)else delfile(path)end
report.restoredTestSettings=true;flush()
