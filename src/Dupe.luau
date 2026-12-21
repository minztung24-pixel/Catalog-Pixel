local unitFields={owned=true,lv=true,evo=true,dupes=true,cxp=true}
local skinFields={fskin=true,fskinUn=true,skin=true}
local stackGroups={}
for key in pairs(Pets.UnitStacks)do local d=Pets.UnitStacks[key];stackGroups[d.field]='Units'end
for key,d in pairs(Pets.Stack)do
 if not stackGroups[d.field]then stackGroups[d.field]='Item'end
 if key:match('^psk_')then stackGroups[d.field]='Charm'elseif key:match('^fsk_')then stackGroups[d.field]='Skin'end
end
for _,d in pairs(itemDefinitions)do if not stackGroups[d.field]then stackGroups[d.field]='Item'end end
local function resetField(key)state[key]=copied(baseline[key])end
local function detachItem(kind,id)
 if kind=='gear'then
  if app:isGearProtected(id)then return false end
  state.gear[id]=nil
  for hero,slots in pairs(state.equip)do for slot,value in pairs(slots)do if value==id then slots[slot]=(baseline.equip and baseline.equip[hero]or{})[slot]or''end end end
 else
  state.petBag[id]=nil
  for _,field in ipairs({'petSkinOn','petSkinHide'})do if state[field]then state[field][id]=nil end end
  if state.petId==id then state.petId=baseline.petId;if state.petId and not state.petBag[state.petId]then state.petId=nil end end
 end
end
function app:dupeRows(group)
 local list={}
 local function put(key,name,n)if n>0 then table.insert(list,{key=key,name=name,n=n})end end
 if group=='Pet'or group=='Gear'then
  local field=group=='Pet'and'petBag'or'gear';local counts={}
  for id,item in pairs(state[field]or{})do if not(baseline[field]or{})[id]then local key=item.k or item.t;counts[key]=(counts[key]or 0)+1 end end
  for key,n in pairs(counts)do local d=(group=='Pet'and Pets.Defs or Equip.Defs)[key];put(key,d and d.name or key,n)end
 elseif group=='Units'then
  for key,d in pairs(Defs.Chars)do
   local n=math.max(0,(state.dupes[key]or 0)-(baseline.dupes and baseline.dupes[key]or 0))
   n+=math.max(0,(state.owned[key]or 0)-(baseline.owned and baseline.owned[key]or 0))
   if state.owned[key]~=nil and(baseline.owned or{})[key]==nil then n+=1 end
   local stack=Pets.UnitStacks[key];if stack then n+=math.max(0,(state[stack.field]or 0)-(baseline[stack.field]or 0))end
   if n==0 and state.owned[key]~=nil and(state.lv[key]~=(baseline.lv or{})[key]or state.evo[key]~=(baseline.evo or{})[key])then n=1 end
   put(key,d.name or key,n)
  end
 else
  local seen={}
  for key,d in pairs(itemDefinitions)do if stackGroups[d.field]==group and not seen[d.field..':'..tostring(d.subkey)]then
   seen[d.field..':'..tostring(d.subkey)]=true
   local current,original=state[d.field],baseline[d.field]
   if d.subkey then current=(current or{})[d.subkey];original=(original or{})[d.subkey]end
   put(key,d.name or key,math.max(0,(current or 0)-(original or 0)))
  end end
  if group=='Skin'then
   for key in pairs(state.fskinUn or{})do if not(baseline.fskinUn or{})[key]then local d=Defs.FighterSkins[key];put(key,d and d.name or key,1)end end
  end
 end
 table.sort(list,function(a,b)return a.name<b.name end)
 local total=0;for _,v in ipairs(list)do total+=v.n end
 return list,total
end
function app:clearGroup(group)
 assert(table.find({'Units','Pet','Gear','Item','Charm','Skin'},group),'Unknown Dupe group')
 syncData();self.undoClear=copied(settings)
 localCall('Trade','cancel')
 if group=='Units'then
  for key in pairs(unitFields)do resetField(key)end
  for _,key in ipairs({'team','teams','teamSlot','baseForm','favorite'})do resetField(key)end
  for hero in pairs(state.equip)do if state.owned[hero]==nil then state.equip[hero]=nil;if settings.gearPresets then settings.gearPresets[hero]=nil end end end
 elseif group=='Pet'then
  resetField('petBag');resetField('petId');resetField('petIndex');resetField('petSeq')
  resetField('petSkinOn');resetField('petSkinHide');restorePets()
 elseif group=='Gear'then
  settings.teamGearPreset=false
  for id in pairs(state.gear)do
   if not self:isGearProtected(id)then
    if(baseline.gear or{})[id]then state.gear[id]=copied(baseline.gear[id])else detachItem('gear',id)end
   end
  end
  for hero,preset in pairs(settings.gearPresets or{})do for _,id in ipairs(preset.ids)do if not state.gear[id]then settings.gearPresets[hero]=nil;break end end end
 elseif group=='Skin'then for key in pairs(skinFields)do resetField(key)end
 elseif group=='Charm'then resetField('petSkinOn');resetField('petSkinHide')end
 for field,kind in pairs(stackGroups)do if kind==group then resetField(field)end end
 for _,field in ipairs({'owned','lv','evo','dupes','gear','equip','petBag','team','fskin','fskinUn'})do state[field]=state[field]or{}end
 save(true);if self.petOverride then updatePetView()end;self:updateUnitVisuals();refreshNative()
 tell('Cleared local '..group);return true
