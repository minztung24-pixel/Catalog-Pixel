local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
local old=getgenv().APLPreview;if old then old:close()end
local backup=isfile(path)and readfile(path)or nil
local report={checks={}}
local function flush()writefile('pixel23-test.json',H:JSONEncode(report))end
local function check(name,fn)local ok,result=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(result)};flush()end
local app
local ok,err=xpcall(function()
 local f,e=loadstring(readfile('pixel23.lua'));assert(f,e);app=f();report.version=app.version;flush()
 local Pets=require(R.Shared.Pets)
 local hero=app.data().team[1]or next(app.data().owned)
 check('Native catalog includes resources and shop vouchers, excludes units',function()
  local defs=app.itemDefinitions
  assert(defs.ore and defs.crest and defs.revive)
  local scrolls,vouchers=0,0
  for k,d in pairs(defs)do if d.subkey then scrolls+=1 end;if d.voucher then vouchers+=1 end end
  assert(scrolls>0 and vouchers>0)
  for _,d in pairs(Pets.UnitStacks)do assert(not defs[d.key],'Fighter stack duplicated in Item')end
  app.navigate('Items','Item');report.itemCount=#app.rows();return scrolls..' scrolls; '..vouchers..' vouchers'
 end)
 check('Resource quantities persist without opening Inventory',function()
  local n=app.data().ore or 0;app:add('Item','ore',7);assert(app.data().ore==n+7)
  app.syncData();assert(app.data().ore==n+7)
  local scroll;for k,d in pairs(app.itemDefinitions)do if d.subkey then scroll=k;break end end
  local d=app.itemDefinitions[scroll];local before=(app.data()[d.field]or{})[d.subkey]or 0
  app:add('Item',scroll,3);app.syncData();assert(app.data()[d.field][d.subkey]==before+3);return true
 end)
 check('Gear then Heroes and native shortcut stay usable',function()
  app.options.quality='X';app.options.gearLevel=10;app:add('Gear','eq_sb_cannon',2)
  app.openNative('Gear');app.openNative('Units');assert(app.nativeHud.Team.Visible)
  require(R.Client.Menus).OpenGear();require(R.Client.TeamUI).Open();assert(app.nativeHud.Team.Visible)
  assert(not app.nativeHud.Gear.Visible);return true
 end)
 check('Gear pair replaces both visual slots without stat changes; OFF restores',function()
  local H=require(R.Shared.Meta);local before=H.FighterStats(require(R.Client.PlayerData).Get(),hero)
  local prior=H and app.data().equip[hero];local priorJson=H and game.HttpService:JSONEncode(prior or{})
  app:setGearPreset(hero,false);priorJson=game.HttpService:JSONEncode(app.data().equip[hero]or{})
  app:setGearPreset(hero,true)
  local ids=app.data().equip[hero]
  assert(app.data().gear[ids[1]].t=='eq_sb_cannon'and app.data().gear[ids[2]].t=='eq_wb_carapace')
  assert(app.data().gear[ids[1]].l==10 and app.data().gear[ids[2]].l==10)
  local after=app.statsForHero(app.data(),hero)
  for _,key in ipairs({'hp','atk'})do assert(before[key]==after[key],'Combat stat changed: '..key)end
  app:setGearPreset(hero,false);assert(game.HttpService:JSONEncode(app.data().equip[hero]or{})==priorJson);return true
 end)
 check('Independent pins retain count while copies grow and clamp to capacity',function()
  for _,kind in ipairs({'Pet','Gear'})do
   local key=kind=='Pet'and'pet_dragon'or'eq_sb_cannon'
   app.options.quality='S';app:add(kind,key,3)
   local _,cap,actual=app:storageValue(kind)
   app:setStoragePin(kind,true,89);app:add(kind,key,2)
   local shown,limit,total=app:storageValue(kind);assert(shown==math.min(89,cap)and total==actual+2)
   app:setStoragePin(kind,true,100000);assert(app:storageValue(kind)==cap)
   app:setStoragePin(kind,false);assert(app:storageValue(kind)==total)
  end
  return true
 end)
 check('Native storage headers obey pins and FULL state',function()
  app:setStoragePin('Gear',true,89);app.openNative('Gear');app:setStoragePin('Pet',true,11);app.openNative('Pet');task.wait(.3)
  local gear,pet
  for _,n in ipairs(app.nativeHud:GetDescendants())do if n:IsA('TextLabel')then
   if n.Text:match('^BAG%s+89%s*/')then gear=n end
   if n.Text:match('^PET STORAGE%s+11%s*/')then pet=n end
  end end
  assert(gear and pet,'Pinned headers missing');assert(not gear.Text:find('FULL',1,true))
  local _,cap=app:storageValue('Gear');app:setStoragePin('Gear',true,cap);assert(gear.Text:find('FULL!',1,true))
  app:setStoragePin('Gear',true,89);assert(not gear.Text:find('FULL',1,true));return true
 end)
 check('Clear selected pet keeps other types and original items; undo works',function()
  local other;for k in pairs(Pets.Defs)do if k~='pet_dragon'then other=k;break end end
  local ids=app:add('Pet',other,2);app:add('Pet','pet_dragon',2)
  app:clearType('Pet','pet_dragon')
  for _,id in ipairs(ids)do assert(app.data().petBag[id])end
  local rows=app:dupeRows('Pet');for _,row in ipairs(rows)do assert(row.key~='pet_dragon')end
  assert(app:undoClearGroup());local found=false;for _,row in ipairs(app:dupeRows('Pet'))do if row.key=='pet_dragon'then found=true end end;assert(found);return true
 end)
 check('Clear selected unit retains other unit copies',function()
  app:addUnitCopies('soulking',7);app:addUnitCopies('lioness',6)
  local field=Pets.UnitStacks.lioness.field;local keep=app.data()[field]
  app:clearType('Units','soulking');assert(app.data()[field]==keep)
  for _,row in ipairs(app:dupeRows('Units'))do assert(row.key~='soulking')end
  assert(app:undoClearGroup());return true
 end)
 check('Clear selected Gear restores slots and retains the other gear type',function()
  app:setGearPreset(hero,false);app:setGearPreset(hero,true)
  local carapace=app.data().equip[hero][2]
  app:clearType('Gear','eq_sb_cannon');assert(app.data().gear[carapace])
  for _,row in ipairs(app:dupeRows('Gear'))do assert(row.key~='eq_sb_cannon')end
  assert(not app.settings.gearPresets[hero]);assert(app:undoClearGroup())
  assert(app.settings.gearPresets[hero]);app:setGearPreset(hero,false);return true
 end)
 check('Selection offers clear current and clear group; Dupe rows have icons',function()
  app.navigate('Items','Gear');local selection=app.gui.Window.Page.Selection
  assert(selection:FindFirstChild('ClearSelectedType',true)and selection:FindFirstChild('ClearCategory',true))
  assert(selection:FindFirstChild('StorageDisplayToggle',true)and selection:FindFirstChild('GearPresetToggle',true))
  app.navigate('Dupe');local list=app.gui.Window.Page.DupeList
  app:spawnUnit(hero,1,80);app:refreshDupePage()
  list=app.gui.Window.Page.DupeList
  for _,n in ipairs(list:GetChildren())do if n:IsA('Frame')then assert(n:FindFirstChild('CatalogIcon'))end end
  app.navigate('Items','Item')
  for _,n in ipairs(app.gui.Window.Page.Catalog:GetDescendants())do if n:IsA('TextLabel')then assert(not n.Text:match('^[×x]1$'))end end
  return true
 end)
 check('Buy item dimensions, aligned wallet, Plus above Buy and hover colors',function()
  app:applyShopBalance(6380);app:setShopPlus(false)
  local p=app:purchase(3736830247);p:step(3);local d=p.gui.Shade.Dialog
  assert(d.Title.Text=='Buy item'and d.Title.TextSize==24)
  assert(d.Balance.TextSize==18 and d.BalanceIcon.Position.Y.Offset+d.BalanceIcon.Size.Y.Offset/2==d.Balance.Position.Y.Offset+d.Balance.Size.Y.Offset/2)
  assert(d.PlusOffer.Position.Y.Offset>d.Buy.Position.Y.Offset)
  if type(getconnections)=='function'then
   for _,node in ipairs({d.Close,d.PlusOffer,d.Buy})do
    local before=node.BackgroundColor3
    for _,c in ipairs(getconnections(node.MouseEnter))do if c.Function then c.Function()end end
    assert(node.BackgroundTransparency==0,'No hover fill')
    for _,c in ipairs(getconnections(node.MouseLeave))do if c.Function then c.Function()end end
   end
  end
  p:cancel();app:setShopPlus(true)
  p=app:purchase(3736830247);p:step(3);d=p.gui.Shade.Dialog
  assert(d.DiscountToggle.Position.Y.Offset<d.Buy.Position.Y.Offset)
  assert(p:toggleDiscount());assert(d.DiscountToggle.Position.Y.Offset+d.DiscountToggle.Size.Y.Offset<d.Buy.Position.Y.Offset)
  assert(p:toggleDiscount());p:cancel();return true
 end)
 check('Settings survive reopening',function()
  app:close();app=assert(loadstring(readfile('pixel23.lua')))()
  assert(app.settings.storagePins.Gear.on and app:storageValue('Gear')==89)
  return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close()end
if backup then writefile(path,backup)else delfile(path)end
report.restoredTestSettings=true;flush()
