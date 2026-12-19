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
 tell('Applied '..key..' display');return count
end
function app:resetHUD()
 self.hudPinned={};for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end;self.hudValues={}
 local real=ctx.data();if hudRefs.xp and hudRefs.xp.set then local level=real.level or 1;pcall(require(clientModule('UI')).Xp,{level=level,xp=real.xp or 0})end
 for _,key in ipairs({'gems','paidGems'})do state[key]=real[key]end
 settings.hud={};save(true);refreshNative()
end
local function hudPage()
 local fields={{'Player level','level'},{'Unit level','unitLevel'},{'Blue gems','gems'},{'Pink gems','paidGems'},{'Combat power','power'},{'Wave','wave'},{'XP %','xp'},{'Best','best'}}
 local edits={}
 for i,field in ipairs(fields)do
  local label,key=field[1],field[2];local y=(i-1)*48
  text(page,label,0,y,W*.39,32,12)
  local b=box(page,settings.hud[key]or(key=='power'and realMeta.TeamPower(ctx.data()))or ctx.data()[key]or 0,W*.4,y,W*.33,32);edits[key]=b;b.Name='HUD_'..key
  button(page,'Apply',W*.76,y,W*.24,32,function()app:applyHUD(key,b.Text)end).Name='ApplyHUD_'..key
 end
 local bottom=#fields*48+16
 button(page,'Apply All',0,bottom,(W-8)/2,34,function()for k,b in pairs(edits)do app:applyHUD(k,b.Text)end end,blue)
 button(page,'Reset HUD',(W+8)/2,bottom,(W-8)/2,34,function()app:resetHUD()end)
end
