local H=game:GetService('HttpService')
local R=game.ReplicatedStorage
local P=game.Players.LocalPlayer
local Pets=require(R.Shared.Pets)
local path='CatalogPixel-v2-'..P.UserId..'.json'
local previous=getgenv().APLPreview;if previous then previous:close()end
local backup=isfile(path)and readfile(path)or nil
local cache=getgenv().CatalogPixelSources or{};getgenv().CatalogPixelSources=cache
local cachedPet=cache[R.Client.PetView]
cache[R.Client.PetView]='task.wait(.4)\n'..(cachedPet or decompile(R.Client.PetView))
local report={checks={}}
local app
local function flush()writefile('pixel237-prior-test.json',H:JSONEncode(report))end
local function check(name,fn)local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v)};flush()end
local function count(t)local n=0;for _ in pairs(t or{})do n+=1 end;return n end
local function fire(b)
 assert(b and b.Interactable~=false,'Button missing or disabled')
 local n=0;for _,c in ipairs(getconnections(b.Activated))do if c.Function then c.Function();n+=1 end end;assert(n>0)
end
local function action(name)
 for _,n in ipairs(app.gui.Window.Page.Selection:GetDescendants())do if n:IsA('TextButton')and n.Text==name then return n end end
 error('Missing action '..name)
end
local function field(key)return assert(app.gui.Window.Page.Selection:FindFirstChild('Amount_'..key,true))end
local function preset(key,value)return assert(app.gui.Window.Page.Selection:FindFirstChild('Preset_'..key..'_'..value,true))end
local function skinKey(name)
 for key,d in pairs(Pets.Skins)do if d.name:lower()==name:lower()then return key end end
 error('Native skin missing '..name)
end
local function shownCount()
 local real=app.realPet();local parent=real and real.root.Parent;assert(parent)
 local visible=0;local own=0
 for _,n in ipairs(parent:GetDescendants())do
  if n:IsA('GuiObject')and n.Name=='Pet'and n:FindFirstChild('Body')and n:FindFirstChild('Sprite',true)then
   if n.Visible then visible+=1 end
   if n:GetAttribute('CatalogPixelCosmetic')then own+=1 end
  end
 end
 return visible,own
