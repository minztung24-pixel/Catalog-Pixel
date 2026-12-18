-- Anime Pixel Legends local catalog. v1.0.1
local P=game:GetService('Players');local player=P.LocalPlayer;local RS=game:GetService('ReplicatedStorage');local H=game:GetService('HttpService')
assert(game.GameId==10774764208,'Open Anime Pixel Legends before running this loader')
local env=getgenv();if env.APLPreview then env.APLPreview:close()end
for _,old in ipairs(player.PlayerGui:GetChildren())do if old.Name=='APLPreview'or old.Name=='APLNativePreview'then old:Destroy()end end
local Defs=require(RS.Shared.Defs);local Equip=require(RS.Shared.Equip);local Pets=require(RS.Shared.Pets)
local Kit=require(RS.Client.UIKit);local liveTrade=require(RS.Client.TradeUI)
local ctx
for _,v in pairs(debug.getupvalues(liveTrade.Show))do if type(v)=='table'and v.hud and v.sprite and v.data then ctx=v;break end end
assert(ctx,'Native UI is still loading; run again when the lobby is ready')
local app={version='1.0.1',connections={},spawned={},bag={owned={},gear={},petBag={}},hudValues={},dead=false}
env.APLPreview=app
local settingsPath='APLPreview-v1-'..player.UserId..'.json';local settings={units={},gear={},pets={},items={},hud={},partner='',evo=true,skin=false,team=false}
if type(readfile)=='function'then local ok,value=pcall(function()return H:JSONDecode(readfile(settingsPath))end);if ok and type(value)=='table'and value.schema==1 then for k in pairs(settings)do if typeof(value[k])==typeof(settings[k])then settings[k]=value[k]end end end end
local function save()if type(writefile)=='function'then settings.schema=1;pcall(writefile,settingsPath,H:JSONEncode(settings))end end
local function make(class,parent,props)local n=Instance.new(class);for k,v in pairs(props or{})do n[k]=v end;n.Parent=parent;return n end
local gui=make('ScreenGui',player.PlayerGui,{Name='APLPreview',ResetOnSpawn=false,DisplayOrder=70,ZIndexBehavior=Enum.ZIndexBehavior.Sibling});app.gui=gui
local nativeGui=make('ScreenGui',player.PlayerGui,{Name='APLNativePreview',ResetOnSpawn=false,DisplayOrder=75,ZIndexBehavior=Enum.ZIndexBehavior.Sibling});app.nativeGui=nativeGui
local nativeHud=make('Frame',nativeGui,{Name='HUD',Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local originalScreen=ctx.hud:FindFirstAncestorOfClass('ScreenGui')
if originalScreen then nativeGui.ScreenInsets=originalScreen.ScreenInsets;nativeGui.IgnoreGuiInset=originalScreen.IgnoreGuiInset end
local nativeScale=make('UIScale',nativeHud,{Scale=1})
local sourceScale=ctx.hud:FindFirstChildOfClass('UIScale')
local function syncNativeLayout()
 nativeHud.Size=ctx.hud.Size;nativeHud.Position=ctx.hud.Position;nativeHud.AnchorPoint=ctx.hud.AnchorPoint
 nativeScale.Scale=sourceScale and sourceScale.Scale or 1
end
syncNativeLayout()
for _,property in ipairs({'Size','Position','AnchorPoint'})do table.insert(app.connections,ctx.hud:GetPropertyChangedSignal(property):Connect(syncNativeLayout))end
if sourceScale then table.insert(app.connections,sourceScale:GetPropertyChangedSignal('Scale'):Connect(syncNativeLayout))end
local function copied(value,seen)if type(value)~='table'then return value end;seen=seen or{};if seen[value]then return seen[value]end;local result={};seen[value]=result;for k,v in pairs(value)do result[k]=copied(v,seen)end;return result end
local function data()local d=copied(ctx.data());d.owned=d.owned or{};d.lv=d.lv or{};d.evo=d.evo or{};d.gear=d.gear or{};d.petBag=d.petBag or{};for k,v in pairs(app.bag.owned)do d.owned[k]=v.stars or 0;d.lv[k]=v.level;d.evo[k]=v.evo end;for k,v in pairs(app.bag.gear)do d.gear[k]=v end;for k,v in pairs(app.bag.petBag)do d.petBag[k]=v end;for k,v in pairs(settings.items)do local def=Pets.Stack[k];if def and def.field then d[def.field]=(d[def.field]or 0)+v end end;return d end
local status;local function tell(s)if status then status.Text=tostring(s)end end
local tradeState;local native;local event=Instance.new('BindableEvent');app.event=event
local function empty()return {gear={},pets={},chars={},eggs={}}end
local function refreshTrade()if tradeState then native.Show(tradeState)end end
local function localCall(action,kind,id,count)
 if action=='cancel'then tradeState=nil;native.Event('closed',{msg='Preview closed'});return {ok=true}end
 if not tradeState then return {ok=false,msg='Open a preview first'}end
 if action=='ready'then tradeState.youReady=kind;refreshTrade();return {ok=true}end
 if action=='add'or action=='remove'then
  local key=({gear='gear',pet='pets',char='chars',egg='eggs'})[kind];if not key then return {ok=false,msg='Unsupported type'}end
  local list=tradeState.you[key]
  if action=='remove'then for i=#list,1,-1 do local v=list[i];if v.id==id or v.k==id then table.remove(list,i)end end
  else
   local d=data();local entry=kind=='gear'and d.gear[id]or kind=='pet'and d.petBag[id]or kind=='char'and d.owned[id]
   if kind=='egg'then entry={k=id,n=math.clamp(tonumber(count)or 1,1,9999)}elseif entry then entry=copied(entry);entry.id=id end
   if not entry then return {ok=false,msg='Item is not in the preview bag'}end
   for _,v in ipairs(list)do if v.id and v.id==entry.id or v.k and v.k==entry.k then return {ok=true}end end
   table.insert(list,entry)
  end
  tradeState.youReady=false;refreshTrade();return {ok=true}
 end
 return {ok=false,msg='Local preview only'}
end
local fakeNet={Func=function()return {InvokeServer=function(_,...)return localCall(...)end}end,Event=function()return {OnClientEvent=event.Event}end}
assert(type(decompile)=='function','This build requires a client with decompile support for the original Trade UI')
local source=assert(decompile(RS.Client.TradeUI));local chunk=assert(loadstring(source,'APL.NativeTrade'))
local scope=setmetatable({script=RS.Client.TradeUI,require=function(module)if module==RS.Shared.Net then return fakeNet end;return require(module)end},{__index=getfenv()})
setfenv(chunk,scope);native=chunk();app.native=native
local nativeCtx=table.clone(ctx);nativeCtx.hud=nativeHud;nativeCtx.data=data;nativeCtx.closeAll=function()for _,n in ipairs(nativeHud:GetChildren())do if n:IsA('GuiObject')then n.Visible=false end end end;nativeCtx.toast=tell
native.Init(nativeCtx)
function app:openTrade(name)
 settings.partner=tostring(name or settings.partner):match('^%s*(.-)%s*$');save()
 tradeState={partner=settings.partner~=''and settings.partner or 'Preview Partner',you=empty(),them=empty(),youReady=false,themReady=false}
 native.Show(tradeState);return tradeState
end
function app:partnerReady()if tradeState then tradeState.themReady=not tradeState.themReady;refreshTrade()end end
function app:offer(kind,id,theirs)
 if not tradeState then self:openTrade()end
 if not theirs then return localCall('add',kind,id)end
 local d=data();local entry=kind=='gear'and d.gear[id]or kind=='pet'and d.petBag[id];if entry then entry=copied(entry);entry.id=id;table.insert(tradeState.them[kind=='gear'and'gear'or'pets'],entry);tradeState.youReady=false;refreshTrade()end
end
local blue=Color3.fromRGB(52,111,187);local bg=Color3.fromRGB(19,22,31);local muted=Color3.fromRGB(160,174,194)
local function round(n)make('UICorner',n,{CornerRadius=UDim.new(0,7)});make('UIStroke',n,{Color=Color3.fromRGB(61,76,98),Thickness=1})end
local panel=make('Frame',gui,{Name='Window',BackgroundColor3=bg,Size=UDim2.fromOffset(570,690),Position=UDim2.fromScale(.03,.12)});round(panel)
local scale=make('UIScale',panel,{Scale=1});local function resize()local size=workspace.CurrentCamera.ViewportSize;scale.Scale=math.min(1,(size.Y-65)/690,(size.X-24)/570)end;resize();table.insert(app.connections,workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'):Connect(resize))
local function text(parent,value,x,y,w,h,size)local n=make('TextLabel',parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,TextColor3=Color3.new(1,1,1),TextSize=size or 14,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true});return n end
local function button(parent,value,x,y,w,h,callback,color)local b=make('TextButton',parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=color or blue,TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=true});round(b);b.Activated:Connect(function()local ok,why=pcall(callback);if not ok then tell(why)end end);return b end
local function box(parent,value,x,y,w,h)local b=make('TextBox',parent,{Text=tostring(value),Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=Color3.fromRGB(31,36,48),TextColor3=Color3.new(1,1,1),Font=Enum.Font.Gotham,TextSize=14,ClearTextOnFocus=false});round(b);return b end
text(panel,'ANIME PIXEL LEGENDS',18,8,390,30,18);text(panel,'Catalog v1.0.1 · Local preview',18,37,390,20,11)
local collapsed=false
button(panel,'—',470,12,38,32,function()collapsed=not collapsed;for _,n in ipairs(panel:GetChildren())do if n:IsA('GuiObject')and n.Position.Y.Offset>=65 then n.Visible=not collapsed end end;panel.Size=UDim2.fromOffset(570,collapsed and 65 or 690)end)
button(panel,'X',516,12,36,32,function()app:close()end,Color3.fromRGB(159,57,67))
local dragging,start,origin;local input=game:GetService('UserInputService')
panel.InputBegan:Connect(function(io)if io.UserInputType==Enum.UserInputType.MouseButton1 and input:GetMouseLocation().Y-panel.AbsolutePosition.Y<62 then dragging=true;start=io.Position;origin=panel.Position end end)
table.insert(app.connections,input.InputChanged:Connect(function(io)if dragging and io.UserInputType==Enum.UserInputType.MouseMovement then local d=io.Position-start;panel.Position=origin+UDim2.fromOffset(d.X,d.Y)end end))
table.insert(app.connections,input.InputEnded:Connect(function(io)if io.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end))
local page=make('Frame',panel,{Name='Page',Position=UDim2.fromOffset(14,112),Size=UDim2.fromOffset(542,548),BackgroundTransparency=1})
status=text(panel,'Ready · only this client sees preview changes',16,664,535,20,11);status.TextColor3=muted
local selected,category='','Units';local subtype='Gear';local rarity=0;local query='';local render
local opts={grade=5,level=80,amount=1,gearLevel=10,tier=100,lock=false}
local function rarityName(n,kind)local info=kind=='Gear'and Equip.Rarities[n]or kind=='Pet'and Pets.Rarities[n]or(n==6 and Defs.DivineRarity or n==5 and Defs.SecretRarity or Defs.Rarities[n]);return info and info.name or tostring(n)end
local function rows()
 local list={};local defs=category=='Units'and Defs.Chars or subtype=='Gear'and Equip.Defs or subtype=='Pet'and Pets.Defs or Pets.Stack
 for key,def in pairs(defs)do if type(def)=='table'and type(key)=='string'then local name=def.name or def.base and def.base.name or key;local r=category=='Units'and(def.born and(def.divine and 6 or 5)or def.rarity)or def.rarity or def.r or 0
  if (rarity==0 or r==rarity)and(name..' '..key):lower():find(query:lower(),1,true)then table.insert(list,{key=key,name=name,rarity=r,def=def})end
 end end;table.sort(list,function(a,b)return a.rarity==b.rarity and a.name<b.name or a.rarity>b.rarity end);return list
end
function app:add(kind,key,spawn)
 if kind=='Units'then
  assert(Defs.Chars[key]);local v={key=key,stars=opts.grade,level=opts.level,lv=opts.level,evo=settings.evo,skin=settings.skin,dupes=0,medals=0}
  local previous=settings.units[key];v.dupes=(previous and previous.dupes)or 0;v.medals=(previous and previous.medals)or 0;v.team=settings.team;settings.units[key]=v;app.bag.owned[key]=v
  if spawn then app:spawn(key,v)end
 elseif kind=='Gear'then
  assert(Equip.Defs[key]);local stats=Equip.Perfect(key)or{};for stat in pairs(stats)do if stat~='x'then local low,high=Equip.RollRange(key,stat);stats[stat]=low+(high-low)*opts.tier/100 end end;stats.x=opts.tier==100 and 1 or nil;local v={t=key,r=Equip.Defs[key].r,l=opts.gearLevel,s=stats,lock=opts.lock}
  local id='APL_'..H:GenerateGUID(false);app.bag.gear[id]=v;settings.gear[id]=v
 elseif kind=='Pet'then
  assert(Pets.Defs[key]);local id='APL_'..H:GenerateGUID(false);local v={k=key,s=1.25,st=opts.grade,sh=settings.skin};app.bag.petBag[id]=v;settings.pets[id]=v
 else assert(Pets.Stack[key]);settings.items[key]=math.clamp((settings.items[key]or 0)+opts.amount,0,9999)end
 save();tell('Added '..key..' to local preview bag')
end
local stage=make('Frame',gui,{Name='UnitStage',BackgroundTransparency=1,Size=UDim2.new(.55,0,.32,0),Position=UDim2.fromScale(.42,.62),ZIndex=2})
function app:spawn(key,v)
 if self.spawned[key]then self.spawned[key]:Destroy();self.spawned[key]=nil end
 local slot=0;for _ in pairs(self.spawned)do slot+=1 end
 local node=make('Frame',stage,{Name=key,BackgroundTransparency=1,Size=UDim2.fromOffset(125,170),Position=UDim2.new((slot%5)/5,0,math.floor(slot/5)*.4,0)})
 ctx.sprite(node,key,v.evo,{Size=UDim2.fromOffset(120,135),Position=UDim2.fromOffset(0,0),skin=v.skin,ZIndex=3})
 text(node,(v.team and '[TEAM] 'or '')..(Defs.Chars[key].name or key)..' · Lv '..v.level,0,137,125,30,11);self.spawned[key]=node
end
local function drawBag()
 nativeCtx.closeAll();local dim,body=Kit.window(nativeHud,'APLBag',920,620,'PREVIEW BAG',nil,60);local scroll=make('ScrollingFrame',body,{Size=UDim2.new(1,-40,1,-50),Position=UDim2.fromOffset(20,30),BackgroundTransparency=1,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),ScrollBarThickness=5});make('UIGridLayout',scroll,{CellSize=UDim2.fromOffset(130,150),CellPadding=UDim2.fromOffset(12,12)})
 for kind,items in pairs({gear=app.bag.gear,pet=app.bag.petBag,char=app.bag.owned})do for id,v in pairs(items)do local item=copied(v);item.id=id;local cell=native.Cell(scroll,kind,kind=='char'and id or item,{size=125,ZIndex=65});cell.Activated:Connect(function()if kind=='char'then app:spawn(v.key or id,v)else app:offer(kind,id,false)end end)end end
 for id,n in pairs(settings.items)do local cell=native.Cell(scroll,'egg',{k=id,n=n},{size=125,ZIndex=65});cell.Activated:Connect(function()if not tradeState then app:openTrade()end;localCall('add','egg',id,n)end)end
 Kit.open(dim)
