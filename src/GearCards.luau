-- Local ability presentation follows native item definitions and battle-clock time.
do
 local gearCards={}
 local nativeRows={}
 local controlled=setmetatable({},{__mode='k'})
 local timers=setmetatable({},{__mode='k'})
 local clock=require(clientModule('BattleClock'))
 local field=require(clientModule('Field'))
 local effects,effectsLayer
 local function battleCards()
  for _,value in pairs(debug.getupvalues(liveUI.RebuildCards))do
   if type(value)=='table'then for _,entry in pairs(value)do
    if type(entry)=='table'and typeof(rawget(entry,'card'))=='Instance'and type(rawget(entry,'v'))=='table'and rawget(entry,'gearRow')then return value end
   end end
  end
  return {}
 end
 local function replacement(view)
  local real=ctx.data()
  for slot=1,2 do
   local shown=(state.equip[view.key]or{})[slot];local original=(real.equip[view.key]or{})[slot]
   local a=shown and state.gear[shown];local b=original and real.gear[original]
   if(a and a.t)~=(b and b.t)then return true end
  end
  return false
 end
 local function cooldown(view,key)
  timers[view]=timers[view]or{}
  local record=timers[view][key]
  local native=view.gc and view.gc[key]
  if not record then
   local ability=Equip.Defs[key].ability;local first=ability.first or Equip.AbilityFirst
   record={at=clock.now()+first,total=first};timers[view][key]=record
  end
  if native and native.at~=record.nativeAt then
   record.nativeAt=native.at;record.at=native.at;record.total=native.total
  end
  local ready=view.gr and view.gr[key]==true
  if ready and record.nativeReady~=true then record.at=clock.now()end
  record.nativeReady=ready
  return record
 end
 function app:gearCooldown(view,key)
  if type(view)~='table'then view=field.View(view)end
  if not view or not Equip.Defs[key]or not Equip.Defs[key].ability then return nil end
  local record=cooldown(view,key);local left=math.max(0,record.at-clock.now())
  local native=false;local real=ctx.data()
  for _,id in ipairs((real.equip or{})[view.key]or{})do if real.gear[id]and real.gear[id].t==key then native=true;break end end
  local ready=left<=0;if native then ready=view.gr and view.gr[key]==true or false end
  return {ready=view.alive==true and ready,remaining=left,seconds=math.ceil(left/math.max(.1,clock.k)),total=record.total,native=native}
 end
 local function ownedType(view,key)
  for _,id in ipairs(state.equip[view.key]or{})do if state.gear[id]and state.gear[id].t==key then return true end end
  return false
 end
 function app:gearSignal(payload,ready)
  local view=payload and field.View(payload.id);local key=payload and payload.item
  if not view or not controlled[view]or not Equip.Defs[key]or not Equip.Defs[key].ability or not ownedType(view,key)then return end
  local record=cooldown(view,key)
  if ready~=nil then if ready then record.at=clock.now()else record.at=math.max(record.at,clock.now()+.1)end
  else record.at=clock.now()+math.max(0,tonumber(payload.left)or 0);record.total=math.max(.1,tonumber(payload.total)or Equip.Defs[key].ability.cd)end
 end
 local function runEffects(payload)
  if not effects then
   local loaded=loadNative('GearAbilityEffects')
   if app.dead then return end
   if effects then effects.Event(payload);return end
   local module=clientModule('GearAbilityEffects')
   local context=nativeConstant(module,function(t)return typeof(rawget(t,'top'))=='Instance'end)
   assert(context and context.top.Parent,'Native gear effects context unavailable')
   for _,old in ipairs(context.top:GetChildren())do if old.Name=='CatalogPixelGearEffects'and old:GetAttribute('CatalogPixelCosmetic')then old:Destroy()end end
   effectsLayer=make('Frame',context.top,{Name='CatalogPixelGearEffects',BackgroundTransparency=1,Size=UDim2.fromScale(1,1)})
   effectsLayer:SetAttribute('CatalogPixelCosmetic',true)
   effects=loaded;effects.Init({top=effectsLayer})
  end
  if not app.dead then effects.Event(payload)end
 end
 function app:activateGear(view,key)
  if type(view)~='table'then view=field.View(view)end
  if self.dead or not view or not controlled[view]or not view.root.Parent or not ownedType(view,key)then return false end
  local status=self:gearCooldown(view,key)
  if not status or not status.ready then return false end
  local targets={}
  for _,foe in ipairs(field.Alive(view.side=='team'and'foe'or'team'))do table.insert(targets,foe.id)end
  local ability=Equip.Defs[key].ability
  if #targets==0 and not ability.self then return false end
  local record=cooldown(view,key)
  record.at=clock.now()+ability.cd;record.total=ability.cd
  local ok,err=xpcall(function()runEffects({src=view.id,item=key,name=ability.name,fx=ability.fx,targets=targets})end,debug.traceback)
  if not ok then record.at=clock.now();table.insert(self.errors,'Gear preview: '..tostring(err));return false end
  self.metrics.gearAbilityEffects=(self.metrics.gearAbilityEffects or 0)+1
  self.metrics.gearAbilityByItem=self.metrics.gearAbilityByItem or{}
  local counter=tostring(view.id)..':'..key;self.metrics.gearAbilityByItem[counter]=(self.metrics.gearAbilityByItem[counter]or 0)+1
  return true
 end
 local function paint(cell,view,key)
  local status=app:gearCooldown(view,key);if not status then return end
  local ready=status.ready;local progress=math.clamp(1-status.remaining/math.max(.1,status.total),0,1)
  cell.Glow.Enabled=ready;cell.Glow.Color=math.floor(os.clock()*5)%2==0 and Kit.C.gold or Kit.C.white
  cell.Tap.Visible=ready and ctx.data().auto==false;cell.Shade.BackgroundTransparency=ready and 1 or(progress*.6+.15)
  local label=(ready or status.remaining<=.4)and''or tostring(status.seconds)
  if cell.Cd.Text~=label then cell.Cd.Text=label end
 end
 local function release(card,entry)
  if entry.watch then entry.watch:Disconnect()end
  if entry.native.Parent then entry.native.Visible=false end
  if entry.root.Parent then entry.root:Destroy()end;gearCards[card]=nil
 end
 function app:updateGearCards()
  if self.dead then return end
  -- Keep native rows suppressed for this preview session, including OFF.
  -- Closing the preview restores the latest native visibility request.
  local descriptors=battleCards()
  for _,descriptor in pairs(descriptors)do
   local row=descriptor.gearRow
   if descriptor.mine and descriptor.v.side=='team'and row and row.Parent then
    if not nativeRows[row]then
     local record={visible=row.Visible};nativeRows[row]=record
     record.watch=row:GetPropertyChangedSignal('Visible'):Connect(function()
      if row.Visible then record.visible=true;row.Visible=false end
     end)
    end
    row.Visible=false
   end
  end
  for row,record in pairs(nativeRows)do if not row.Parent then record.watch:Disconnect();nativeRows[row]=nil end end
  local active={};table.clear(controlled)
  for _,descriptor in pairs(descriptors)do
   local view=descriptor.v;local card=descriptor.card
   if descriptor.mine and view.side=='team'and view.alive and not view.summon and card.Parent and state.owned[view.key]~=nil then
    controlled[view]=true;active[card]=true;local entry=gearCards[card]
    if not entry then
     local original=descriptor.gearRow
     local root=make('Frame',card,{Name='CatalogPixelGearRow',BackgroundTransparency=1,Size=original.Size,Position=original.Position,AnchorPoint=original.AnchorPoint,ZIndex=original.ZIndex})
     root:SetAttribute('CatalogPixelCosmetic',true)
     entry={root=root,native=original,visible=original.Visible,cells={}};gearCards[card]=entry
     original.Visible=false
    end
    -- Visibility never owns the ability lifecycle or its cooldown records.
    entry.root.Visible=settings.showTeamGearCards==true
    entry.root.Position=descriptor.gearRow.Position;entry.root.Size=descriptor.gearRow.Size
    local parts={view.key,tostring(view)}
    for slot=1,2 do local id=(state.equip[view.key]or{})[slot];local gear=id and state.gear[id];table.insert(parts,gear and(id..':'..gear.t..':'..tostring(gear.r))or'-')end
    local signature=table.concat(parts,'|')
    if entry.signature~=signature then
     entry.signature=signature;entry.root:ClearAllChildren();entry.cells={};local seen={};local index=0
     for slot=1,2 do
      local id=(state.equip[view.key]or{})[slot];local gear=id and state.gear[id];local def=gear and Equip.Defs[gear.t]
      if def and def.ability and not seen[gear.t]then
       seen[gear.t]=true
       local key=gear.t;local cell=Kit.gearCell(entry.root,{t=key,r=gear.r},{size=58,button=true,ZIndex=13})
       cell.Name='Slot'..slot;cell.Position=UDim2.fromOffset(4+index*64,0);index+=1
       cell:SetAttribute('GearId',id);cell:SetAttribute('GearType',key);cell:SetAttribute('Hero',view.key)
       cell:SetAttribute('ViewId',view.id)
       make('UIStroke',cell,{Name='Glow',Thickness=3,Color=Kit.C.gold,Enabled=false})
       make('Frame',cell,{Name='Shade',BackgroundColor3=Color3.new(),BackgroundTransparency=1,BorderSizePixel=0,ZIndex=14,Size=UDim2.fromScale(1,1)})
       Kit.label({Name='Cd',Text='',max=22,ZIndex=15,strokeSize=2,Size=UDim2.fromScale(1,1),Parent=cell})
       Kit.label({Name='Tap',Text='TAP!',max=14,ZIndex=15,strokeSize=2,Size=UDim2.fromOffset(58,16),Position=UDim2.new(0,0,1,-16),Parent=cell,TextColor3=Kit.C.gold})
       cell.Activated:Connect(function()app:activateGear(view,key)end)
       entry.cells[key]=cell
      end
     end
    end
    for key,cell in pairs(entry.cells)do
     paint(cell,view,key)
     if replacement(view)and ctx.data().auto==true and app:gearCooldown(view,key).ready then task.defer(function()app:activateGear(view,key)end)end
    end
   end
  end
  for card,entry in pairs(gearCards)do if not active[card]then release(card,entry)end end
 end
 function app:setGearCards(on)
  settings.showTeamGearCards=on==true;save(true);self:updateGearCards();return settings.showTeamGearCards
 end
 app.gearCardRows=function()local list={};for _,entry in pairs(gearCards)do if entry.root.Parent and entry.root.Visible then table.insert(list,entry.root)end end;return list end
 app.battleCards=battleCards
 local original=require(clientModule('GearAbilityEffects')).Event
 if type(hookfunction)=='function'then
  local previous
  local ok,prior=pcall(hookfunction,original,function(payload)
   local view=payload and field.View(payload.src)
   if not app.dead and view and controlled[view]and replacement(view)then return end
   return previous(payload)
  end)
  if ok and type(prior)=='function'then previous=prior;table.insert(app.restoreCallbacks,function()hookfunction(original,prior)end)end
 end
 for _,name in ipairs({'GearCd','GearReady'})do
  local target=liveUI[name]
  if type(hookfunction)=='function'then
   local previous
   local ok,prior=pcall(hookfunction,target,function(payload)
    local result=previous(payload)
    if not app.dead then if name=='GearReady'then app:gearSignal(payload,payload.on==true)else app:gearSignal(payload)end end
    return result
   end)
   if ok and type(prior)=='function'then previous=prior;table.insert(app.restoreCallbacks,function()hookfunction(target,prior)end)end
  end
 end
 local elapsed=0
 table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)
  elapsed+=dt;if elapsed<.15 then return end;elapsed=0
  app:updateGearCards()
 end))
 table.insert(app.restoreCallbacks,function()
  for card,entry in pairs(gearCards)do release(card,entry)end
  for row,record in pairs(nativeRows)do record.watch:Disconnect();if row.Parent then row.Visible=record.visible end end
  if effectsLayer then effectsLayer:Destroy()end
 end)
 task.defer(function()app:updateGearCards()end)
end
