-- Local regression harness; settings writes stay in memory.
local E=getgenv();local H=game:GetService('HttpService');local P=game.Players.LocalPlayer
local report={checks={},runtimeErrors={}};local a;local scope;local isolated={};local original;local backup
local path='CatalogPixel-v2-'..P.UserId..'.json'
local function flush()writefile('pixel2314-regression.json',H:JSONEncode(report))end
local function count(t)local n=0;for _ in pairs(t or{})do n+=1 end;return n end
local function check(name,fn)
 report.activeCheck=name;flush();local ok,v=xpcall(fn,debug.traceback)
 report.checks[name]={ok=ok,result=tostring(v or'')};flush();return ok
end
local function fire(button)
 assert(button and button:IsA('GuiButton'),'Button missing');local n=0
 for _,c in ipairs(getconnections(button.Activated))do if type(c.Function)=='function'then c.Function();n+=1 end end
 assert(n>0,'No button callback: '..button:GetFullName())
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
 assert(w.Visible and #w:GetDescendants()>20,'Window not rendered '..name);return w
end
local source=readfile('pixel2314.lua')
local function boot()
 local f,e=loadstring(source,'Catalog Pixel');assert(f,e);setfenv(f,scope)
 a=assert(f(),'Client returned nil');return a
end
local errorListener=game:GetService('ScriptContext').Error:Connect(function(message,trace)
 if tostring(trace):find('CatalogPixel.Native',1,true)or tostring(trace):find('Catalog Pixel',1,true)then
  table.insert(report.runtimeErrors,{message=tostring(message),trace=tostring(trace)});flush()
 end
end)
local ok,err=xpcall(function()
 report.phase='Closing previous local preview';flush()
 if E.CatalogPixelVisualTest then E.CatalogPixelVisualTest:close();E.CatalogPixelVisualTest=nil end
 if E.APLPreview then E.APLPreview:close()end
 original=readfile(path);backup=readfile(path..'.backup')
 isolated[path]=original;isolated[path..'.backup']=backup
 local testEnv={CatalogPixelSources=E.CatalogPixelSources,CatalogPixelShopInfo=E.CatalogPixelShopInfo,CatalogPixelAvatars=E.CatalogPixelAvatars}
 scope=setmetatable({getgenv=function()return testEnv end,readfile=function(file)
  return isolated[file]or readfile(file)
 end,writefile=function(file,value)
  assert(file==path or file==path..'.backup','Unexpected persistence path: '..tostring(file));isolated[file]=value
 end},{__index=getfenv()})
 report.phase='Boot';flush();boot();report.version=a.version;report.placeVersion=game.PlaceVersion;report.clientBytes=#source
 local R=game.ReplicatedStorage;local Pets=require(R.Shared.Pets);local Defs=require(R.Shared.Defs);local Equip=require(R.Shared.Equip)
 local ids={};local gears={}
 check('Startup and split catalogs',function()
  report.catalogs={}
  for _,kind in ipairs({'Pet','Charm','Gear','Item','UnitSkin'})do
   a.navigate('Items',kind);local rows=a.rows();report.catalogs[kind]=#rows;assert(#rows>0,kind)
   for _,row in ipairs(rows)do if kind=='Item'then assert(not row.key:match('^psk_')and not row.key:match('^fsk_'))end end
  end
  return true
 end)
 check('Pet and charm replacement hide original and run native skills',function()
  local live=require(a.clientModule('PetView'));local actual=assert(a.realPet(),'No live pet for display verification')
  local actualId=actual.id;local hero=a.data().team[1];local before=a.statsForHero(a.data(),hero)
  ids=a:add('Pet','pet_dragon',2);a:addCharm('rosevalk',3);a:addCharm('lightelf',3)
  local n=count(a.data().petBag)
  for i,key in ipairs({'rosevalk','lightelf','rosevalk','lightelf'})do
   local id=ids[1+(i%2)];assert(a.localCall('Pet','equip',id).ok);assert(a:wearCharm(key,id).ok);task.wait(.12)
   local shown=assert(a.cosmeticPet());assert(shown.key=='pet_dragon'and shown.skin==key and shown.root.Visible)
   assert(not a.realPet().root.Visible,'Original pet or charm is still visible')
   local visible=0;for _,root in ipairs(shown.root.Parent:GetChildren())do if root:IsA('GuiObject')and root.Visible then visible+=1 end end
   assert(visible==1,'Overlapping local pets');assert(shown.charm and shown.charm.Parent,'Native charm was not attached')
  end
  local shown=a.cosmeticPet();local skillEvents=a.metrics.petSkillEvents or 0
  live.Event({op='act',id=actualId,key=actual.key,form=actual.form,targets={},allies={}})
  assert((a.metrics.petSkillEvents or 0)==skillEvents+1,'Native skill callback was not forwarded')
  assert(shown.motionStart and shown.motionMove==Pets.Defs[shown.key].ability.fx,'Native pet skill did not start')
  task.wait(.4);assert(a.cosmeticPet()==shown,'Idle update recreated the active pet')
  assert(a.realPet().id==actualId and count(a.data().petBag)==n)
  local after=a.statsForHero(a.data(),hero);assert(before.hp==after.hp and before.atk==after.atk,'Genuine stats changed')
  a.restorePets();assert(a.realPet().root.Visible and not a.cosmeticPet());return shown.motionMove
 end)
 check('Navigation remains usable after spawning',function()
  local team=require(a.clientModule('TeamUI'));local inventory=require(a.clientModule('InventoryUI'))
  for _=1,3 do
   inventory.Open();window('Inventory');a.openNative('Gear');window('Gear')
   team.Open();window('Team');local nav=a.modules.HeroesNav
   for _,tab in ipairs({'gear','team','crests','awaken'})do if nav.IsTab(tab)then nav.Go(tab);task.wait(.1)end end
  end
  return true
 end)
 check('All charm icons use current native artwork',function()
  local holder=Instance.new('Frame');holder.Parent=a.gui
  for key in pairs(Pets.Skins)do
   local icon=a.catalogIcon(holder,'Charm',key,40,UDim2.new()):FindFirstChild('CharmIcon')
   assert(icon and icon.Image~=''and icon.ImageRectSize==Vector2.new(64,64),'Charm icon '..key)
  end
  holder:Destroy();return count(Pets.Skins)
 end)
 check('Actual native Trade picker callbacks add Gear Pet and Item',function()
  a.options.quality='S';gears=a:add('Gear','eq_sb_cannon',2);ids=a:add('Pet','pet_dragon',2)
  for key,d in pairs(a.itemDefinitions)do if d.field=='elemKeys'then a:add('Item',key,10);break end end
  a:openTrade('Local Bot')
  report.tradeClicks={}
  for _,kind in ipairs({'gear','pet','egg'})do
   local before=a.tradeState();a.native.Pick(kind);local w=window('TradePick');local button
   for _,n in ipairs(w:GetDescendants())do
    if n:IsA('GuiButton')and(kind=='egg'and(n.Name=='Plus1'or n.Name=='Add1')or n.Name:match('^Pick_'))then button=n;break end
   end
   if not button and kind=='egg'then
    for _,n in ipairs(w:GetDescendants())do if n:IsA('TextLabel')and(n.Text=='+1'or n.Text=='1')then local p=n.Parent;if p:IsA('GuiButton')then button=p;break end end end
   end
   assert(button,'Picker has no item button '..kind)
   local row={kind=kind,button=button.Name};table.insert(report.tradeClicks,row);flush()
   fire(button);task.wait(.2)
   local field=({gear='gear',pet='pets',egg='eggs'})[kind]
   row.total=#a.tradeState().you[field];row.pickerVisible=w.Parent~=nil and w.Visible
   assert(row.total>0,'Trade callback did not add '..kind);assert(not row.pickerVisible,'Picker did not close '..kind)
  end
  return true
 end)
 check('Trade ready automatically completes and deducts actual offers',function()
  local session=a.tradeState();local gear=session.you.gear[1].id;local pet=session.you.pets[1].id;local item=session.you.eggs[1]
  local field=Pets.Stack[item.k].field;local before=a.data()[field]
  assert(a.localCall('Trade','ready',true).ok);assert(not session.themReady)
  task.wait(2.2);assert(session.themReady,'Bot did not ready after two seconds')
  task.wait(3.1);assert(a.lastTradeDone and not a.tradeState(),'Local trade did not complete')
  assert(not a.data().gear[gear]and not a.data().petBag[pet]);assert(a.data()[field]==before-item.n)
  return true
 end)
 check('Native Shop price and gift confirmation state',function()
  a:openShop('passes');window('Shop');a:spawnBot('tapzl12');a:applyShopBalance(100000)
  local product=a:shopRows('Pass')[1];a:openGift(product.gift.key);local w=window('GiftWindow')
  local row=assert(w:FindFirstChild('GiftRow_-100',true));fire(caption(row,'SEND GIFT'));task.wait(.4)
  assert(a.checkout,'Gift callback did not open local confirmation')
  local texts={};for _,n in ipairs(w:GetDescendants())do if n:IsA('TextLabel')then table.insert(texts,n.Text)end end
  local all=table.concat(texts,' | ');report.giftText=all
  assert(not all:find('SHOP ISN',1,true)and not all:find('SEE PRICE AT CHECKOUT',1,true))
  assert(all:find('CONFIRM THE PURCHASE',1,true),'Confirmation status missing')
  a.checkout:cancel();a:removeBot();return product.key
 end)
 check('Individual and all pass toggles with native VIP tiers',function()
  local track=require(R.Shared.CrownTrack)
  a:setAllGamePasses(true)
  for _,pass in ipairs(Defs.GamePasses)do assert(Defs.HasPass(a.data(),pass.key),'Pass not enabled '..pass.key)end
  a:setAllGamePasses(false)
  local real=require(a.clientModule('UI')).Data()
  for _,pass in ipairs(Defs.GamePasses)do if not Defs.HasPass(real,pass.key)then assert(not Defs.HasPass(a.data(),pass.key),'Pass not disabled '..pass.key)end end
  for _,rank in ipairs({1,7,15})do assert(a:setVIP(rank)==rank);assert(a.data().crownXP>track.Ranks[rank].xp);if track.Ranks[rank+1]then assert(a.data().crownXP<track.Ranks[rank+1].xp)end end
  a.navigate('Shop');fire(a.gui.Window.Page:FindFirstChild('ShopToolsToggle'));local tools=a.gui.Window.Page.ShopTools
  assert(tools:FindFirstChild('VIPRank_15')and tools:FindFirstChild('AllPassesOn'))
  fire(tools.VIPRank_7);assert(a.settings.vipRank==7);a:openVIP();local w=window('Shop')
  local found=false;for _,node in ipairs(w:GetDescendants())do if node:IsA('TextLabel')and node.Name=='Rank'and node.Text=='VIP 7'then found=true end end
  assert(found,'Native VIP header did not update');return true
 end)
 check('Gift completion preserves price and shows native sent state',function()
  a:spawnBot('tapzl12');a:applyShopBalance(100000);a:setShopPlus(false)
  local product=a:shopRows('Pass')[1];a:openGift(product.gift.key);local w=window('GiftWindow')
  fire(caption(assert(w:FindFirstChild('GiftRow_-100',true)),'SEND GIFT'))
  local balance=a:shopBalance();a.checkout:step(3);a.checkout:activate();assert(a.giftPhase=='Done')
  a.checkout:step(1);a.checkout:activate();assert(a.giftPhase=='Sent')
  assert(a:shopBalance()==balance-product.price);a:removeBot();return true
 end)
 check('Charm clear removes only that charm and undo restores it',function()
  a:addCharm('lightelf',10);a:addCharm('rosevalk',7)
  local field=Pets.Stack.psk_rosevalk.field;local keep=a.data()[field]
  a:clearType('Charm','psk_lightelf');assert(a.data()[field]==keep);assert(a:undoClearGroup())
  a.navigate('Dupe');a:selectDupe('Charm','psk_lightelf');assert(select(2,a:dupeSelection())=='psk_lightelf')
  assert(a:clearSelectedDupe());assert(a:undoClearGroup());return true
 end)
 check('Passes VIP charms and spawns persist after isolated reload',function()
  local id=a:add('Gear','eq_wb_carapace',1)[1];local pet=a:add('Pet','pet_dragon',1)[1];assert(a.localCall('Pet','equip',pet).ok)
  a:addCharm('lightelf',1);a:wearCharm('lightelf',pet);a:setAllGamePasses(true);a:setVIP(15);a:setStoragePin('Gear',true,89)
  a:setLayout('Mini');a:checkpoint();a:close();boot()
  assert(a.data().gear[id]and a.data().petBag[pet]and a.data().petId==pet)
  assert(a.data().petSkinOn[pet]=='lightelf')
  for _,pass in ipairs(Defs.GamePasses)do assert(Defs.HasPass(a.data(),pass.key),'Saved pass missing '..pass.key)end
  assert(a.settings.vipRank==15 and require(R.Shared.CrownTrack).ActiveRank(a.data().crownXP,a.data().passOwn)==15)
  assert(a.layout=='Mini'and select(1,a:storageValue('Gear'))==89)
  a.navigate('Items','Charm');assert(#a.rows()==33);return true
 end)

 check('Native speed button reaches 3x and restores on OFF',function()
  local clock=require(a.clientModule('BattleClock'));local original=clock.speed
  a:setGamePass('speed',true);a:setPreviewSpeed(2)
  local button=assert(a.previewSpeedButton(),'Native speed adapter missing');assert(button.Visible,'Speed button is hidden');fire(button)
  assert(clock.speed==3 and clock.k==3/Defs.DesignSpeed and a.data().speed==3)
  task.wait(.15);fire(button);assert(clock.speed==1);task.wait(.15);fire(button);assert(clock.speed==2)
  local pad=button:FindFirstChildWhichIsA('GuiButton',true)
  if pad then task.wait(.15);fire(pad);assert(clock.speed==3,'Native touch overlay did not activate speed')end
  a:setGamePass('speed',false)
  local genuine=require(a.clientModule('UI')).Data()
  if not Defs.HasPass(genuine,'speed')then assert(not a.previewSpeedButton())end
  return true
 end)
 check('VIP changes native HUD badge and capacities',function()
  local vip
  a:setVIP(1);task.wait(.25)
  for _,node in ipairs(a.gui.Parent:GetDescendants())do
   if node.Name=='VipFrame'and node:GetAttribute('Style')=='hud'and node:GetAttribute('VipLevel')==1 then vip=node;break end
  end
  assert(vip,'Native HUD VIP badge did not update')
  local _,first=a:storageValue('Gear')
  a:setVIP(15);task.wait(.25);assert(vip:GetAttribute('VipLevel')==15)
  local _,last=a:storageValue('Gear');assert(last>=first)
  a:setVIP(0);task.wait(.25);assert(vip:GetAttribute('VipLevel')==Defs.VipLevel(require(a.clientModule('UI')).Data()))
  return first..' -> '..last
 end)
 check('Native autoskip toggle uses local pass and saves preference',function()
  local ui=require(a.clientModule('UI'));a:setGamePass('autoskip',true)
  a.settings.previewSkip=true;assert(ui.AutoSkipOn())
  ui.ToggleAutoSkip();assert(not ui.AutoSkipOn()and a.settings.previewSkip==false)
  ui.ToggleAutoSkip();assert(ui.AutoSkipOn())
  return true
 end)
 check('Gear shows countdown and native activation effects without stat changes',function()
  a:setTeamGearType(1,'eq_sb_cannon');a:setTeamGearType(2,'eq_wb_carapace')
  a:setTeamGearPresetGrade('S');a:setTeamGearPreset(true);a:setGearCards(true);task.wait(.2)
  local rows=a.gearCardRows();assert(#rows>0,'No live battle cards')
  local cell=rows[1]:FindFirstChild('Slot2')
  assert(cell and cell.Cd and cell.Shade and cell.Glow and cell.Tap,'Native cooldown layers missing')
  local key=cell:GetAttribute('GearType');local hero=cell:GetAttribute('Hero')
  local field=require(a.clientModule('Field'));local view
  view=field.View(cell:GetAttribute('ViewId'))
  assert(view);local before=a.statsForHero(a.data(),hero)
  local nativeCooldowns=H:JSONEncode(view.gc);local nativeReady=H:JSONEncode(view.gr)
  a:gearSignal({id=view.id,item=key,left=.6,total=Equip.Defs[key].ability.cd})
  a:updateGearCards();assert(not cell.Tap.Visible and cell.Cd.Text~=''and not cell.Glow.Enabled)
  assert(not a:activateGear(view,key),'Activated during cooldown')
  a:gearSignal({id=view.id,item=key},true)
  local counter=tostring(view.id)..':'..key
  local effects=(a.metrics.gearAbilityByItem or{})[counter]or 0;fire(cell)
  assert(((a.metrics.gearAbilityByItem or{})[counter]or 0)==effects+1,'Target gear did not activate; enemies='..#field.Alive('foe')..' '..table.concat(a.errors,'\n'))
  assert(not a:activateGear(view,key),'Spam bypassed cooldown')
  local status=a:gearCooldown(view,key);assert(not status.ready and status.total==Equip.Defs[key].ability.cd)
  task.wait(.25);assert(not cell.Tap.Visible and cell.Cd.Text~='')
  local after=a.statsForHero(a.data(),hero);assert(before.hp==after.hp and before.atk==after.atk)
  assert(H:JSONEncode(view.gc)==nativeCooldowns and H:JSONEncode(view.gr)==nativeReady,'Native cooldown state mutated')
  a:setGearCards(false);assert(#a.gearCardRows()==0);return key
 end)
 check('Manual gear changes only one hero slot and OFF hides all rows',function()
  a:setTeamGearPreset(true)
  local hero=a.data().team[1];local before=H:JSONEncode(a.data().equip)
  local prior={};for key,slots in pairs(a.data().equip)do prior[key]=table.clone(slots)end
  local id=a:setHeroGearType(hero,2,'eq_wb_carapace')
  assert(a.data().equip[hero][2]==id and a.data().equip[hero][1]==prior[hero][1])
  for key,slots in pairs(prior)do if key~=hero then assert(H:JSONEncode(a.data().equip[key])==H:JSONEncode(slots),'Other hero changed')end end
  a:setTeamGearPreset(false);task.wait(.2)
  assert(not a.settings.showTeamGearCards and #a.gearCardRows()==0)
  local checked=0
  for _,value in pairs(getupvalues(require(a.clientModule('UI')).RebuildCards))do if type(value)=='table'then
   for _,entry in pairs(value)do if type(entry)=='table'and entry.mine and typeof(entry.gearRow)=='Instance'then assert(not entry.gearRow.Visible,'Native row returned after OFF');checked+=1 end end
  end end
  assert(checked>0,'No native hero rows checked');return checked
 end)
 check('Per-hero gear stats apply native HP ATK and restore on OFF',function()
  a:setGearStatPreview(false);local real=require(a.clientModule('UI')).Data()
  local hero=a.data().team[1];local original=a.statsForHero(a.data(),hero)
  a:setHeroGearType(hero,1,'eq_sb_cannon');a:setHeroGearType(hero,2,'eq_wb_carapace')
  local unchanged=a.statsForHero(a.data(),hero);assert(original.hp==unchanged.hp and original.atk==unchanged.atk)
  a:setGearStatPreview(true)
  local expected=a:gearStatsFor(hero);local actual=a.statsForHero(a.data(),hero)
  local native=require(game.ReplicatedStorage.Shared.Meta);local onlyGear=table.clone(a.data())
  onlyGear.gear=table.clone(real.gear);for id,g in pairs(a.data().gear)do onlyGear.gear[id]=g end
  onlyGear.equip=table.clone(real.equip);local combined={}
  for _,id in ipairs(real.equip[hero]or{})do if id~=''then table.insert(combined,id)end end
  for _,id in ipairs(a.data().equip[hero])do if id~=''then table.insert(combined,id)end end
  onlyGear.equip[hero]=combined
  for _,key in ipairs({'petBag','petId','petSkinOn','petSkinHide','passOwn','crownXP'})do onlyGear[key]=real[key]end
  local exact=native.FighterStats(onlyGear,hero)
  assert(actual.hp==exact.hp and actual.atk==exact.atk,'Native formula mismatch')
  assert(actual.hp>=original.hp and actual.atk>=original.atk,'Gear reduced baseline stats')
  local checked=0
  for _,d in pairs(a.battleCards())do if d.mine and d.v.side=='team'then
   local v=d.v;local hp,max,atk=v.hp,v.maxHp,v.atk;local snap=a:gearStatSnapshot(v)
   assert(math.abs(snap.hp/snap.maxHp-hp/math.max(1,max))<.00001,'Health percentage changed')
   assert(v.hp==hp and v.maxHp==max and v.atk==atk,'Live combat stats changed');checked+=1
  end end
  assert(checked>0);a:setGearStatPreview(false)
  local restored=a.statsForHero(a.data(),hero);assert(restored.hp==original.hp and restored.atk==original.atk)
  return checked
 end)
 check('Native TAP requires ready signal after countdown expires',function()
  local real=require(a.clientModule('UI')).Data();local clock=require(a.clientModule('BattleClock'));local checked=0
  for hero,slots in pairs(real.equip)do for _,id in ipairs(slots)do local g=real.gear[id]
   if g and Equip.Defs[g.t].ability then
    local fake={key=hero,alive=true,gc={[g.t]={at=clock.now()-1,total=25}},gr={}}
    local s=a:gearCooldown(fake,g.t);assert(s.native and not s.ready and s.remaining==0)
    fake.gr[g.t]=true;assert(a:gearCooldown(fake,g.t).ready);checked+=1
   end
  end end
  assert(checked>0);return checked
 end)
 check('Unit ON matches Heroes level and grade on battle cards',function()
  local hero=a.data().team[1];a:spawnUnit(hero,5,80)
  for _=1,5 do a.localCall('Level','dupe',hero)end
  a:setGearStatPreview(true);a:setUnitStatPreview(true)
  local expected=a.statsForHero(a.data(),hero);local checked=0
  for _,d in pairs(a.battleCards())do if d.mine and d.v.key==hero then
   local v=d.v;local hp,max,atk=v.hp,v.maxHp,v.atk;local snap=a:gearStatSnapshot(v)
   assert(math.abs(snap.maxHp-expected.hp)<.001,'Battle maximum differs from Heroes')
   assert(math.abs(snap.hp/snap.maxHp-hp/math.max(1,max))<.00001)
   assert(v.hp==hp and v.maxHp==max and v.atk==atk);checked+=1
  end end
  assert(checked>0);a:setUnitStatPreview(false);a:setGearStatPreview(false);return expected.hp
 end)
 check('Mini zoom bounds reset Full isolation and saved preferences',function()
  a:setLayout('Mini');a:setMiniZoom(80);assert(a.settings.miniZoom==80)
  local size=a.panel.AbsoluteSize;local zoom=assert(a.panel:FindFirstChild('MiniZoom'));assert(zoom.Visible)
  fire(zoom.ZoomIn);assert(a.settings.miniZoom==90);fire(zoom.ZoomReset);assert(a.settings.miniZoom==100)
  a:setMiniZoom(200);assert(a.settings.miniZoom==150);a:setMiniZoom(0);assert(a.settings.miniZoom==50)
  a:setMiniZoom(80);a:setLayout('Full');assert(not zoom.Visible);a:setLayout('Mini');assert(a.settings.miniZoom==80)
  a:setMiniZoom(100);return true
 end)
 check('Trade Heroes shortcut and compact gear target controls work',function()
  a.navigate('Trade');fire(caption(a.gui,'Open Heroes'));window('Team')
  a.gearTool='Equip';a.navigate('Items','Gear');local choose=assert(a.gui:FindFirstChild('GearHero_'..a.data().team[2],true));fire(choose)
  assert(a.gearHero==a.data().team[2]);local cell=a.gui:FindFirstChild('ManualGear_'..a.gearHero..'_2',true);assert(cell)
  fire(cell.AssignSelectedGear);assert(a.data().gear[a.data().equip[a.gearHero][2]].t=='eq_sb_cannon')
  fire(a.gui:FindFirstChild('ExpandTeamGear',true));assert(a.gui:FindFirstChild('TeamGearSlots',true));return true
 end)
 check('Speed is hidden behind Shop and restored after close',function()
  a:setGamePass('speed',true);a:openShop('passes');window('Shop');a:syncPassViews()
  assert(a.speedBlocked()and not a.previewSpeedButton().Visible,'Speed covers Shop')
  a.closeWindows();a:syncPassViews();assert(not a.speedBlocked(),'Window blocker did not clear')
  assert(a.previewSpeedButton().Visible);return true
 end)
 check('Lioness selects Frost and Yule independently and persists choice',function()
  a:setUnitSkin('lioness',true,'frost_lioness');assert(a.data().fskin.lioness=='frost_lioness'and a.data().fskinUn.frost_lioness)
  a:setUnitSkin('lioness',true,'yule_lion');assert(a.data().fskin.lioness=='yule_lion')
  a:setUnitSkin('lioness',false);a:setUnitSkin('lioness',true);assert(a.data().fskin.lioness=='yule_lion')
  a:setUnitSkin('lioness',true,'frost_lioness');return true
 end)
 check('Frost Chimera exposes native Normal Shiny and Random colors',function()
  a.settings.controls.petColors=a.settings.controls.petColors or{}
  for _,mode in ipairs({'Normal','Shiny','Random'})do
   a.settings.controls.petColors.frost_chimera=mode
   local ids=a:add('Pet','frost_chimera',mode=='Random'and 40 or 1)
   local normal,shiny=0,0
   for _,id in ipairs(ids)do local item=a.data().petBag[id];local on=Pets.ShOn(item.sh)
    if on then shiny+=1 else normal+=1 end
    if mode=='Normal'then assert(not on)elseif mode=='Shiny'then assert(on)end
    assert(Pets.ShOk('frost_chimera',item.sh or Pets.SHINY_OFF),'Invalid native color')
   end
   if mode=='Random'then assert(normal>0 and shiny>0)end
  end
  return true
 end)
 check('VIP XP sits inside low or middle tier range and stays stable',function()
  for rank=1,14 do
   a:setVIP(rank);local xp=a.data().crownXP;local floor=a.vipRanks[rank].xp;local span=a.vipRanks[rank+1].xp-floor
   assert(xp>=floor+math.floor(span*.08)and xp<=floor+math.floor(span*.55))
   a:setVIP(rank);assert(a.data().crownXP==xp,'XP changed without randomize')
   assert(Defs.VipLevel(a.data())==rank)
  end
  a:randomizeVIPXP();assert(Defs.VipLevel(a.data())==14);return true
 end)
 check('Speed ON sets 3x clock rate and accepts native reset without dropping',function()
  a.closeWindows();a:setGamePass('speed',true);a:syncPassViews()
  local clock=require(a.clientModule('BattleClock'));assert(clock.speed==3 and clock.k==3/Defs.DesignSpeed)
  local start=clock.now();local wall=os.clock();task.wait(.4)
  local ratio=(clock.now()-start)/(os.clock()-wall);assert(math.abs(ratio-clock.k)<.15,'Clock does not run at selected rate')
  clock.set(2);assert(clock.speed==3 and clock.k==3/Defs.DesignSpeed)
  local input=assert(a.previewSpeedButton().CatalogPixelSpeedInput);assert(input.Interactable and a.previewSpeedButton().Interactable)
  task.wait(.15);fire(input);assert(clock.speed==1);task.wait(.15);fire(input);assert(clock.speed==2);task.wait(.15);fire(input);assert(clock.speed==3)
  return ratio
 end)
 check('Gear Add presets grade and cleanup remain visible and functional',function()
  a.gearTool='Spawn';a.navigate('Items','Gear')
  local function copies()local n=0;for id,g in pairs(a.data().gear)do if id:match('^CP_')and g.t=='eq_sb_cannon'then n+=1 end end;return n end
  for _,layout in ipairs({'Mini','Full'})do
   a:setLayout(layout);local selection=assert(a.gui:FindFirstChild('Selection',true));assert(selection.CanvasPosition==Vector2.zero)
   for _,n in ipairs({1,10,20,50,70,100})do assert(selection:FindFirstChild('Preset_amount_'..n,true))end
   local add=assert(selection:FindFirstChild('AddGearToBag',true));local grade=assert(selection:FindFirstChild('SpawnGearGrade',true))
   assert(add.AbsolutePosition.Y+add.AbsoluteSize.Y<=selection.AbsolutePosition.Y+selection.AbsoluteSize.Y+1,'Add to Bag clipped')
   assert(grade.AbsolutePosition.Y+grade.AbsoluteSize.Y<=selection.AbsolutePosition.Y+selection.AbsoluteSize.Y+1,'Grade clipped')
  end
  local preset=a.gui:FindFirstChild('Preset_amount_20',true);fire(preset)
  local grade=a.gui:FindFirstChild('SpawnGearGrade',true)
  for _=1,6 do if a.settings.controls.quality=='S'then break end;fire(grade)end
  assert(a.settings.controls.quality=='S');local before=copies();fire(a.gui:FindFirstChild('AddGearToBag',true));assert(copies()==before+20)
  fire(a.gui:FindFirstChild('GearMode_Clear',true));local selection=a.gui:FindFirstChild('Selection',true)
  assert(selection.CanvasPosition==Vector2.zero);fire(selection:FindFirstChild('ClearSelectedType',true));assert(copies()==0)
  fire(caption(a.gui,'Undo last clear'));assert(copies()==before+20)
  assert(a.gui:FindFirstChild('ClearCategory',true));fire(a.gui:FindFirstChild('GearMode_Storage',true));assert(a.gui:FindFirstChild('StorageDisplayValue',true))
  return true
 end)
 check('Native settings opens against local data',function()
  require(a.clientModule('MoreUI')).OpenSettings();local w=window('Settings')
  return true
 end)

 check('No regression in app errors',function()assert(#a.errors==0,table.concat(a.errors,'\n'));return true end)
 report.phase='Finished'
end,debug.traceback)
report.ok=ok;report.error=not ok and tostring(err)or nil
if a and not a.dead then a:close()end
if original then report.settingsUnchanged=readfile(path)==original and readfile(path..'.backup')==backup end
errorListener:Disconnect();report.finished=true;flush()
