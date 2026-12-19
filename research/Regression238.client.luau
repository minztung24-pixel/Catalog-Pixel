local E=getgenv();assert(not E.CatalogPixelTesting);E.CatalogPixelTesting=true
E.CatalogPixelTestThread=coroutine.running()
local H=game:GetService('HttpService');local R=game.ReplicatedStorage;local P=game.Players.LocalPlayer
local Pets=require(R.Shared.Pets);local Defs=require(R.Shared.Defs);local Equip=require(R.Shared.Equip)
local path='CatalogPixel-v2-'..P.UserId..'.json'
if E.APLPreview then
 E.APLPreview.settings.partner=H:JSONDecode(readfile('pixel238-settings-before.json')).partner
 E.APLPreview:close()
end
local original=readfile(path);local backup=readfile(path..'.backup')
local report={checks={},runtimeErrors={}};local a;local restorePetFixture
local function flush()writefile('pixel238-regression.json',H:JSONEncode(report))end
local function check(name,fn)report.activeCheck=name;flush();local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v or'')};flush()end
local function count(t)local n=0;for _ in pairs(t or{})do n+=1 end;return n end
local function fire(b)
 assert(b and b:IsA('GuiButton'),'Button missing');local n=0
 for _,c in ipairs(getconnections(b.Activated))do if c.Function then c.Function();n+=1 end end
 assert(n>0,'No button callback')
end
local function caption(root,value)
 for _,n in ipairs(root:GetDescendants())do
  if n:IsA('TextButton')and n.Text==value then return n end
  if n:IsA('TextLabel')and n.Text==value then
   local p=n.Parent;while p and p~=root do if p:IsA('GuiButton')then return p end;p=p.Parent end
  end
 end
 error('Missing button '..value)