end
function app:clearType(group,key)
 syncData();self.undoClear=copied(settings);localCall('Trade','cancel')
 local function restoreEntry(field,id)
  state[field]=state[field]or{};state[field][id]=copied((baseline[field]or{})[id])
 end
 if group=='Units'then
  assert(Defs.Chars[key],'Unknown unit')
  for field in pairs(unitFields)do restoreEntry(field,key)end
  restoreEntry('equip',key);if settings.gearPresets then settings.gearPresets[key]=nil end
  local stack=Pets.UnitStacks[key];if stack then resetField(stack.field)end
  if state.owned[key]==nil then
   for _,field in ipairs({'team','baseForm','favorite','fskin'})do
    local t=state[field]
    if type(t)=='table'then t[key]=nil;for i=#t,1,-1 do if t[i]==key then table.remove(t,i)end end end
   end
   for _,team in pairs(state.teams or{})do if type(team)=='table'then for i=#team,1,-1 do if team[i]==key then table.remove(team,i)end end end end
  end
 elseif group=='Pet'or group=='Gear'then
  if group=='Gear'and settings.teamGearPreset and table.find(settings.teamGearTypes or{'eq_sb_cannon','eq_wb_carapace'},key)then settings.teamGearPreset=false end
  local field=group=='Pet'and'petBag'or'gear'
  for id,item in pairs(state[field])do
   if not(baseline[field]or{})[id]and(item.k or item.t)==key then detachItem(field=='gear'and'gear'or'pet',id)end
  end
  if group=='Gear'then
   for hero,preset in pairs(settings.gearPresets or{})do
    for _,id in ipairs(preset.ids)do if not state.gear[id]then self:setGearPreset(hero,false);break end end
   end
  elseif self.petOverride then updatePetView()end
 elseif group=='Item'or group=='Skin'or group=='Charm'then
  local d=itemDefinitions[key]or itemDefinitions['psk_'..key]
  if d then if d.subkey then restoreEntry(d.field,d.subkey)else resetField(d.field)end end
  local skinKey=key:gsub('^fsk_','')
  local skin=Defs.FighterSkins[skinKey]
  if skin then restoreEntry('fskinUn',skinKey);restoreEntry('fskin',skin.char)end
  local petSkin=key:gsub('^psk_','')
  if Pets.Skins[petSkin]then
   for id,selectedSkin in pairs(state.petSkinOn or{})do if selectedSkin==petSkin then restoreEntry('petSkinOn',id);restoreEntry('petSkinHide',id)end end
   if self.petOverride then updatePetView()end
  end
 else error('Unknown cleanup group')end
 save(true);self:updateUnitVisuals();refreshNative();tell('Cleared local '..key);return true
end
function app:undoClearGroup()
 if not self.undoClear then return false end
 local snapshot=self.undoClear;self.undoClear=nil;settings.lockReplacementGear=snapshot.lockReplacementGear;settings.replacementGearIds=copied(snapshot.replacementGearIds)or{};settings.gearPresets=copied(snapshot.gearPresets);settings.teamGearPreset=snapshot.teamGearPreset;settings.teamGearPresetGrade=snapshot.teamGearPresetGrade or'X';settings.teamGearTypes=copied(snapshot.teamGearTypes)or{'eq_sb_cannon','eq_wb_carapace'}
 table.clear(state);for k,v in pairs(copied(baseline))do state[k]=v end
 for field,v in pairs(snapshot.patch or{})do
  if type(v)=='table'then state[field]=state[field]or{};for id,item in pairs(v)do state[field][id]=copied(item)end else state[field]=v end
 end
 for field,v in pairs(snapshot.removed or{})do
  if v==true then state[field]=nil elseif type(state[field])=='table'then for _,id in ipairs(v)do state[field][id]=nil end end
 end
 save(true);self:updateUnitVisuals();if settings.patch.petId~=nil then updatePetView()end;refreshNative();return true
end
applyTrade=function(session)
 -- Validate every outgoing entry before changing any inventory field.
 for _,item in ipairs(session.you.gear)do if not state.gear[item.id]then return false,'Gear is no longer available'end;if app:isGearProtected(item.id)then return false,'Unlock gear before trading'end end
 for _,item in ipairs(session.you.pets)do if not state.petBag[item.id]then return false,'Pet is no longer available'end end
 for _,item in ipairs(session.you.eggs)do
  local d=Pets.Stack[item.k]
  if not d or item.n<1 or item.n>Pets.Eggs(state,item.k)then return false,'Item quantity changed'end
 end
 for _,item in ipairs(session.you.gear)do
  for _,preset in pairs(settings.gearPresets or{})do if table.find(preset.ids,item.id)then app:releaseTeamGearPreset();break end end
  detachItem('gear',item.id)
 end
 for _,item in ipairs(session.you.pets)do detachItem('pet',item.id)end
 for _,item in ipairs(session.you.eggs)do local d=Pets.Stack[item.k];state[d.field]-=item.n end
 for _,kind in ipairs({'gear','pets'})do
  local field=kind=='gear'and'gear'or'petBag'
  for _,item in ipairs(session.them[kind])do local copy=copied(item);copy.id=nil;state[field]['CP_'..(kind=='pets'and'PET_'or'')..H:GenerateGUID(false)]=copy end
 end
 for _,item in ipairs(session.them.eggs)do local d=Pets.Stack[item.k];if d then state[d.field]=(state[d.field]or 0)+item.n end end
 save(true);if app.petOverride then updatePetView()end;refreshNative();return true
end
