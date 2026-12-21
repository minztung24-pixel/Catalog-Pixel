-- Reuse native inventory definitions, including resources that are not Pets.Stack entries.
local itemDefinitions={}
local unitStackKeys={}
for _,d in pairs(Pets.UnitStacks)do unitStackKeys[d.key]=true end
for key,d in pairs(Pets.Stack)do if not unitStackKeys[key]then itemDefinitions[key]=table.clone(d)end end
local resourceFields={ore='ore',crest='crestTokens',revive='reviveTokens'}
for _,nativeItem in ipairs(initNative('InventoryUI').Items or{})do
 local key=nativeItem.id
 if not unitStackKeys[key]then
  local d=itemDefinitions[key]
  if not d and resourceFields[key]then d={field=resourceFields[key]};itemDefinitions[key]=d end
  if not d and key:match('^scroll_')then
   for _,scroll in ipairs(require(RS.Shared.Balance).Scrolls)do
    if key=='scroll_'..scroll.id then d={field='scrolls',subkey=scroll.id};itemDefinitions[key]=d;break end
   end
  end
  if d then d.name=nativeItem.name;d.art=nativeItem.art;d.color=nativeItem.color;d.category=nativeItem.cat end
 end
end
for _,d in pairs(itemDefinitions)do if not table.find(tracked,d.field)then table.insert(tracked,d.field)end end
-- A saved resource patch must be rebased after the resource fields become tracked.
app.itemDefinitions=itemDefinitions
local originalAdd=app.add
function app:add(kind,key,n)
 if kind=='UnitSkin'then kind='Item';key='fsk_'..key end
 if kind~='Item'then return originalAdd(self,kind,key,n)end
 local d=assert(itemDefinitions[key],'Item is not in the native inventory catalog')
 n=amount(n or opts.amount)
 if d.subkey then state[d.field]=state[d.field]or{};state[d.field][d.subkey]=(state[d.field][d.subkey]or 0)+n
 else state[d.field]=(state[d.field]or 0)+n end
 save(true);tell('Added '..n..' '..d.name);return {}
end
local CrownTrack=RS.Shared:FindFirstChild('CrownTrack')and require(RS.Shared.CrownTrack)
app.vipRanks=CrownTrack and CrownTrack.Ranks or{}
function app:setGamePass(key,on)
 assert(Defs.PassByKey[key],'Unknown game pass')
 state.passOwn=state.passOwn or{}
 state.passOwn[key]=on==true or Defs.HasPass(ctx.data(),key)or nil
 if key=='speed'and on==true then settings.previewSpeed=3;state.speed=3 end
 if key=='vip'and on~=true then state.crownXP=baseline.crownXP;settings.vipRank=nil end
 if key=='speed'and not Defs.HasPass(state,key)then state.speed=ctx.data().speed;settings.previewSpeed=nil end
 save(true);refreshNative();if self.syncPassViews then self:syncPassViews()end
 if key=='speed'and on==true and self.setPreviewSpeed then self:setPreviewSpeed(3)end
 return Defs.HasPass(state,key)
end
function app:setAllGamePasses(on)
 self:batch(function()for _,row in ipairs(Defs.GamePasses)do self:setGamePass(row.key,on)end end)
 return on==true
end
function app:openVIP()
 self:openShop('passes');return initNative('ShopUI').OpenCrown()
