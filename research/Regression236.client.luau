local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
local prior=getgenv().APLPreview;if prior and prior.close then prior:close()end
local capturedBagOpen=require(R.Client.InventoryUI).Open
local backup=isfile(path)and readfile(path)or nil
local report={started=true,checks={}}
local function flush()writefile('pixel236-regression-regression.json',H:JSONEncode(report))end
flush()
local app
local ok,err=xpcall(function()
 local source=readfile('pixel236.lua');local f,e=loadstring(source);assert(f,e);app=f();app:setTeamGearPreset(false);app:setTeamGearType(1,'eq_sb_cannon');app:setTeamGearType(2,'eq_wb_carapace');app:setTeamGearPresetGrade('X');app:applyShopBalance(100000);app:setShopPlus(false);report.version=app.version;flush()
 local originalPetCount=0;for _ in pairs(app.data().petBag)do originalPetCount+=1 end
 local function check(name,fn)local p,v=xpcall(fn,debug.traceback);report.checks[name]={ok=p,result=tostring(v)};flush()end
 check('Archived toast without live template',function()
  local section=assert(source:match('(local archivedToast=.-)\nassert%(type%(decompile%)'))
  local verify=assert(loadstring('local H=game:GetService("HttpService"); local app={errors={}}\n'..section..'\nreturn app'))()
  assert(verify.archivedJoinTemplate and verify.nativeJoinSource,table.concat(verify.errors,'; '))
  local title=verify.nativeJoinSource:FindFirstChild('ToastTitle',true)
  local face=verify.nativeJoinSource:FindFirstChild('Face_1',true)
  assert(title and title.Text=='' and title.TextSize==20)
  assert(face and face.Image=='rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150')
  verify.nativeJoinSource:Destroy();return true
 end)
 check('Full and Mini',function()app:setLayout('Mini');assert(app.panel.Size.X.Offset==340);app:setLayout('Full');assert(app.panel.Size.X.Offset==500);return true end)
 check('All catalogs',function()for kind,count in pairs({Pet=28,PetSkin=19,Gear=167,Item=45})do app.navigate('Items',kind);assert(#app.rows()==count,kind)end;app.navigate('Units');assert(#app.rows()==97);return true end)
 check('Pet icons have no grade',function()app.navigate('Items','Pet');local n=0;for _,row in ipairs(app.gui.Window.Page.Catalog:GetChildren())do if row:IsA('Frame')then assert(not row:FindFirstChild('Grade',true));n+=1 end end;return n end)
 check('Silent add',function()
  app.options.quality='S';app.options.stars=5;app.options.shiny=true
  report.petIds=app:add('Pet','pet_dragon',3)
  for _,n in ipairs(app.nativeHud:GetChildren())do if n:IsA('GuiObject')then assert(not n.Visible,'Add opened '..n.Name)end end
  return #report.petIds
 end)
 check('Game Pets shortcut',function()require(R.Client.PetsUI).Open(report.petIds[1]);assert(app.initialized.PetsUI);return true end)
 check('Equip retains spawned pets',function()
  local result=app.localCall('Pet','equip',report.petIds[1]);assert(result.ok)
  app.syncData();require(R.Client.PetsUI).Open()
  for _,id in ipairs(report.petIds)do assert(app.data().petBag[id],id..' disappeared')end
  local count=0;for _ in pairs(app.data().petBag)do count+=1 end;assert(count==originalPetCount+3);return count
 end)
 check('Pet skins wear vanity and remove',function()
  app:addPetSkin('rosevalk',2);assert(app:wearPetSkin('rosevalk',report.petIds[1]).ok)
  assert(app.data().petSkinOn[report.petIds[1]]=='rosevalk')
  assert(app.localCall('Pet','skinvis',report.petIds[1],true).ok)
  assert(require(R.Shared.Pets).SkinHidden(app.data(),report.petIds[1]))
  app.openNative('PetSkin');assert(app.localCall('Pet','skinoff',report.petIds[1]).ok);return true
 end)
 check('Heroes level and skin',function()
  app:spawnUnit('lioness',3,80);assert(app.data().lv.lioness==80)
  app:setUnitSkin('lioness',true);assert(app.data().fskin.lioness=='frost_lioness')
  require(R.Client.TeamUI).Open();require(R.Client.TeamUI).OpenDetail('lioness')
  app.openCosmetics('lioness');return true
 end)
 check('Unit Skin OFF and ON',function()app:setUnitSkin('lioness',false);assert(not app.data().fskin.lioness);app:setUnitSkin('lioness',true);assert(app.data().fskin.lioness=='frost_lioness');return true end)
 check('Inventory via game shortcut',function()app:addUnitCopies('soulking',2);require(R.Client.InventoryUI).Open();assert(app.initialized.InventoryUI);return true end)
 check('Previously captured Bag callback',function()local n=app.navigationCount or 0;capturedBagOpen();assert((app.navigationCount or 0)>n,'Old Bag callback bypassed display data');return true end)
 check('Gear appearance keeps stats',function()
  app.navigate('Items','Gear');local key=app.rows()[1].key
  local ids=app:add('Gear',key,2);report.gearIds=ids
  local before=app.statsForHero(app.data(),'lioness')
  assert(app.localCall('Gear','equip','lioness',1,ids[1]).ok)
  assert(app.data().equip.lioness[1]==ids[1])
  local after=app.statsForHero(app.data(),'lioness')
  for _,k in ipairs({'hp','atk','interval','crit','sp','gain','dodge'})do assert(before[k]==after[k],k..' changed')end
  require(R.Client.Menus).OpenGear();return true
 end)
 check('Bot no level and friend boost',function()
  app:spawnBot('ripcookie670');assert(app.bot.level==nil);assert(app.friendPercent and app.friendPercent>=5)
  assert(app.nativeJoinTemplate,'Native Roblox join template not used')
  local original=app.friendChip.Parent:FindFirstChild('FriendBoostChip')
  local base=0
  if original and original.Visible then for _,v in ipairs(original:GetDescendants())do if v:IsA('TextLabel')then local n=v.Text:match('(%d+)%%');if n then base=tonumber(n);break end end end end
  app:updateFriendBoost();assert(app.friendPercent==base+5,'Friend bonus did not add 5%')
  app:inviteBot();assert(app.native.HasRequest())
  app:removeBot();assert(app.friendChip==nil);return true
 end)
 check('Bot auto ready and completion',function()
  app:spawnBot('ripcookie670');app:inviteBot();app.native.Answer(app.bot.id,true)
  assert(app.tradeState());task.wait(2.2);assert(app.tradeState().themReady)
  app.localCall('Trade','ready',true);task.wait(3.2);assert(app.lastTradeDone);assert(not app.tradeState());return true
 end)
 check('Persistence and hooks restore',function()
  local pet=report.petIds[2];app.localCall('Pet','equip',pet);app:setLayout('Mini')
  app:close();app=assert(loadstring(source))()
  assert(app.data().petBag[pet]);assert(app.data().petId==pet);assert(app.data().lv.lioness==80);assert(app.data().fskin.lioness=='frost_lioness');assert(app.layout=='Mini')
  require(R.Client.PetsUI).Open();return true
 end)

 check('Trade removes outgoing copies and receives incoming items once',function()
  app.options.quality='S';app.options.stars=5
  local pets=app:add('Pet','pet_dragon',2)
  local row=app.rows('Gear')[1];local gear=app:add('Gear',row.key,1)[1]
  local key='elemkey';if not require(R.Shared.Pets).Stack[key]then for k,d in pairs(require(R.Shared.Pets).Stack)do if d.field=='elemKeys'then key=k;break end end end
  app:add('Item',key,12)
  local stack=require(R.Shared.Pets).Stack[key];local before=app.data()[stack.field]
  local originalPets=0;for _ in pairs(app.data().petBag)do originalPets+=1 end
  app:openTrade('Local Bot')
  assert(app:offer('pet',pets[1],false).ok);assert(app:offer('gear',gear,false).ok)
  assert(app:offer('egg',key,false,7).ok)
  app:offer('pet',pets[2],true)
  app.tradeState().them.eggs={{k=key,n=2}}
  app:partnerReady();app.localCall('Trade','ready',true);task.wait(3.3)
  assert(app.lastTradeDone);assert(not app.data().petBag[pets[1]]);assert(not app.data().gear[gear])
  assert(app.data()[stack.field]==before-5)
  local afterPets=0;for _ in pairs(app.data().petBag)do afterPets+=1 end;assert(afterPets==originalPets)
  task.wait(.2);assert(app.data()[stack.field]==before-5)
  app.syncData();assert(not app.data().petBag[pets[1]]);assert(app.data()[stack.field]==before-5)
  return true
 end)
 check('Unit +5 cap hides Apply',function()
  app:spawnUnit('soulking',999,80)
  app.data().owned.soulking=4;app.data().dupes.soulking=1;app.save()
  assert(app.localCall('Level','dupe','soulking').ok)
  assert(app.data().owned.soulking==5 and app.data().dupes.soulking==0)
  app:spawnUnit('soulking',999,80);assert(app.data().dupes.soulking==0)
  require(R.Client.TeamUI).OpenDetail('soulking')
  assert(not app.nativeHud:FindFirstChild('ApplyDupe',true))
  return true
 end)
 check('Pet replaces appearance and keeps combat source',function()
  local before=app.statsForHero(app.data(),'lioness')
  local id=app:add('Pet','pet_dragon',1)[1];app.localCall('Pet','equip',id);task.wait(.3)
  local real,shown=app.realPet(),app.cosmeticPet()
  assert(real and real.root and not real.root.Visible,'Original pet was not hidden')
  assert(shown and shown.key=='pet_dragon' and shown.root.Visible)
  local after=app.statsForHero(app.data(),'lioness')
  for _,k in ipairs({'hp','atk','interval','crit','sp','gain','dodge'})do assert(before[k]==after[k],k)end
  return true
 end)
 check('Skin survives native form rebuild',function()
  local Field=require(R.Client.Field)
  app:setUnitSkin('lioness',true)
  local found=false
  for _,view in pairs(Field.views)do if view.side=='team'and view.key=='lioness'and view.root.Parent then
   view.skin=nil;Field.SetForm(view,view.evo)
   assert(view.skin=='frost_lioness'and view.img=='fskin_frost_lioness');found=true
  end end
  assert(found,'A live Lioness is needed for visual rebuild verification');return true
 end)
 check('Dupe clear groups restore real items and undo',function()
  for _,group in ipairs({'Units','Pet','Gear','Item','Skin'})do
   app:clearGroup(group)
   local _,n=app:dupeRows(group);assert(n==0,group..' was not cleared')
  end
  app:addUnitCopies('lioness',3);local _,n=app:dupeRows('Units');assert(n>0)
  app:clearGroup('Units');assert(select(2,app:dupeRows('Units'))==0)
  assert(app:undoClearGroup());assert(select(2,app:dupeRows('Units'))>0)
  app.navigate('Dupe');assert(app.gui.Window.Page:FindFirstChild('DupeList'))
  return true
 end)
 check('Native Shop Gift all products and checkout',function()
  local products=app:shopRows();assert(#products>20)
  app:openShop('skins');assert(app.modules.ShopUI.IsOpen())
  local row
  for _,p in ipairs(products)do if p.key=='tokens1'then row=p end end
  assert(row)
  app:openGift(row.gift.key)
  local gift=app.nativeHud:FindFirstChild('GiftWindow');assert(gift and gift.Visible and gift:FindFirstChild('GiftList',true))
  local prompt=app:purchase(row.id);prompt:step(3)
  assert(prompt.gui.Shade.Dialog.Size.X.Offset==456 and prompt.gui.Shade.Dialog.Size.Y.Offset==286)
  assert(prompt.gui.Shade.Dialog.PlusOffer)
  assert(prompt.gui.Shade.Dialog.PlusText.ZIndex>prompt.gui.Shade.Dialog.PlusOffer.ZIndex)
  assert(prompt:activate());assert(app.lastPurchase.id==row.id)
  assert(app.checkout.gui:GetAttribute('Phase')=='Completed')
  app.checkout:step(1);app.checkout:activate()
  local cancel=app:purchase(row.id);assert(cancel:cancel());assert(app.lastPurchaseCancelled)
  return #products
 end)
 check('Performance avoids hidden refreshes and batches writes',function()
  for _,n in ipairs(app.nativeHud:GetChildren())do if n:IsA('GuiObject')then n.Visible=false end end
  task.wait(.6);local refreshed=app.metrics.nativeRefreshes;local writes=app.metrics.writes
  app:batch(function()for _=1,100 do app:add('Pet','pet_dragon',1)end end)
  app.refreshNative();task.wait(.6)
  assert(app.metrics.nativeRefreshes==refreshed,'Hidden windows rebuilt')
  assert(app.metrics.writes-writes<=1,'Batch wrote multiple files')
  report.performance={batchAdds=100,batchWrites=app.metrics.writes-writes,hiddenWindowRefreshes=app.metrics.nativeRefreshes-refreshed,catalogPageSize=16}
  report.metrics=app.metrics
  return true
 end)
 check('Every Shop entry has a native Gift selector',function()
  for _,row in ipairs(app:shopRows())do
   app:openGift(row.gift.key)
   local head=app.nativeHud.GiftWindow:FindFirstChild('GiftName',true)
   assert(head and not head.Text:find('?',1,true),row.key..' missing gift name')
  end
  return #app:shopRows()
 end)
 check('Native Gift recipient completes locally',function()
  local row=app:shopRows('Bundle')[1]
  local target
  for _,p in ipairs(game.Players:GetPlayers())do if p~=game.Players.LocalPlayer then target=p;break end end
  assert(target,'Recipient required in the current server')
  local result=app:shopCall('pick',row.gift.key,target.UserId);assert(result.ok)
  local prompt=app:purchase(row.gift.id);prompt:step(3);assert(prompt:activate())
  assert(app.lastPurchase.gift.target==target.UserId)
  assert(app.checkout.gui:GetAttribute('Phase')=='Completed')
  app.checkout:step(1);app.checkout:activate()
  return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app and app.close then
 pcall(app.close,app)
 local connected=0;for _,c in ipairs(app.connections)do if c.Connected then connected+=1 end end
 report.checks['Close disconnects owned listeners']={ok=connected==0,result=tostring(connected)}
end
if backup then writefile(path,backup)else writefile(path,'{}')end
report.restoredTestSettings=true;flush()



