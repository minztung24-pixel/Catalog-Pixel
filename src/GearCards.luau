-- Cosmetic equipment squares follow the native battle card, including card rebuilds.
local gearCards={}
local function battleCards()
 for _,value in pairs(debug.getupvalues(liveUI.RebuildCards))do
  if type(value)=='table'then
   for _,entry in pairs(value)do
    if type(entry)=='table'and typeof(rawget(entry,'card'))=='Instance'and type(rawget(entry,'v'))=='table'and rawget(entry,'gearRow')then return value end
   end
  end
 end
 return {}
end
local function releaseGearCard(card,entry)
 if entry.watch then entry.watch:Disconnect()end
 if entry.native.Parent then entry.native.Visible=entry.visible end
 if entry.root.Parent then entry.root:Destroy()end
 gearCards[card]=nil
end
function app:updateGearCards()
 if self.dead then return end
 local active={}
 if settings.showTeamGearCards then
  for _,descriptor in pairs(battleCards())do
   local view=descriptor.v;local card=descriptor.card
   if descriptor.mine and view.side=='team'and not view.summon and card.Parent and state.owned[view.key]~=nil then
    active[card]=true
    local entry=gearCards[card]
    if not entry then
     local original=descriptor.gearRow
     local root=make('Frame',card,{Name='CatalogPixelGearRow',BackgroundTransparency=1,Size=original.Size,Position=original.Position,AnchorPoint=original.AnchorPoint,ZIndex=original.ZIndex})
     root:SetAttribute('CatalogPixelCosmetic',true)
     entry={root=root,native=original,visible=original.Visible};gearCards[card]=entry
     entry.watch=original:GetPropertyChangedSignal('Visible'):Connect(function()if settings.showTeamGearCards and original.Visible then original.Visible=false end end)
     original.Visible=false
    end
    entry.root.Position=descriptor.gearRow.Position;entry.root.Size=descriptor.gearRow.Size
    local parts={view.key}
    for slot=1,2 do
     local id=(state.equip[view.key]or{})[slot]
     local gear=id and state.gear[id]
     table.insert(parts,gear and(id..':'..gear.t..':'..tostring(gear.r))or'-')
    end
    local signature=table.concat(parts,'|')
    if entry.signature~=signature then
     entry.signature=signature;entry.root:ClearAllChildren()
     for slot=1,2 do
      local id=(state.equip[view.key]or{})[slot];local gear=id and state.gear[id]
      if gear and Equip.Defs[gear.t]then
       local cell=Kit.gearCell(entry.root,{t=gear.t,r=gear.r},{size=58,button=true,ZIndex=13})
       cell.Name='Slot'..slot;cell.Position=UDim2.fromOffset(4+(slot-1)*64,0)
       cell:SetAttribute('GearId',id);cell:SetAttribute('GearType',gear.t);cell:SetAttribute('Hero',view.key)
       Kit.label({Name='Tap',Text='TAP!',max=14,ZIndex=15,strokeSize=2,Size=UDim2.fromOffset(58,16),Position=UDim2.new(0,0,1,-16),Parent=cell,TextColor3=Kit.C.gold})
       cell.Activated:Connect(function()openNative('Units');initNative('TeamUI').OpenDetail(view.key)end)
      end
     end
    end
   end
  end
 end
 for card,entry in pairs(gearCards)do if not active[card]then releaseGearCard(card,entry)end end
end
function app:setGearCards(on)
 settings.showTeamGearCards=on==true;save(true);self:updateGearCards();return settings.showTeamGearCards
end
app.gearCardRows=function()local list={};for _,entry in pairs(gearCards)do if entry.root.Parent then table.insert(list,entry.root)end end;return list end
local gearCardClock=0
table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)
 gearCardClock+=dt
 if gearCardClock<.2 then return end;gearCardClock=0
 if settings.showTeamGearCards or next(gearCards)then app:updateGearCards()end
end))
table.insert(app.restoreCallbacks,function()for card,entry in pairs(gearCards)do releaseGearCard(card,entry)end end)
task.defer(function()app:updateGearCards()end)
