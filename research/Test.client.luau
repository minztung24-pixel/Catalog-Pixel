local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
local prior=getgenv().APLPreview;if prior and prior.close then prior:close()end
local capturedBagOpen=require(R.Client.InventoryUI).Open
local backup=isfile(path)and readfile(path)or nil
local report={started=true,checks={}}
local function flush()writefile('pixel21-test.json',H:JSONEncode(report))end
flush()
local app
local ok,err=xpcall(function()
 local source=readfile('pixel21.lua');local f,e=loadstring(source);assert(f,e);app=f();report.version=app.version;flush()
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
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app and app.close then pcall(app.close,app)end
if backup then writefile(path,backup)else writefile(path,'{}')end
report.restoredTestSettings=true;flush()