end
local function selection(parent,row)
 text(parent,row.name..' ('..rarityName(row.rarity,category=='Units'and'Unit'or subtype)..')',10,4,500,30,15)
 local grade=box(parent,opts.grade,8,42,55,30);local level=box(parent,category=='Units'and opts.level or opts.gearLevel,72,42,55,30);local amount=box(parent,opts.amount,136,42,55,30)
 grade.FocusLost:Connect(function()opts.grade=math.clamp(math.floor(tonumber(grade.Text)or 5),0,5)end);level.FocusLost:Connect(function()opts.level=math.clamp(math.floor(tonumber(level.Text)or 80),1,1000);opts.gearLevel=math.clamp(opts.level,0,10)end);amount.FocusLost:Connect(function()opts.amount=math.clamp(math.floor(tonumber(amount.Text)or 1),1,9999)end)
 button(parent,'Evo: '..tostring(settings.evo),201,42,100,30,function()settings.evo=not settings.evo;save();render()end)
 button(parent,'Skin: '..tostring(settings.skin),310,42,100,30,function()settings.skin=not settings.skin;save();render()end)
 button(parent,'Team: '..tostring(settings.team),417,42,110,30,function()settings.team=not settings.team;save();render()end)
 local kind=category=='Units'and 'Units'or subtype
 button(parent,category=='Units'and'Spawn'or'+ Add to Bag',8,84,249,36,function()app:add(kind,row.key,category=='Units');end)
 button(parent,'Open Bag',269,84,258,36,drawBag)
 button(parent,'Add ALL '..(category=='Units'and'Units'or subtype),8,132,249,35,function()for _,r in ipairs(rows())do app:add(kind,r.key,false)end;tell('All matching '..kind..' added')end)
 button(parent,'Clear previews',269,132,258,35,function()settings.units={};settings.gear={};settings.pets={};settings.items={};app.bag={owned={},gear={},petBag={}};for _,n in pairs(app.spawned)do n:Destroy()end;app.spawned={};save();tell('Local previews cleared')end,Color3.fromRGB(152,52,66))
 if category=='Units'then
  button(parent,'+5 Dupes',8,179,160,32,function()app:add('Units',row.key,false);local v=settings.units[row.key];v.dupes=(v.dupes or 0)+5;save()end)
  button(parent,'+10 Medals',180,179,160,32,function()if not settings.units[row.key]then app:add('Units',row.key,false)end;local v=settings.units[row.key];v.medals=(v.medals or 0)+10;save()end)
  button(parent,'Set Favorite',352,179,175,32,function()settings.units[row.key]=settings.units[row.key]or{key=row.key,level=opts.level};settings.units[row.key].favorite=true;save();tell('Favorite saved')end)
 else button(parent,'Lock: '..tostring(opts.lock),8,179,160,32,function()opts.lock=not opts.lock;render()end);local tier=box(parent,opts.tier,180,179,160,32);tier.FocusLost:Connect(function()opts.tier=math.clamp(tonumber(tier.Text)or 100,0,100)end);button(parent,'Offer to partner',352,179,175,32,function()local list=kind=='Gear'and app.bag.gear or app.bag.petBag;local id=next(list);assert(id,'Add an item first');app:offer(kind=='Gear'and'gear'or'pet',id,true)end)end