end
function app:setVIP(rank)
 assert(CrownTrack,'VIP ranks unavailable')
 rank=math.clamp(math.floor(tonumber(rank)or 0),0,#CrownTrack.Ranks)
 if rank==0 then
  state.crownXP=baseline.crownXP;self:setGamePass('vip',false);settings.vipRank=nil
 else
  local floor=CrownTrack.Ranks[rank].xp;local nextRank=CrownTrack.Ranks[rank+1]
  local progress=settings.vipProgress
  if not progress or progress.rank~=rank then
   local span=nextRank and(nextRank.xp-floor)or math.max(1,floor*.1)
   progress={rank=rank,xp=floor+math.random(math.max(1,math.floor(span*.08)),math.max(1,math.floor(span*.55)))};settings.vipProgress=progress
  end
  state.crownXP=progress.xp;self:setGamePass('vip',true);settings.vipRank=rank
 end
 save(true);refreshNative();if self.syncPassViews then self:syncPassViews()end;return CrownTrack.ActiveRank(state.crownXP,state.passOwn)
end
function app:randomizeVIPXP()
 local rank=settings.vipRank or Defs.VipLevel(state);if rank<1 then rank=1 end
 settings.vipProgress=nil;return self:setVIP(rank)
end
if settings.vipRank and not settings.vipProgress then app:setVIP(settings.vipRank)end
settings.storagePins=settings.storagePins or{}
local storageHeaders=setmetatable({},{__mode='k'})
function app:setStorageUpgrade(kind,on)
 local key=kind=='Gear'and'bag'or kind=='Pet'and'petbag'
 assert(key,'Unknown storage')
 state.passOwn=state.passOwn or{}
 state.passOwn[key]=on==true or Defs.HasPass(ctx.data(),key)or nil
 save(true);refreshNative()
 for node,k in pairs(storageHeaders)do if k==kind and self.paintStorage then self.paintStorage(node,k)end end
 return self:storageValue(kind)
end
function app:storageValue(kind)
 assert(kind=='Pet'or kind=='Gear','Unknown storage')
 local capacity=app.capacityFor(state,kind)
 local count=0;for _ in pairs(kind=='Pet'and state.petBag or state.gear)do count+=1 end
 local pin=settings.storagePins[kind]
 local shown=pin and pin.on and math.clamp(math.floor(tonumber(pin.value)or 0),0,capacity)or count
 return shown,capacity,count
end
local paintingStorage=false
local function storageText(node)return node.Text:gsub('<[^>]*>','')end
local function paintStorage(node,kind)
 if paintingStorage or not node.Parent then return end
 local current=storageText(node)
 -- PetBar is reused by the index/egg view. Never replace COLLECTED / EGGS OPENED.
 if kind=='Pet'and not current:match('^PET STORAGE%s+%d')then return end
 if kind=='Gear'and not current:match('^BAG%s+%d+%s*/')then return end
 paintingStorage=true
 local shown,cap=app:storageValue(kind)
 if kind=='Pet'then
  node.Text='PET STORAGE  '..shown..' / '..cap
  node.TextColor3=shown>=cap and Kit.C.red or Kit.C.white
 else
  local warn=cap-10
  node.Text='BAG '..shown..' / '..cap..(shown>=cap and '  FULL!'or shown>=warn and '  ALMOST FULL!'or '')
  node.TextColor3=shown>=cap and Kit.C.red or shown>=warn and Kit.C.orange or Kit.C.dim
 end
 paintingStorage=false
end
local function watchStorage(node)
 if not node:IsA('TextLabel')or storageHeaders[node]then return end
 local value=storageText(node)
 local kind=value:match('^PET STORAGE%s+%d')and'Pet'or value:match('^BAG%s+%d+%s*/')and'Gear'
 -- These native headers are initially empty when their windows are built lazily.
 if not kind and node.Name=='PetBar'then kind='Pet'end
 local gear=nativeHud:FindFirstChild('Gear')
 if not kind and gear and node:IsDescendantOf(gear)and node.Position==UDim2.fromOffset(34,50)then kind='Gear'end
 if not kind then return end
 storageHeaders[node]=kind
 for _,property in ipairs({'Text','TextColor3'})do
  table.insert(app.connections,node:GetPropertyChangedSignal(property):Connect(function()paintStorage(node,kind)end))
 end
 paintStorage(node,kind)
end
app.paintStorage=paintStorage
local storageQueue={}
local storageQueued=false
table.insert(app.connections,nativeHud.DescendantAdded:Connect(function(node)
 if not node:IsA('TextLabel')then return end
 table.insert(storageQueue,node)
 if storageQueued then return end
 storageQueued=true
 task.defer(function()
  storageQueued=false
  local pending=storageQueue;storageQueue={}
  if app.dead then return end
  for _,label in ipairs(pending)do if label.Parent then watchStorage(label)end end
 end)
end))
for _,node in ipairs(nativeHud:GetDescendants())do watchStorage(node)end
function app:setStoragePin(kind,on,value)
 local _,cap=self:storageValue(kind)
 local pin=settings.storagePins[kind]or{value=math.min(89,cap)}
 pin.on=on==true
 if value~=nil then pin.value=math.clamp(math.floor(tonumber(value)or 0),0,cap)end
 settings.storagePins[kind]=pin;save(true)
 for node,k in pairs(storageHeaders)do if k==kind then paintStorage(node,k)end end
 return self:storageValue(kind)
end
settings.replacementGearIds=settings.replacementGearIds or{}
function app:isGearProtected(id)
 local g=state.gear[id]
 return g~=nil and(g.lk==true or(settings.lockReplacementGear==true and settings.replacementGearIds[id]==true))
end
function app:trackReplacementGear(id)
 if type(id)~='string'or not id:match('^CP_')or not state.gear[id]then return end
 settings.replacementGearIds[id]=true
 if settings.lockReplacementGear then state.gear[id].lk=true end
end
function app:syncReplacementGearLocks()
 for _,preset in pairs(settings.gearPresets or{})do for _,id in ipairs(preset.ids or{})do self:trackReplacementGear(id)end end
 for _,hero in ipairs(state.team or{})do for _,id in ipairs(state.equip[hero]or{})do self:trackReplacementGear(id)end end
 for id in pairs(settings.replacementGearIds)do
  if not state.gear[id]then settings.replacementGearIds[id]=nil
  elseif settings.lockReplacementGear then state.gear[id].lk=true end
 end
end
function app:setReplacementGearLock(on)
 self:syncReplacementGearLocks();settings.lockReplacementGear=on==true
 for id in pairs(settings.replacementGearIds)do if state.gear[id]then state.gear[id].lk=on==true or nil end end
 save(true);refreshNative();return settings.lockReplacementGear
end
local function prepareReplacementGear(id,key,grade)
 local g=state.gear[id]
 if grade=='S'then
  local actual=math.floor(Equip.Quality(g)*100+.5)
  local needs=g.cpReplacementPercent==nil or actual<97 or actual>99 or Equip.Grade(g).id~='S'
  if needs then
   local percent=math.random(97,99);local fixed,total=0,0
   for _,stat in ipairs(Equip.Defs[key].stats)do local low,high=Equip.RollRange(key,stat);total+=1;if low>=high then fixed+=1 end end
   assert(total>fixed,'Replacement S requires a variable stat range')
   local q=(percent/100*total-fixed)/(total-fixed)
   local fresh=rollGear(key,'S',10,q)
   g.s=fresh.s;g.cpReplacementPercent=percent
  end
 else g.cpReplacementPercent=nil end
 app:trackReplacementGear(id)
end
app.prepareReplacementGear=prepareReplacementGear
app:syncReplacementGearLocks()
for _,hero in ipairs(state.team or{})do
 for _,id in ipairs(state.equip[hero]or{})do
  local g=state.gear[id]
  if g and id:match('^CP_')then prepareReplacementGear(id,g.t,Equip.Grade(g).id)end
 end
end
local function changeGearPreset(hero,on,requestedGrade)
 assert(state.owned[hero]~=nil,'Choose a hero you own')
 settings.gearPresets=settings.gearPresets or{}
 local prior=settings.gearPresets[hero]
 if on then
  local grade=requestedGrade or'X'
  local types=settings.teamGearTypes or{'eq_sb_cannon','eq_wb_carapace'}
  if prior then
   local valid=state.equip[hero]and state.equip[hero][1]==prior.ids[1]and state.equip[hero][2]==prior.ids[2]
   for i,id in ipairs(prior.ids)do
    local g=state.gear[id]
    valid=valid and g~=nil and g.l==10 and g.t==types[i]and Equip.Grade(g).id==grade
   end
   if valid then for i,id in ipairs(prior.ids)do prepareReplacementGear(id,types[i],grade)end;return false end
   state.equip[hero]=copied(prior.previous);settings.gearPresets[hero]=nil;prior=nil
  end
  local ids={}
  for _,key in ipairs(types)do
   local found
   for id,g in pairs(state.gear)do if not table.find(ids,id)and id:match('^CP_')and g.t==key and g.l==10 and Equip.Grade(g).id==grade and not realMeta.Wearer(state,id)then found=id;break end end
   if not found then found='CP_'..H:GenerateGUID(false);state.gear[found]=rollGear(key,grade,10)end
   prepareReplacementGear(found,key,grade);table.insert(ids,found)
  end
  settings.gearPresets[hero]={previous=copied(state.equip[hero]or{'',''}),ids=ids}
  state.equip[hero]=copied(ids)
 else
  if not prior then return false end
  state.equip[hero]=copied(prior.previous)
  for i,id in pairs(state.equip[hero])do if id~=''and not state.gear[id]then state.equip[hero][i]=''end end
  settings.gearPresets[hero]=nil
 end
 return true
end
function app:setGearPreset(hero,on)
 local changed=settings.teamGearPreset==true
 if changed then self:releaseTeamGearPreset()end
 changed=changeGearPreset(hero,on)or changed
 if changed then save(true);refreshNative()end
 return on==true
end
function app:releaseTeamGearPreset()
 settings.teamGearPreset=false
 local changed=false
 for hero,prior in pairs(settings.gearPresets or{})do
  -- A removed local hero can still have a saved display preset to restore.
  if state.owned[hero]~=nil then changed=changeGearPreset(hero,false)or changed
  else state.equip[hero]=nil;settings.gearPresets[hero]=nil;changed=true end
 end
 return changed
end
function app:reconcileGearTeam()
 if not settings.teamGearPreset then return false end
 local active={}
 for i,key in ipairs(state.team or{})do if i<=4 and state.owned[key]~=nil then active[key]=true end end
 local changed=false
 for hero in pairs(settings.gearPresets or{})do
  if not active[hero]then
   if state.owned[hero]~=nil then changed=changeGearPreset(hero,false)or changed
   else state.equip[hero]=nil;settings.gearPresets[hero]=nil;changed=true end
  end
 end
 for hero in pairs(active)do changed=changeGearPreset(hero,true,settings.teamGearPresetGrade or'X')or changed end
 return changed
end
function app:setTeamGearPreset(on)
 settings.teamGearPreset=on==true
 settings.showTeamGearCards=on==true
 if on then self:reconcileGearTeam()else self:releaseTeamGearPreset()end
 if self.updateGearCards then self:updateGearCards()end
 save(true);refreshNative();return settings.teamGearPreset
end
function app:setTeamGearPresetGrade(grade)
 assert(grade=='X'or grade=='S','Choose X or S for the team preset')
 settings.teamGearPresetGrade=grade
 self:reconcileGearTeam();save(true);refreshNative();return grade
end
function app:setHeroGearType(hero,slot,key)
 assert(table.find(state.team,hero)and state.owned[hero]~=nil,'Choose a current team hero')
 assert(slot==1 or slot==2,'Choose slot 1 or 2');assert(Equip.Defs[key],'Unknown gear')
 local grade=settings.teamGearPresetGrade or'X';local id
 for candidate,g in pairs(state.gear)do
  if candidate:match('^CP_')and g.t==key and g.l==10 and Equip.Grade(g).id==grade and not realMeta.Wearer(state,candidate)then id=candidate;break end
 end
 if not id then id='CP_'..H:GenerateGUID(false);state.gear[id]=rollGear(key,grade,10)end
 prepareReplacementGear(id,key,grade)
 local result=localCall('Gear','equip',hero,slot,id);assert(result.ok,result.msg)
 settings.showTeamGearCards=true;save(true);if self.updateGearCards then self:updateGearCards()end
 return id
end
function app:setTeamGearType(slot,key)
 assert(slot==1 or slot==2,'Choose slot 1 or 2')
 assert(Equip.Defs[key],'Choose a gear item from the catalog')
 settings.teamGearTypes[slot]=key
 self:reconcileGearTeam();save(true);refreshNative();return key
end
settings.teamGearTypes=type(settings.teamGearTypes)=='table'and settings.teamGearTypes or{}
for i,key in ipairs({'eq_sb_cannon','eq_wb_carapace'})do if not Equip.Defs[settings.teamGearTypes[i]]then settings.teamGearTypes[i]=key end end
for i in pairs(settings.teamGearTypes)do if i~=1 and i~=2 then settings.teamGearTypes[i]=nil end end
settings.teamGearPresetGrade=settings.teamGearPresetGrade=='S'and'S'or'X'
if settings.teamGearPreset==nil then settings.teamGearPreset=next(settings.gearPresets or{})~=nil end
app.beforeSave=function()app:reconcileGearTeam();app:syncReplacementGearLocks()end
if app:reconcileGearTeam()then save(true)end