end
local function window(name)
 task.wait(.15);local w=assert(a.nativeHud:FindFirstChild(name),'Missing window '..name)
 assert(w.Visible and #w:GetDescendants()>25,'Window not rendered: '..name);return w
end
local function done()
 a.checkout:step(3);assert(a.checkout:activate());assert(a.checkout.gui:GetAttribute('Phase')=='Completed')
 a.checkout:step(1);a.checkout:activate()
end
local function module(name)return require(a.clientModule(name))end
local errorListener=game:GetService('ScriptContext').Error:Connect(function(message,trace)
 if tostring(trace):find('CatalogPixel.Native',1,true)or tostring(trace):find('Catalog Pixel',1,true)then table.insert(report.runtimeErrors,{message=tostring(message),trace=tostring(trace)})end
end)
local ok,err=xpcall(function()
 E.CatalogPixelSources={}
 local testedSource=readfile('pixel238.lua');report.clientBytes=#testedSource
 a=assert(loadstring(testedSource))();report.version=a.version;report.placeVersion=game.PlaceVersion
 check('New module paths and owned reactive roots',function()
  assert(a.clientModule('TradeUI').Parent.Name=='Screens');assert(a.clientModule('Menus/Gear').Parent.Name=='Menus')
  assert(a.modules.Hud.Frame()==a.nativeHud);return true
 end)
 check('All existing native screens render',function()
  for kind,name in pairs({Units='Team',Gear='Gear',Item='Inventory',Pet='Pets',PetSkin='Pets'})do a.openNative(kind);window(name)end
  a.openCosmetics('lioness');window('Cosmetics');return true
 end)
 check('Bag to Gear and real Heroes callbacks remain usable',function()
  for _=1,3 do
   module('InventoryUI').Open();window('Inventory')
   module('TeamUI').Open();window('Team');a.modules.HeroesNav.Go('gear');window('Gear')
  end;return true
 end)
 check('Current Heroes navigation tabs work',function()
  a.openNative('Units');local nav=a.modules.HeroesNav
  local tabs={};for _,key in ipairs({'team','gear','crests','awaken'})do
   if nav.IsTab(key)then
    assert(nav.Has(key),'Unregistered tab '..key);nav.Go(key);task.wait(.1);table.insert(tabs,key)
   end
  end
  assert(#tabs>=3);return table.concat(tabs,', ')
 end)
 check('Native catalogs render icons without sample grades',function()
  report.catalogs={}
  for _,kind in ipairs({'Pet','PetSkin','Gear','Item'})do
   a.navigate('Items',kind);report.catalogs[kind]=#a.rows();assert(#a.rows()>0)
   for _,n in ipairs(a.gui.Window.Page.Catalog:GetChildren())do if n:IsA('Frame')then assert(n:FindFirstChildWhichIsA('ImageLabel',true))end end
  end
  a.navigate('Units');report.catalogs.Units=#a.rows();assert(#a.rows()>0);return true
 end)
 local ids,gear,hero='','','lioness'
 check('Add and Spawn keep windows closed and cap Heroes',function()
  for _,m in pairs(a.modules)do if type(m.Close)=='function'then pcall(m.Close)end end
  a.options.quality='S';a.options.gearLevel=10
  ids=a:add('Pet','pet_dragon',3);gear=a:add('Gear','eq_sb_cannon',2)
  a:spawnUnit(hero,999,80);assert(a.data().lv[hero]==80 and a.data().dupes[hero]<=5-a.data().owned[hero])
  a:addUnitCopies('soulking',10)
  for _,w in ipairs(a.nativeHud:GetChildren())do if w:IsA('GuiObject')then assert(not w.Visible,'Add opened '..w.Name)end end
  return true
 end)
 check('Pet equip and skin replacement preserve copies and stats',function()
  local before=a.statsForHero(a.data(),hero);local n=count(a.data().petBag)
  if not a.realPet()then
   -- The current game can have no battle view while menus are open. Use an owned display fixture.
   local live=module('PetView');local originalCurrent=live.Current
   local holder=Instance.new('Frame');holder.Name='PetDisplayFixture';holder.Parent=a.gui
   local root=Instance.new('Frame');root.Name='Pet';root.Parent=holder
   live.Current=function()return{root=root}end
   restorePetFixture=function()live.Current=originalCurrent;holder:Destroy()end
   report.petDisplayFixture=true
  end
  assert(a.localCall('Pet','equip',ids[1]).ok);task.wait(.4)
  a:addPetSkin('rosevalk',2);a:addPetSkin('lightelf',2)
  for _,key in ipairs({'rosevalk','lightelf','rosevalk','lightelf'})do assert(a:wearPetSkin(key,ids[1]).ok);task.wait(.1)end
  local real,shown=a.realPet(),a.cosmeticPet();assert(real and shown and not real.root.Visible and shown.root.Visible)
  local layer=shown.root.Parent;local visible=0;for _,c in ipairs(layer:GetChildren())do if c:IsA('GuiObject')and c.Visible then visible+=1 end end;assert(visible==1)
  a.syncData();for _,id in ipairs(ids)do assert(a.data().petBag[id])end;assert(count(a.data().petBag)==n)
  local after=a.statsForHero(a.data(),hero);assert(before.hp==after.hp and before.atk==after.atk)
  a.restorePets();if restorePetFixture then restorePetFixture();restorePetFixture=nil end;return true
 end)
 check('Gear replacement keeps genuine combat stats',function()
  a:setTeamGearPreset(false);local before=a.statsForHero(a.data(),hero)
  assert(a.localCall('Gear','equip',hero,1,gear[1]).ok);assert(a.data().equip[hero][1]==gear[1])
  local after=a.statsForHero(a.data(),hero);assert(before.hp==after.hp and before.atk==after.atk)
  a.openNative('Gear');window('Gear');return true
 end)
 check('Team equipment S matches the current equipped heroes',function()
  a:setTeamGearPresetGrade('S');a:setTeamGearPreset(true);local n=0
  for _,key in ipairs(a.data().team)do for _,id in ipairs(a.data().equip[key])do assert(Equip.Grade(a.data().gear[id]).id=='S');n+=1 end end
  assert(n==math.min(4,#a.data().team)*2 and n>0);a:setTeamGearPreset(false);return n
 end)
 check('Pet and Gear pins update native storage labels',function()
  for kind,name in pairs({Pet='Pets',Gear='Gear'})do
   a:setStoragePin(kind,true,89);a.openNative(kind);local w=window(name);local found=false
   for _,n in ipairs(w:GetDescendants())do if n:IsA('TextLabel')and n.Text:find('89 / ',1,true)then found=true;assert(not n.Text:find('FULL!',1,true))end end
   assert(found,'Pinned header not found: '..kind);local shown,cap,actual=a:storageValue(kind);assert(shown==89 and cap>=89)
   a:setStoragePin(kind,false);assert(select(1,a:storageValue(kind))==actual)
  end;return true
 end)
 check('Unit skin stays through native rebuild',function()
  a:setUnitSkin(hero,true);assert(a.data().fskin[hero]);a.openCosmetics(hero);window('Cosmetics')
  for _,v in pairs(module('Field').views)do if v.side=='team'and v.key==hero and v.root.Parent then v.skin=nil;module('Field').SetForm(v,v.evo);assert(v.skin==a.data().fskin[hero])end end
  return true
 end)
 check('Bot uses current Friend Boost location and restores native labels',function()
  a:spawnBot('tapzl12');assert(a.friendPercent and a.friendPercent>=5 and a.friendChip)
  local pct=a.friendPercent;a:updateFriendBoost();assert(a.friendPercent==pct)
  if a.friendChip:IsA('TextLabel')then assert(a.friendChip.Text=='+'..pct..'% FRIEND BOOST')end
  a:removeBot();assert(not a.friendChip);return pct
 end)
 check('Trade auto-ready completes and deducts outgoing quantities',function()
  a:spawnBot('tapzl12');a:inviteBot();a.native.Answer(a.bot.id,true);task.wait(2.2)
  assert(a.tradeState().themReady);local id=a:add('Gear','eq_sb_cannon',1)[1]
  local itemKey;for key,def in pairs(a.itemDefinitions)do if def.field=='elemKeys'then itemKey=key;break end end;assert(itemKey)
  local pet=a:add('Pet','pet_dragon',1)[1];a:add('Item',itemKey,12)
  local field=Pets.Stack[itemKey].field;local before=a.data()[field]
  assert(a:offer('gear',id,false).ok);assert(a:offer('pet',pet,false).ok);assert(a:offer('egg',itemKey,false,7).ok)
  a.localCall('Trade','ready',true);task.wait(3.3)
  assert(a.lastTradeDone and not a.tradeState());assert(not a.data().gear[id]and not a.data().petBag[pet]);assert(a.data()[field]==before-7)
  a:removeBot();return true
 end)
 check('Shop renders its native reactive pages',function()
  for _,tab in ipairs({'gems','passes','bundles','skins'})do a:openShop(tab);window('Shop')end
  return #a:shopRows()
 end)
 check('Gift recipient includes local bot and avatar',function()
  a:spawnBot('tapzl12');a.bot.avatarId=1;local row=a:shopRows('Pass')[1];a:openGift(row.gift.key)
  local w=window('GiftWindow');local target=assert(w:FindFirstChild('GiftRow_-100',true));assert(target:FindFirstChild('Avatar').Image~='')
  a:removeBot();task.wait(.2);assert(not w:FindFirstChild('GiftRow_-100',true));return true
 end)
 check('Buy artwork stable with Plus and insufficient balance',function()
  a:applyShopBalance(100000);a:setShopPlus(false)
  for _,kind in ipairs({'Pass','Gem','Bundle'})do local row=a:shopRows(kind)[1];local p=a:purchase(row.id);local image=p.gui.Shade.Dialog.Icon.Image
   task.wait(.15);assert(image~=''and image==p.gui.Shade.Dialog.Icon.Image);p:cancel()
  end
  a:applyShopBalance(0);local p=a:purchase(a:shopRows('Gem')[1].id);assert(p.gui.Shade.Dialog.Title.Text=='Buy Robux and item');p:step(3);assert(not p:activate());p:cancel()
  a:applyShopBalance(100000);a:setShopPlus(true);local q=a:shopQuote(199);assert(q.cost==180 and q.savings==19);return true
 end)
 check('Paid gems follow current native first and event bonuses',function()
  a:setShopPlus(false);a:applyHUD('paidGems',10000);local row=a:shopRows('Gem')[1];a.data().packs[tostring(row.id)]=0;a.save(true)
  local purchase=module('Purchase');local expected=Defs.ChristmasShop.PackAmount(row.def.gems,true,purchase.FirstMultiplier(row.id),row.id,purchase.PackBonusPctNow())
  a:purchase(row.id);done();assert(a.data().paidGems==10000+expected);a:openShop('gems');window('Shop');return expected
 end)
 check('Clear one type and undo preserve other spawned gear',function()
  local keep=a:add('Gear','eq_wb_carapace',1)[1];a:add('Gear','eq_sb_cannon',2)
  a:clearType('Gear','eq_sb_cannon');assert(a.data().gear[keep]);assert(a:undoClearGroup());return true
 end)
 check('Batched spawn writes once',function()
  local writes=a.metrics.writes;a:batch(function()for _=1,20 do a:add('Pet','pet_dragon',1)end end)
  assert(a.metrics.writes-writes<=1);return a.metrics.writes-writes
 end)
 check('Reload keeps spawns skins pins and settings',function()
  local id=a:add('Gear','eq_wb_carapace',1)[1];local pet=ids[2];a.localCall('Pet','equip',pet);a:setStoragePin('Gear',true,89);a:setLayout('Mini');a:checkpoint()
  a:close();a=assert(loadstring(readfile('pixel238.lua')))()
  assert(a.data().gear[id]and a.data().petBag[pet]and a.data().petId==pet and a.data().fskin[hero]);assert(a.layout=='Mini'and select(1,a:storageValue('Gear'))==89)
  module('InventoryUI').Open();window('Inventory');module('TeamUI').Open();window('Team');return true
 end)
 check('Failed startup cleans its owned resources and retries',function()
  local node=a.clientModule('InventoryUI');local cached=E.CatalogPixelSources[node]
  a:close();E.CatalogPixelSources[node]='getgenv().CatalogPixelAbortProbe=getgenv().APLPreview;error("Test initialization failure")'
  local worked=pcall(function()assert(loadstring(testedSource))()end)
  E.CatalogPixelSources[node]=cached
  local failed=E.CatalogPixelAbortProbe;E.CatalogPixelAbortProbe=nil
  assert(not worked and failed and failed.dead and E.APLPreview==nil)
  for _,c in ipairs(failed.connections)do assert(not c.Connected)end
  assert(not failed.gui.Parent and not failed.nativeGui.Parent)
  a=assert(loadstring(testedSource))();a.openNative('Units');window('Team');return true
 end)
 report.errors=a.errors
end,debug.traceback)
report.ok=ok;report.error=err
if restorePetFixture then a.restorePets();restorePetFixture()end
if a then a:close();check('Close disconnects owned listeners',function()for _,c in ipairs(a.connections)do assert(not c.Connected)end;return true end)end
errorListener:Disconnect();writefile(path,original);writefile(path..'.backup',backup)
report.restoredTestSettings=readfile(path)==original;report.restoredBackup=readfile(path..'.backup')==backup
for _,v in pairs(report.checks)do if not v.ok then report.ok=false end end
if #report.runtimeErrors>0 or report.errors and #report.errors>0 then report.ok=false end
E.CatalogPixelTesting=nil;E.CatalogPixelTestThread=nil;report.activeCheck=nil;flush()