end
local function tradePage()
 local target=box(page,settings.partner,0,8,355,38);target.PlaceholderText='Opponent username'
 button(page,'Spawn / Open Trade',365,8,176,38,function()app:openTrade(target.Text)end)
 button(page,'Open native Trade',0,58,260,38,function()app:openTrade(target.Text)end)
 button(page,'Partner Ready',276,58,265,38,function()app:partnerReady()end)
 button(page,'Preview Bag',0,108,260,38,drawBag);button(page,'Clear Trade',276,108,265,38,function()localCall('cancel')end)
 local list=make('ScrollingFrame',page,{Size=UDim2.fromOffset(541,235),Position=UDim2.fromOffset(0,164),BackgroundTransparency=1,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new()});make('UIListLayout',list,{Padding=UDim.new(0,8)})
 for _,p in ipairs(P:GetPlayers())do local b=make('TextButton',list,{Text=p.DisplayName..'  @'..p.Name,Size=UDim2.new(1,-10,0,42),BackgroundColor3=Color3.fromRGB(32,40,53),TextColor3=Color3.new(1,1,1),Font=Enum.Font.Gotham,TextSize=14});round(b);b.Activated:Connect(function()target.Text=p.Name;settings.partner=p.Name;save()end)end
 text(page,'The original game Trade UI is used for local offers. Fighters follow the game rule: they cannot be traded.',4,420,525,56,13)
 button(page,'Thu nhỏ',0,488,260,38,function()
  panel.Visible=false
  if app.mini then app.mini:Destroy()end
  local m=make('Frame',gui,{Name='MiniTrade',Size=UDim2.fromOffset(560,110),Position=UDim2.fromScale(.3,.35),BackgroundColor3=bg});round(m);app.mini=m
  text(m,'TRADE',12,5,200,24,14);local name=box(m,target.Text,12,46,260,40)
  button(m,'Spawn',282,46,120,40,function()app:openTrade(name.Text)end)
  button(m,'Send Trade',414,46,134,40,function()app:openTrade(name.Text)end)
  button(m,'Mở rộng',414,5,134,28,function()m:Destroy();app.mini=nil;panel.Visible=true end)
  button(m,'Clear',282,5,120,28,function()name.Text='';settings.partner='';save()end,Color3.fromRGB(152,52,66))
 end)
 button(page,'Hidden: OFF',276,488,265,38,function()stage.Visible=not stage.Visible;tell(stage.Visible and'Preview units visible'or'Preview units hidden')end)
