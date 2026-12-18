local hudRefs={};for _,v in pairs(debug.getupvalues(require(RS.Client.UI).SetHUD))do if type(v)=='table'and v.wave and v.best then hudRefs=v;break end end
function app:applyHUD(key,value)
 value=math.max(0,math.floor(tonumber(value)or 0));settings.hud[key]=value;save()
 local targets={};local ref=hudRefs[key];if key=='level'then ref=hudRefs.level end
 if typeof(ref)=='Instance'and ref:IsA('TextLabel')then targets[ref]=key=='wave'and'WAVE '..value or key=='best'and'BEST '..value or Kit.fmt(value)end
 if key=='unitLevel'then for _,n in ipairs(ctx.hud:GetDescendants())do if n:IsA('TextLabel')and n.Text:match('^LV%d+$')then targets[n]='LV'..value end end end
 if key=='xp'then assert(hudRefs.xp and hudRefs.xp.set,'Native XP bar unavailable');value=math.clamp(value,0,99);hudRefs.xp.set(value/100,value..'%');tell('Applied XP bar');return 1 end
 local count=0
 for n,t in pairs(targets)do count+=1;if not self.hudValues[n]then self.hudValues[n]=n.Text end;n.Text=t
  self.hudPinned=self.hudPinned or{};self.hudPinned[n]=t
  self.hudWatch=self.hudWatch or{};if not self.hudWatch[n]then self.hudWatch[n]=n:GetPropertyChangedSignal('Text'):Connect(function()local target=self.hudPinned[n];if target and n.Text~=target then self.hudValues[n]=n.Text;n.Text=target end end);table.insert(self.connections,self.hudWatch[n])end
 end
 assert(count>0,'No visible native HUD target for '..key);tell('Applied '..key..' display');return count
end
function app:resetHUD()
 self.hudPinned={};for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end;self.hudValues={}
 local real=ctx.data();if hudRefs.xp and hudRefs.xp.set then local level=real.level or 1;pcall(require(RS.Client.UI).Xp,{level=level,xp=real.xp or 0})end
 settings.hud={};save()
end
local function hudPage()
 local index=0;local fields={{'Player level','level'},{'Unit level','unitLevel'},{'Blue gems','gems'},{'Pink gems','paidGems'},{'Wave','wave'},{'XP %','xp'},{'Best','best'}}
 local edits={}
 local function apply(key,value)return app:applyHUD(key,value)end
 for _,field in ipairs(fields)do local name,key=field[1],field[2];local y=index*53;text(page,name,0,y,190,36);local b=box(page,settings.hud[key]or ctx.data()[key]or 0,205,y,160,36);edits[key]=b;button(page,'Apply',385,y,150,36,function()apply(key,tonumber(b.Text)or 0)end);index+=1 end
 button(page,'Apply All',0,390,260,38,function()for k,b in pairs(edits)do apply(k,tonumber(b.Text)or 0)end end)
 button(page,'Reset HUD',276,390,265,38,function()app:resetHUD()end)
 text(page,'Display changes are local to this client.',0,450,530,30,12)
end
