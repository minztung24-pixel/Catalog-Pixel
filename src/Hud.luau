local hudRefs={};for _,v in pairs(debug.getupvalues(require(clientModule('UI')).SetHUD))do if type(v)=='table'and v.wave and v.best then hudRefs=v;break end end
function app:applyHUD(key,value)
 value=tonumber((tostring(value):gsub('[,%s]','')))
 assert(value and value==value and value>=0 and value<=9007199254740991,'Enter a valid display amount')
 value=math.floor(value)
 if key=='gems'or key=='paidGems'then state[key]=value end
 settings.hud[key]=value;save(true)
 local targets={};local ref=hudRefs[key];if key=='level'then ref=hudRefs.level end
 if typeof(ref)=='Instance'and ref:IsA('TextLabel')then targets[ref]=key=='wave'and'WAVE '..value or key=='best'and'BEST '..value or Kit.fmt(value)end
 if key=='unitLevel'then for _,n in ipairs(ctx.hud:GetDescendants())do if n:IsA('TextLabel')and n.Text:match('^LV%d+$')then targets[n]='LV'..value end end end
 if key=='xp'then assert(hudRefs.xp and hudRefs.xp.set,'Native XP bar unavailable');value=math.clamp(value,0,99);hudRefs.xp.set(value/100,value..'%');tell('Applied XP bar');return 1 end
 local count=0
 for n,t in pairs(targets)do count+=1;if not self.hudValues[n]then self.hudValues[n]=n.Text end;n.Text=t
  self.hudPinned=self.hudPinned or{};self.hudPinned[n]=t
  self.hudWatch=self.hudWatch or{};if not self.hudWatch[n]then self.hudWatch[n]=n:GetPropertyChangedSignal('Text'):Connect(function()local target=self.hudPinned[n];if target and n.Text~=target then self.hudValues[n]=n.Text;n.Text=target end end);table.insert(self.connections,self.hudWatch[n])end
 end
 assert(count>0,'No visible native HUD target for '..key)
 if key=='gems'or key=='paidGems'then refreshNative()end
 if key=='power'and self.refreshPlayersRoster then self:refreshPlayersRoster()end
 tell('Applied '..key..' display');return count
end
function app:resetHUD()
 self.hudPinned={};for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end;self.hudValues={}
 local real=ctx.data();if hudRefs.xp and hudRefs.xp.set then local level=real.level or 1;pcall(require(clientModule('UI')).Xp,{level=level,xp=real.xp or 0})end
 for _,key in ipairs({'gems','paidGems'})do state[key]=real[key]end
 settings.hud={};save(true);refreshNative()
 if self.refreshPlayersRoster then self:refreshPlayersRoster()end
end
local function hudPage()
 local root=make('ScrollingFrame',page,{Name='HudTools',Size=UDim2.fromScale(1,1),BackgroundTransparency=1,CanvasSize=UDim2.fromOffset(0,478),ScrollBarThickness=4,ScrollingDirection=Enum.ScrollingDirection.Y})
 local fields={{'Player level','level'},{'Unit level','unitLevel'},{'Blue gems','gems'},{'Pink gems','paidGems'},{'Combat power','power'},{'Wave','wave'},{'XP %','xp'},{'Best','best'}}
 local edits={}
 for i,field in ipairs(fields)do
  local label,key=field[1],field[2];local y=(i-1)*48+(i>5 and 36 or 0);local width=W-8
  text(root,label,0,y,width*.39,32,12)
  local b=box(root,settings.hud[key]or(key=='power'and realMeta.TeamPower(ctx.data()))or ctx.data()[key]or 0,width*.4,y,width*.33,32);edits[key]=b;b.Name='HUD_'..key
  button(root,'Apply',width*.76,y,width*.24,32,function()app:applyHUD(key,b.Text)end).Name='ApplyHUD_'..key
 end
 local sync;sync=button(root,settings.syncRosterPower and'Sync Players power: ON'or'Sync Players power: OFF',0,228,W-8,28,function()
  app:setRosterPowerSync(not settings.syncRosterPower);sync.Text=settings.syncRosterPower and'Sync Players power: ON'or'Sync Players power: OFF';sync.BackgroundColor3=settings.syncRosterPower and blue or surface
 end,settings.syncRosterPower and blue or surface);sync.Name='SyncRosterPower'
 local bottom=#fields*48+52
 button(root,'Apply All',0,bottom,(W-16)/2,34,function()for k,b in pairs(edits)do app:applyHUD(k,b.Text)end end,blue)
 button(root,'Reset HUD',(W)/2,bottom,(W-16)/2,34,function()app:resetHUD()end)
end
