local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
local prior=getgenv().APLPreview;if prior then prior:close()end
local backup=isfile(path)and readfile(path)or nil
local report={checks={}}
local app
local function flush()writefile('pixel231-test.json',H:JSONEncode(report))end
local function check(name,fn)local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v)};flush()end
local function json(v)return H:JSONEncode(v)end
local function slots(hero)local s=app.data().equip[hero]or{};return {s[1]or'',s[2]or''}end
local function fire(button)
 assert(button and button.Interactable~=false,'Button is missing or disabled')
 local count=0
 for _,c in ipairs(getconnections(button.Activated))do if c.Function then c.Function();count+=1 end end
 assert(count>0,'Activated callback missing')
end
local ok,err=xpcall(function()
 local f,e=loadstring(readfile('pixel231.lua'));assert(f,e);app=f();report.version=app.version;flush()
 app:setTeamGearPreset(false)
 app:clearGroup('Gear');app:clearGroup('Pet')
 local realGear={};for id in pairs(app.data().gear)do realGear[id]=true end
 app.options.quality='X';app.options.gearLevel=10
 app:add('Gear','eq_sb_cannon',3);app:add('Gear','eq_wb_carapace',106)
 app.options.quality='S';app:add('Pet','pet_dragon',106)
 app.initNative('Menus');app.initNative('PetsUI')
 local gearHead
 for _,n in ipairs(app.nativeHud.Gear:GetDescendants())do if n:IsA('TextLabel')and n.Position==UDim2.fromOffset(34,50)then gearHead=n;break end end
 local petHead=app.nativeHud.Pets:FindFirstChild('PetBar',true)
 assert(gearHead and petHead)
 report.initialGearHeader=gearHead.Text;report.initialPetHeader=petHead.Text
 -- Let the registration queue run before either empty header gets its first value.
 task.wait(.2)
 check('Cold-created Gear header pins on first open after idle',function()
  assert(report.initialGearHeader=='','Fixture must begin with an empty Gear header')
  app:setStoragePin('Gear',true,89);app.openNative('Gear');task.wait(.2)
  assert(gearHead.Text:match('^BAG 89 / 100'),gearHead.Text)
  assert(not gearHead.Text:find('FULL',1,true))
  assert(gearHead.TextColor3==app.modules.UIKit.C.dim)
  local shown,cap,actual=app:storageValue('Gear');assert(shown==89 and actual>cap)
  app:add('Gear','eq_sb_cannon',2);app.refreshNative();task.wait(.2)
  assert(gearHead.Text:match('^BAG 89 / 100'));return actual
 end)
 check('Cold-created Pet header pins; index remains native',function()
  app:setStoragePin('Pet',true,53);app.openNative('Pet');task.wait(.2)
  assert(petHead.Text:match('^PET STORAGE%s+53 / 100'),petHead.Text)
  local _,cap,total=app:storageValue('Pet');assert(total>cap)
  app.initNative('PetsUI').Open(nil,nil,'index');task.wait(.1)
  assert(petHead.Text:match('^COLLECTED'),petHead.Text)
  app:setStoragePin('Pet',true,52);assert(petHead.Text:match('^COLLECTED'))
  app.openNative('Pet');task.wait(.1);assert(petHead.Text:match('^PET STORAGE%s+52 / 100'))
  return total
 end)
 check('Pin clamps and FULL colors follow shown count; OFF restores overflow',function()
  for _,kind in ipairs({'Gear','Pet'})do
   local head=kind=='Gear'and gearHead or petHead
   local _,cap,actual=app:storageValue(kind)
   app:setStoragePin(kind,true,99999);assert(app:storageValue(kind)==cap)
   assert(head.TextColor3==app.modules.UIKit.C.red)
   if kind=='Gear'then assert(head.Text:find('FULL!',1,true))end
   app:setStoragePin(kind,false);assert(app:storageValue(kind)==actual)
   assert(head.Text:find(tostring(actual)..' / '..cap,1,true),head.Text)
   app:setStoragePin(kind,true,89);assert(head.TextColor3~=app.modules.UIKit.C.red)
  end
  return true
 end)
 local team=table.clone(app.data().team)
 assert(#team==4,'Four equipped heroes are required for this fixture')
 local active={};for _,hero in ipairs(team)do active[hero]=true end
 local outsider;for hero in pairs(app.data().owned)do if not active[hero]then outsider=hero;break end end;assert(outsider)
 local oldSlots={};for hero in pairs(app.data().owned)do oldSlots[hero]=slots(hero)end
 local before={};for _,hero in ipairs(team)do before[hero]=app.statsForHero(app.data(),hero)end
 check('Equip ON replaces both slots for exactly four current heroes',function()
  app:setGearPreset(outsider,true)
  app:setTeamGearPreset(true)
  local count=0;local unique={}
  for hero,preset in pairs(app.settings.gearPresets)do
   assert(active[hero],'Outside hero got the team preset');count+=1
   for i,key in ipairs({'eq_sb_cannon','eq_wb_carapace'})do
    local id=app.data().equip[hero][i];local g=app.data().gear[id]
    assert(g and g.t==key and g.l==10 and require(R.Shared.Equip).Grade(g).id=='X')
    assert(not unique[id],'A gear copy is worn by two heroes');unique[id]=true
   end
   local after=app.statsForHero(app.data(),hero)
   for _,k in ipairs({'hp','atk','interval','crit','sp','gain','dodge'})do assert(before[hero][k]==after[k],k..' changed')end
  end
  assert(count==4);assert(json(slots(outsider))==json(oldSlots[outsider]));return count
 end)
 check('Changing team restores outgoing hero and equips incoming hero',function()
  local nextTeam=table.clone(team);nextTeam[1]=outsider
  local count=0;for _ in pairs(app.data().gear)do count+=1 end
  app.localCall('SetTeam',nextTeam)
  assert(not app.settings.gearPresets[team[1]]and app.settings.gearPresets[outsider])
  assert(json(slots(team[1]))==json(oldSlots[team[1]]))
  app.localCall('SetTeam',team)
  assert(app.settings.gearPresets[team[1]]and not app.settings.gearPresets[outsider])
  local after=0;for _ in pairs(app.data().gear)do after+=1 end;assert(after==count,'Team swaps created extra gear copies')
  return true
 end)
 check('Equip OFF restores previous slots for all four heroes',function()
  app:setTeamGearPreset(false)
  assert(not next(app.settings.gearPresets))
  for _,hero in ipairs(team)do assert(json(slots(hero))==json(oldSlots[hero]),hero)end
  return true
 end)
 check('Dupe row click exposes Clear selected; exact 106 copies removed',function()
  app:clearGroup('Gear')
  app:add('Gear','eq_sb_cannon',3);app:add('Gear','eq_wb_carapace',106)
  app.navigate('Dupe');app:selectDupe('Gear','eq_sb_cannon')
  local page=app.gui.Window.Page
  fire(page.DupeList.Dupe_eq_wb_carapace.SelectRow)
  local group,key,n=app:dupeSelection();assert(group=='Gear'and key=='eq_wb_carapace'and n==106)
  page=app.gui.Window.Page;assert(page.DupeSelectedSummary.Text:find('106',1,true))
  fire(page.ClearDupeSelected)
  local cannon=0
  for _,row in ipairs(app:dupeRows('Gear'))do assert(row.key~='eq_wb_carapace');if row.key=='eq_sb_cannon'then cannon=row.n end end
  assert(cannon==3)
  for id in pairs(realGear)do assert(app.data().gear[id],'A genuine gear piece was removed')end
  assert(not app.gui.Window.Page.ClearDupeSelected.Interactable)
  assert(app:undoClearGroup());app:selectDupe('Gear','eq_wb_carapace');assert(select(3,app:dupeSelection())==106)
  return true
 end)
 check('Clearing a team preset row disables preset without recreating copies',function()
  app:setTeamGearPreset(true);app:selectDupe('Gear','eq_wb_carapace');app:clearSelectedDupe()
  assert(not app.settings.teamGearPreset)
  app.syncData();app.save()
  for _,row in ipairs(app:dupeRows('Gear'))do assert(row.key~='eq_wb_carapace')end
  assert(app:undoClearGroup());assert(app.settings.teamGearPreset)
  local n=0;for _ in pairs(app.settings.gearPresets)do n+=1 end;assert(n==4);app:setTeamGearPreset(false)
  return true
 end)
 check('Selected row cleanup also works in Pet, Units, Item and Skin',function()
  local cases={{group='Pet',kind='Pet',key='pet_dragon'}, {group='Units',key='soulking'}, {group='Item',kind='Item',key='ore'}, {group='Skin',kind='PetSkin',key='rosevalk',row='psk_rosevalk'}}
  for _,c in ipairs(cases)do
   if c.kind then app:add(c.kind,c.key,2)else app:addUnitCopies(c.key,2)end
   app:selectDupe(c.group,c.row or c.key);assert(app:clearSelectedDupe())
   for _,row in ipairs(app:dupeRows(c.group))do assert(row.key~=(c.row or c.key),c.group)end
   assert(app:undoClearGroup())
  end
  return true
 end)
 check('Pins and four-hero preset survive reload; owned listeners disconnect',function()
  app:setTeamGearPreset(true);app:setStoragePin('Gear',true,89);app:setStoragePin('Pet',true,53)
  app:close();for _,c in ipairs(app.connections)do assert(not c.Connected)end
  app=assert(loadstring(readfile('pixel231.lua')))()
  assert(app.settings.teamGearPreset);local n=0;for _ in pairs(app.settings.gearPresets)do n+=1 end;assert(n==4)
  app.openNative('Gear');app.openNative('Pet');task.wait(.2)
  local gear,pet
  for _,node in ipairs(app.nativeHud:GetDescendants())do if node:IsA('TextLabel')then
   if node.Text:match('^BAG 89 /')then gear=node end
   if node.Text:match('^PET STORAGE%s+53 /')then pet=node end
  end end
  assert(gear and pet);return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close()end
if backup then writefile(path,backup)else delfile(path)end
report.restoredTestSettings=true;flush()