end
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
function render()
 page:ClearAllChildren()
 if category=='Shop'then return end
 if category=='Trade'then tradePage();return end
 if category=='More'then hudPage();return end
 local search=box(page,query,0,0,541,36);search.PlaceholderText=category=='Units'and'Search fighter...'or'Search item...';search.FocusLost:Connect(function()query=search.Text;render()end)
 local types=category=='Units'and{'All','Div','Sec','Myth','Leg','Epic'}or{'Pet','Gear','Item'}
 for i,name in ipairs(types)do button(page,name,(i-1)*(541/#types),47,541/#types-6,30,function()if category=='Units'then rarity=({0,6,5,4,3,2})[i]else subtype=name end;selected='';render()end)end
 local list=make('ScrollingFrame',page,{Name='Catalog',Position=UDim2.fromOffset(0,88),Size=UDim2.fromOffset(541,226),BackgroundTransparency=1,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),ScrollBarThickness=5});make('UIListLayout',list,{Padding=UDim.new(0,6)})
 local all=rows();if selected==''and all[1]then selected=all[1].key end
 local chosen
 for _,row in ipairs(all)do
  if row.key==selected then chosen=row end
  local card=make('Frame',list,{Name='Row_'..row.key,Size=UDim2.new(1,-8,0,64),BackgroundColor3=selected==row.key and Color3.fromRGB(38,66,58)or Color3.fromRGB(31,36,48)});round(card)
  if category=='Units'then pcall(ctx.sprite,card,row.key,false,{Size=UDim2.fromOffset(50,54),Position=UDim2.fromOffset(4,4)})
  elseif subtype=='Gear'then pcall(Kit.gearCell,card,{t=row.key,r=row.rarity,l=0,s=Equip.Perfect(row.key)},{size=52,ZIndex=3})
  elseif subtype=='Pet'then pcall(require(RS.Client.PetsUI).Cell,card,{k=row.key,s=1,st=0},{size=52,ZIndex=3})end
  text(card,row.name,64,4,315,28,14);local sub=text(card,(category=='Units'and'Fighter'or subtype)..' · '..rarityName(row.rarity,category=='Units'and'Unit'or subtype),64,32,315,20,11);sub.TextColor3=muted
  button(card,'Select',416,12,100,38,function()selected=row.key;render()end)
 end
 if chosen then local detail=make('Frame',page,{Name='Selection',Size=UDim2.fromOffset(541,220),Position=UDim2.fromOffset(0,324),BackgroundColor3=Color3.fromRGB(23,28,39)});round(detail);selection(detail,chosen)end
 tell(#all..' matching entries · v'..app.version)
end
for i,name in ipairs({'Units','Items','Shop','Trade','More'})do button(panel,name,14+(i-1)*109,70,103,32,function()category=name;selected='';rarity=0;query='';render()end)end
function app:close()
 if self.dead then return end;self.dead=true;save()
 tradeState=nil;pcall(native.Event,'closed',{msg='Preview closed'});event:Destroy()
 for _,c in ipairs(self.connections)do c:Disconnect()end
 self.hudPinned={};for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end
 for _,n in ipairs(nativeHud:GetChildren())do Kit.isOngoing[n]=nil end
 gui:Destroy();nativeGui:Destroy();if env.APLPreview==self then env.APLPreview=nil end
end
gui.Destroying:Connect(function()app:close()end)
for key,v in pairs(settings.units)do if Defs.Chars[key]and type(v)=='table'then app.bag.owned[key]=v end end
for key,v in pairs(settings.gear)do if type(v)=='table'and Equip.Defs[v.t]then app.bag.gear[key]=v end end
for key,v in pairs(settings.pets)do if type(v)=='table'and Pets.Defs[v.k]then app.bag.petBag[key]=v end end
app.data=data;app.render=render;app.settings=settings;app.options=opts;app.drawBag=drawBag;app.rows=rows
for key,value in pairs(settings.hud)do pcall(app.applyHUD,app,key,value)end
render();return app
