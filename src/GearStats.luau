-- Optional local stat presentation. Never mutate live battle HP/ATK or send combat requests.
;(function()
 local field=require(clientModule('Field'))
 local bars={};local labels={};local values={}
 function app:gearStatsFor(hero,evo)
  local real=ctx.data();local shown=table.clone(real)
  if settings.unitStatPreview then return realMeta.FighterStats(app.statPreviewData(state),hero),realMeta.FighterStats(real,hero,evo)end
  shown.gear=state.gear;shown.equip=state.equip
  return realMeta.FighterStats(settings.gearStatPreview and app.gearStatsData(shown)or real,hero,evo),realMeta.FighterStats(real,hero,evo)
 end
 function app:gearStatSnapshot(view)
  local entry=values[view]
  if not entry then
   local shown,real=self:gearStatsFor(view.key,view.evo)
   entry={shown=shown,real=real};values[view]=entry
  end
  local ratio=settings.unitStatPreview and entry.shown.hp/math.max(1,view.maxHp or 1)or(settings.gearStatPreview and entry.shown.hp/math.max(1,entry.real.hp)or 1)
  return {hp=math.max(0,view.hp or 0)*ratio,maxHp=math.max(1,view.maxHp or 1)*ratio,atk=entry.shown.atk,ratio=ratio}
 end
 local function restore()
  for descriptor,entry in pairs(bars)do
   if descriptor.hp.set==entry.wrapper then descriptor.hp.set=entry.original end
   local v=descriptor.v
   if descriptor.card.Parent then local hp=v.hp or 0;local max=v.maxHp or 1;local f=math.clamp(hp/math.max(1,max),0,1);entry.original(f,field.Fmt(hp)..' / '..field.Fmt(max),f>.5 and Kit.C.green or(f>.25 and Kit.C.gold or Kit.C.red))end
  end
  for label,entry in pairs(labels)do entry.connection:Disconnect();if label.Parent then label.Text=field.Fmt(entry.view.hp or 0)end end
  table.clear(bars);table.clear(labels);table.clear(values)
 end
 local function paint()
  if app.dead then return end
  table.clear(values)
  if not(settings.gearStatPreview or settings.unitStatPreview)then if next(bars)or next(labels)then restore()end;return end
  local active={}
  for _,descriptor in pairs(app.battleCards())do
   local view=descriptor.v
   if descriptor.mine and view.side=='team'and not view.summon and descriptor.card.Parent then
    active[descriptor]=true
    local entry=bars[descriptor]
    if not entry then
     entry={original=descriptor.hp.set};bars[descriptor]=entry
     entry.wrapper=function(fraction,caption,...)
      if(settings.gearStatPreview or settings.unitStatPreview)and not app.dead then
       local snap=app:gearStatSnapshot(view);caption=field.Fmt(snap.hp)..' / '..field.Fmt(snap.maxHp)
      end
      return entry.original(fraction,caption,...)
     end
     descriptor.hp.set=entry.wrapper
    end
    local snap=app:gearStatSnapshot(view);local fraction=math.clamp((view.hp or 0)/math.max(1,view.maxHp or 1),0,1)
    descriptor.hp.set(fraction,'',fraction>.5 and Kit.C.green or(fraction>.25 and Kit.C.gold or Kit.C.red))
    local label=view.hpText
    if label and label.Parent then
     if not labels[label]then
      local record={view=view};labels[label]=record
      record.connection=label:GetPropertyChangedSignal('Text'):Connect(function()
       if record.painting or app.dead or not(settings.gearStatPreview or settings.unitStatPreview)then return end
       record.painting=true;label.Text=field.Fmt(app:gearStatSnapshot(view).hp);record.painting=false
      end)
     end
     local record=labels[label];record.painting=true;label.Text=field.Fmt(snap.hp);record.painting=false
    end
   end
  end
  for descriptor,entry in pairs(bars)do if not active[descriptor]then if descriptor.hp.set==entry.wrapper then descriptor.hp.set=entry.original end;bars[descriptor]=nil end end
  for label,entry in pairs(labels)do if not label.Parent then entry.connection:Disconnect();labels[label]=nil end end
 end
 function app:setGearStatPreview(on)
  settings.gearStatPreview=on==true;save(true);paint();refreshNative();return settings.gearStatPreview
 end
 function app:setUnitStatPreview(on)
  settings.unitStatPreview=on==true;save(true);paint();refreshNative();return settings.unitStatPreview
 end
 local elapsed=0
 table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)elapsed+=dt;if elapsed>=.25 then elapsed=0;paint()end end))
 table.insert(app.restoreCallbacks,restore)
 paint()
end)()