end
local ok,err=xpcall(function()
 local f,e=loadstring(readfile('pixel237.lua'));assert(f,e);app=f();report.version=app.version;flush()
 check('Cold pet initialization has one visible cosmetic, including legacy cleanup',function()
  -- Saved pet state schedules its first render while the injected native load yields.
  local id=app.data().petId
  if id then for _=1,4 do task.spawn(function()app.localCall('Pet','equip',id)end)end end
  task.wait(.85)
  local visible,own=shownCount();assert(visible==1 and own==1,'Visible pets='..visible..', owned views='..own)
  assert(not app.realPet().root.Visible);return true
 end)
 check('Bag presets and Heroes 1/5 update independent fields without spawning',function()
  app.navigate('Units')
  local key=app.rows()[1].key;local d=Pets.UnitStacks[key];assert(d)
  local before=app.data()[d.field]or 0;local oldHeroes=app.options.spawnAmount
  for _,n in ipairs({1,10,20,50,70,100})do fire(preset('bagAmount',n));assert(field('bagAmount').Text==tostring(n));assert(app.options.bagAmount==n)end
  assert(app.options.spawnAmount==oldHeroes and(app.data()[d.field]or 0)==before)
  for _,n in ipairs({1,5})do fire(preset('spawnAmount',n));assert(field('spawnAmount').Text==tostring(n))end
  assert(not app.gui.Window.Page.Selection:FindFirstChild('Preset_spawnAmount_10',true))
  assert(app.options.bagAmount==100)
  fire(action('Add to Bag'));assert(app.data()[d.field]==before+100)
  field('bagAmount').Text='37';fire(action('Add to Bag'));assert(app.data()[d.field]==before+137)
  return true
 end)
 check('Pet Gear Item and Skin presets feed the existing Add or Spawn action',function()
  local cases={{kind='Pet',button='Spawn Pets'},{kind='Gear',button='Spawn Gear'},{kind='Item',button='Add to Bag'},{kind='PetSkin',button='Add Skin'}}
  for _,c in ipairs(cases)do
   app.navigate('Items',c.kind)
   local row=app.rows()[1];local d=c.kind=='PetSkin'and Pets.Stack['psk_'..row.key]or c.kind=='Item'and app.itemDefinitions[row.key]
   local function copies()
    if d then local v=app.data()[d.field];return d.subkey and(v or{})[d.subkey]or v or 0 end
    return count(c.kind=='Pet'and app.data().petBag or app.data().gear)
   end
   local before=copies()
   for _,n in ipairs({1,10,20,50,70,100})do fire(preset('amount',n));assert(field('amount').Text==tostring(n));assert(copies()==before,'Preset spawned copies')end
   fire(preset('amount',10));fire(action(c.button));assert(copies()==before+10,c.kind..' action ignored preset')
   for _,window in ipairs({'Inventory','Gear','Pets'})do local node=app.nativeHud:FindFirstChild(window);assert(not node or not node.Visible,'Preset/add opened '..window)end
  end
  return true
 end)
 check('Preset controls fit Mini and Full and retain selection scrolling',function()
  for _,layout in ipairs({'Mini','Full'})do
   app:setLayout(layout);app.navigate('Items','Pet')
   local list=app.gui.Window.Page.Selection;list.CanvasPosition=Vector2.new(0,30)
   local position=list.CanvasPosition
   fire(preset('amount',70));assert(list.CanvasPosition==position)
   for _,n in ipairs({1,10,20,50,70,100})do local b=preset('amount',n);assert(b.Size.X.Offset>0 and b.Position.X.Offset+b.Size.X.Offset<=b.Parent.Size.X.Offset+.01)end
   assert(tonumber(field('amount').Text)==70)
  end
  return true
 end)
 check('Team preset toggles X and S for eight pieces without changing combat stats',function()
  local heroes=table.clone(app.data().team);local before={}
  for _,hero in ipairs(heroes)do before[hero]=app.statsForHero(app.data(),hero)end
  app:setTeamGearPreset(false);app:setTeamGearType(1,'eq_sb_cannon');app:setTeamGearType(2,'eq_wb_carapace');app:setTeamGearPresetGrade('X');app:setTeamGearPreset(true)
  app.navigate('Items','Gear');local grade=app.gui.Window.Page.Selection:FindFirstChild('TeamGearGrade',true);assert(grade)
  fire(grade);assert(app.settings.teamGearPresetGrade=='S')
  local n=0
  for hero,preset in pairs(app.settings.gearPresets)do
   for _,id in ipairs(preset.ids)do local g=app.data().gear[id];assert(g.l==10 and require(R.Shared.Equip).Grade(g).id=='S');n+=1 end
   local after=app.statsForHero(app.data(),hero);assert(after.hp==before[hero].hp and after.atk==before[hero].atk)
  end
  assert(n==8)
  local countS=count(app.data().gear)
  fire(grade);assert(app.settings.teamGearPresetGrade=='X')
  fire(grade);assert(app.settings.teamGearPresetGrade=='S')
  assert(count(app.data().gear)==countS,'Repeated grade toggles created extra copies')
  app:setTeamGearPreset(false);return true
 end)
 check('Team slots show icons and names; selected gear replaces one slot for all four',function()
  app:setTeamGearPresetGrade('S');app:setTeamGearPreset(true)
  app.navigate('Items','Gear')
  local selected=app.rows()[1].key
  local selection=app.gui.Window.Page.Selection
  local slot=selection:FindFirstChild('TeamGearSlot2',true);assert(slot and slot.GearIcon.Image~=''and slot.GearName.Text~='')
  selection.CanvasPosition=Vector2.new(0,100);local position=selection.CanvasPosition
  fire(slot.UseSelectedGear);assert(app.settings.teamGearTypes[2]==selected)
  assert(selection.CanvasPosition==position)
  for _,hero in ipairs(app.data().team)do
   local gear=app.data().gear[app.data().equip[hero][2]]
   assert(gear.t==selected and gear.l==10 and require(R.Shared.Equip).Grade(gear).id=='S')
   assert(app.data().equip[hero][1]~=app.data().equip[hero][2],'Two slots share the same copy')
  end
  local n=count(app.data().gear)
  app:setTeamGearPreset(false);app:setTeamGearType(2,'eq_wb_carapace');assert(count(app.data().gear)==n,'Selecting a slot while OFF spawned gear')
  return true
 end)
 app.options.shiny=false
 local id=app:add('Pet','pet_dragon',1)[1];app.localCall('Pet','equip',id)
 local a,b=skinKey('Time Emperor'),skinKey('Light Elf')
 app:addPetSkin(a,1);app:addPetSkin(b,1)
 local fa,fb=Pets.Stack['psk_'..a].field,Pets.Stack['psk_'..b].field
 local skinTotal=(app.data()[fa]or 0)+(app.data()[fb]or 0)
 local hero=app.data().team[1];local before=app.statsForHero(app.data(),hero)
 local petCount=count(app.data().petBag)
 check('Rapid skin swaps destroy previous view and conserve pets and skins',function()
  for i=1,12 do
   local key=i%2==0 and b or a
   local old=app.cosmeticPet();local root=old and old.root
   assert(app:wearPetSkin(key,id).ok)
   local shown=app.cosmeticPet();assert(shown and shown.art==Pets.Art('pet_dragon',false,key))
   if root and root~=shown.root then assert(not root.Parent,'Old skin remained parented')end
   local visible,own=shownCount();assert(visible==1 and own==1)
  end
  assert(count(app.data().petBag)==petCount)
  assert((app.data()[fa]or 0)+(app.data()[fb]or 0)+1==skinTotal)
  local after=app.statsForHero(app.data(),hero)
  for _,k in ipairs({'hp','atk','interval','crit','sp','gain','dodge'})do assert(before[k]==after[k],k..' changed')end
  return true
 end)
 check('Vanity toggles and unequip retain a single pet display',function()
  assert(app.localCall('Pet','skinvis',id,true).ok);assert(select(1,shownCount())==1)
  assert(app.cosmeticPet().art==Pets.Art('pet_dragon',false))
  assert(app.localCall('Pet','skinvis',id,false).ok);assert(select(1,shownCount())==1)
  assert(app.localCall('Pet','skinoff',id).ok);assert(select(1,shownCount())==1)
  assert((app.data()[fa]or 0)+(app.data()[fb]or 0)==skinTotal)
  return true
 end)
 check('Quantities persist and closing during cold render creates no orphan',function()
  app.options.bagAmount=70;app.options.spawnAmount=5;app.options.amount=100;app.save()
  app:wearPetSkin(b,id);app:close();assert(not app.realPet().root.Parent:FindFirstChild('CatalogPixelPetLayer'))
  app=assert(loadstring(readfile('pixel237.lua')))()
  assert(app.options.bagAmount==70 and app.options.spawnAmount==5 and app.options.amount==100)
  task.wait(.05);app:close();task.wait(.5)
  local real=app.realPet();assert(real and real.root.Visible)
  assert(not real.root.Parent:FindFirstChild('CatalogPixelPetLayer'),'Late render survived close')
  for _,c in ipairs(app.connections)do assert(not c.Connected)end
  return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close()end
cache[R.Client.PetView]=cachedPet
if backup then writefile(path,backup)else delfile(path)end
report.restoredTestSettings=true;flush()
