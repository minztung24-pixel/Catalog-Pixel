local env=getgenv()
assert(not env.CatalogPixelTesting,'A Catalog test is already running')
env.CatalogPixelTesting=true
local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local P=game.Players.LocalPlayer
local path='CatalogPixel-v2-'..P.UserId..'.json'
local prior=env.APLPreview;if prior then prior:close()end
local backup=readfile(path)
local backupCopy=isfile(path..'.backup')and readfile(path..'.backup')or nil
writefile(path..'.pre235-backup',backup)
writefile(path..'.pre235-backup-meta',H:JSONEncode({hasBackup=backupCopy~=nil,backup=backupCopy}))
local sourceCache=env.CatalogPixelSources
local infoCache=env.CatalogPixelShopInfo and H:JSONDecode(H:JSONEncode(env.CatalogPixelShopInfo))
local avatarCache=env.CatalogPixelAvatars and H:JSONDecode(H:JSONEncode(env.CatalogPixelAvatars))
local report={checks={}}
local app
local function flush()writefile('pixel235-test.json',H:JSONEncode(report))end
local function check(name,fn)local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v)};flush()end
local function fire(b)local n=0;assert(b);for _,c in ipairs(getconnections(b.Activated))do if c.Function then c.Function();n+=1 end end;assert(n>0)end
local function clone(v)if type(v)~='table'then return v end;local n={};for k,x in pairs(v)do n[k]=clone(x)end;return n end
local function same(a,b)if type(a)~=type(b)then return false end;if type(a)~='table'then return a==b end;for k,v in pairs(a)do if not same(v,b[k])then return false end end;for k in pairs(b)do if a[k]==nil then return false end end;return true end
local function read()return H:JSONDecode(readfile(path))end
local ok,err=xpcall(function()
 app=assert(loadstring(readfile('pixel235.lua')))();report.version=app.version
 check('Trade shows live shared bot status and Remove clears it',function()
  app.navigate('Trade');local page=app.gui.Window.Page
  page.TradeBotUsername.Text='tapzl12';fire(page.TradeBotJoin)
  assert(page.TradeBotStatus.Text=='@tapzl12 · +5% · available in Gift')
  fire(page.TradeBotRemove);assert(page.TradeBotStatus.Text=='No bot joined'and not app.friendChip)
  return true
 end)
 check('Resolved bot avatar loads in Gift and survives row replacement',function()
  app:spawnBot('tapzl12');local bot=app.bot
  local row=app:shopRows('Pass')[1];app:openGift(row.gift.key)
  for _=1,50 do if bot.avatarImage then break end;task.wait(.2)end
  assert(bot.avatarId and bot.avatarImage,'Account thumbnail did not resolve')
  report.avatarImage=bot.avatarImage;report.avatarId=bot.avatarId
  for _=1,5 do
   app:openGift(row.gift.key)
   local avatar=assert(app.nativeHud.GiftWindow:FindFirstChild('GiftRow_-100',true)).Avatar
   assert(avatar.Image==bot.avatarImage)
   avatar.Image='rbxthumb://type=AvatarHeadShot&id=-100&w=48&h=48'
   task.wait()
   assert(avatar.Image==bot.avatarImage,'Native refill replaced the avatar')
  end
  local avatar=app.nativeHud.GiftWindow:FindFirstChild('GiftRow_-100',true).Avatar
  local list=app.nativeHud.GiftWindow:FindFirstChild('GiftList',true)
  list.CanvasPosition=Vector2.new(0,math.max(0,list.AbsoluteCanvasSize.Y-list.AbsoluteSize.Y))
  task.wait(.1)
  local loaded,loadError=pcall(game:GetService('ContentProvider').PreloadAsync,game:GetService('ContentProvider'),{avatar},function(_,status)report.avatarLoadStatus=tostring(status)end)
  report.avatarPreload=loaded;report.avatarPreloadError=tostring(loadError)
  for _=1,65 do
   local current=app.nativeHud.GiftWindow:FindFirstChild('GiftRow_-100',true)
   if current then avatar=current.Avatar end
   list.CanvasPosition=Vector2.new(0,math.max(0,list.AbsoluteCanvasSize.Y-list.AbsoluteSize.Y))
   if avatar.Parent and avatar.Image==bot.avatarImage and avatar.IsLoaded then break end
   task.wait(.15)
  end
  assert(avatar.IsLoaded,'Avatar URI did not load')
  report.avatarLoaded=true;app:removeBot();return true
 end)
 check('Every Game Pass keeps native art in Buy and Gift prompts',function()
  local Assets=require(R.Client.Assets)
  local infos=env.CatalogPixelShopInfo
  for _,row in ipairs(app:shopRows('Pass'))do
   infos[row.id]={Name=row.name,PriceInRobux=row.price,IconImageAssetId=123}
   infos[row.gift.id]={Name=row.name..' Gift',PriceInRobux=row.price,IconImageAssetId=456}
   for _,gift in ipairs({false,true})do
    if gift then app:spawnBot('tapzl12');app:openGift(row.gift.key);assert(app:shopCall('pick',row.gift.key,-100).ok)end
    local p=app:purchase(gift and row.gift.id or row.id)
    assert(p.gui.Shade.Dialog.Icon.Image==Assets.Id(row.def.art),row.key..' uses metadata icon')
    p:cancel()
   end
  end
  app:removeBot();return true
 end)
 check('Late Game Pass metadata cannot flash a different checkout icon',function()
  local row=app:shopRows('Pass')[1];env.CatalogPixelShopInfo[row.id]=nil
  local p=app:purchase(row.id);local expected=require(R.Client.Assets).Id(row.def.art)
  local changed=false;local c=p.gui.Shade.Dialog.Icon:GetPropertyChangedSignal('Image'):Connect(function()if p.gui.Shade.Dialog.Icon.Image~=expected then changed=true end end)
  for _=1,30 do if env.CatalogPixelShopInfo[row.id]then break end;task.wait(.1)end
  assert(p.gui.Shade.Dialog.Icon.Image==expected and not changed)
  c:Disconnect();p:cancel();return true
 end)
 check('Hero Gear switch creates current slots for all four live cards',function()
  app:setTeamGearPreset(true);app:setGearCards(true);app:updateGearCards()
  local rows=app.gearCardRows();assert(#rows==4,'Expected four hero cards, got '..#rows)
  for _,root in ipairs(rows)do
   for slot=1,2 do
    local cell=assert(root:FindFirstChild('Slot'..slot),'Missing slot')
    local hero=cell:GetAttribute('Hero');local id=app.data().equip[hero][slot]
    assert(cell:GetAttribute('GearId')==id and cell:GetAttribute('GearType')==app.data().gear[id].t)
    assert(cell.Position.X.Offset==4+(slot-1)*64 and cell.Size.X.Offset==58)
   end
   assert(not root.Parent.GearRow.Visible)
  end
  return true
 end)
 check('Gear icons refresh on item changes and native card rebuilds without changing stats',function()
  local hero=app.data().team[1];local before=clone(app.statsForHero(app.data(),hero))
  local key=app.rows('Gear')[1].key;app:setTeamGearType(1,key);app:updateGearCards()
  for _,root in ipairs(app.gearCardRows())do assert(root.Slot1:GetAttribute('GearType')==key)end
  local ui=require(R.Client.UI);ui.RebuildCards();app:updateGearCards()
  assert(#app.gearCardRows()==4)
  assert(same(before,app.statsForHero(app.data(),hero)),'Combat statistics changed')
  local roots=app.gearCardRows();app:setGearCards(false)
  assert(#app.gearCardRows()==0)
  for _,root in ipairs(roots)do assert(not root.Parent)end
  return true
 end)
 check('Gear card display remains stable with no repeated cell allocation',function()
  app:setGearCards(true);app:updateGearCards()
  local cells={};for _,root in ipairs(app.gearCardRows())do cells[root]=root.Slot1 end
  for _=1,20 do app:updateGearCards()end
  for root,cell in pairs(cells)do assert(root.Slot1==cell)end
  app.navigate('Items','Gear');assert(app.gui.Window.Page.Selection:FindFirstChild('GearCardsToggle',true))
  return true
 end)
 check('Add Spawn and settings are durable immediately with a matching backup',function()
  local pet=app:add('Pet','pet_dragon',1)[1]
  assert(read().patch.petBag[pet])
  local gear=app:add('Gear',app.rows('Gear')[1].key,1)[1];assert(read().patch.gear[gear])
  local key;for k,d in pairs(app.itemDefinitions)do if d.field=='elemKeys'then key=k;break end end
  assert(key,'Elemental Key missing from native item definitions')
  app:add('Item',key,20);assert(read().patch.elemKeys==app.data().elemKeys)
  app:spawnUnit('soulking',5,80);assert(read().patch.lv.soulking==80)
  app:setGearCards(true);assert(read().showTeamGearCards)
  assert(same(read(),H:JSONDecode(readfile(path..'.backup'))))
  report.persistedPet=pet;report.persistedGear=gear;return true
 end)
 check('Fresh module cache reload restores inventory and settings without Open Bag',function()
  local pet,gear=report.persistedPet,report.persistedGear
  local held=app.data().elemKeys
  app:close();env.CatalogPixelSources={}
  app=assert(loadstring(readfile('pixel235.lua')))()
  assert(app.data().petBag[pet]and app.data().gear[gear]and app.data().elemKeys==held)
  assert(app.settings.showTeamGearCards and app.data().lv.soulking==80)
  local window=app.nativeHud:FindFirstChild('Inventory');assert(not window or not window.Visible,'Reload opened inventory')
  return true
 end)
 check('Corrupt primary settings recover from the last complete backup',function()
  local pet=report.persistedPet;app:close();writefile(path,'{incomplete')
  app=assert(loadstring(readfile('pixel235.lua')))()
  assert(app.recoveredSettings and app.data().petBag[pet]and app.settings.showTeamGearCards)
  assert(app:checkpoint()and read().schema==2)
  return true
 end)
 check('Closed app callbacks cannot overwrite the current session save',function()
  local stale=app;app:close();app=assert(loadstring(readfile('pixel235.lua')))()
  local before=readfile(path);stale.settings.partner='stale test';stale.save(true);stale.flushSave()
  assert(readfile(path)==before)
  return true
 end)
 check('Batch additions still produce one logical write',function()
  app:checkpoint();local before=app.metrics.writes
  app:batch(function()for _=1,100 do app:add('Pet','pet_dragon',1)end end)
  assert(app.metrics.writes-before==1)
  return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close()end
writefile(path,backup)
if backupCopy then writefile(path..'.backup',backupCopy)elseif isfile(path..'.backup')then delfile(path..'.backup')end
env.CatalogPixelSources=sourceCache;env.CatalogPixelShopInfo=infoCache;env.CatalogPixelAvatars=avatarCache
report.restoredTestSettings=true
env.CatalogPixelTesting=nil
flush()
