-- Anime Pixel Legends local catalog. v2.0.0
local P=game:GetService('Players')
local player=P.LocalPlayer
local RS=game:GetService('ReplicatedStorage')
local H=game:GetService('HttpService')
local input=game:GetService('UserInputService')
assert(game.GameId==10774764208,'Open the supported game before running Catalog Pixel')
local env=getgenv()
if env.APLPreview and type(env.APLPreview.close)=='function'then env.APLPreview:close()end
for _,old in ipairs(player.PlayerGui:GetChildren())do
 if old.Name=='APLPreview'or old.Name=='APLNativePreview'then old:Destroy()end
end
local Defs=require(RS.Shared.Defs)
local Equip=require(RS.Shared.Equip)
local Pets=require(RS.Shared.Pets)
local function copied(v,seen)
 if type(v)~='table'then return v end
 seen=seen or{};if seen[v]then return seen[v]end
 local result={};seen[v]=result
 for k,z in pairs(v)do result[k]=copied(z,seen)end
 return result
end
local function findContext(module)
 local seen={}
 local function scan(f,depth)
  if type(f)~='function'or seen[f]or depth>5 then return end;seen[f]=true
  for _,v in pairs(debug.getupvalues(f))do
   if type(v)=='table'and v.data and(v.hud or v.units)then return v end
   if type(v)=='function'then local found=scan(v,depth+1);if found then return found end end
  end
 end
 for _,f in pairs(require(module))do local c=scan(f,0);if c then return c end end
end
local ctx=assert(findContext(RS.Client.TradeUI),'Wait for the game interface to finish loading')
local app={version='2.0.0',connections={},hudValues={},dead=false,modules={},initialized={},errors={}}
env.APLPreview=app
local baseline=copied(ctx.data())
local state=copied(baseline)
local settingsPath='CatalogPixel-v2-'..player.UserId..'.json'
local settings={schema=2,patch={},removed={},hud={},partner='',botLevel=50}
local function readSettings(path)
 if type(readfile)~='function'then return end
 local ok,v=pcall(function()return H:JSONDecode(readfile(path))end)
 if ok and type(v)=='table'then return v end
end
local saved=readSettings(settingsPath)
if saved and saved.schema==2 then settings=saved
else
 local legacy=readSettings('APLPreview-v1-'..player.UserId..'.json')
 if legacy then
  settings.hud=legacy.hud or{};settings.partner=legacy.partner or''
  settings.patch={owned={},lv={},evo={},dupes={},gear=legacy.gear or{},petBag={}}
  for k,v in pairs(legacy.units or{})do
   if Defs.Chars[k]then settings.patch.owned[k]=v.stars or 0;settings.patch.lv[k]=v.level or 1;settings.patch.evo[k]=v.evo==true;settings.patch.dupes[k]=v.dupes or 0 end
  end
  for id,v in pairs(legacy.pets or{})do
   if Pets.Defs[v.k]then v=copied(v);if type(v.s)~='table'then v.s=Pets.CleanRoll(v.k,{})end
    if type(v.sh)=='boolean'then v.sh=v.sh and Pets.SHINY_ON or nil end
    settings.patch.petBag[id]=v
   end
  end
  for k,n in pairs(legacy.items or{})do local def=Pets.Stack[k];if def then settings.patch[def.field]=(baseline[def.field]or 0)+n end end
 end
end
for k,v in pairs(settings.patch or{})do
 if type(v)=='table'then state[k]=state[k]or{};for id,item in pairs(v)do state[k][id]=copied(item)end
 else state[k]=v end
end
for k,v in pairs(settings.removed or{})do
 if type(v)=='table'and type(state[k])=='table'then for _,id in ipairs(v)do state[k][id]=nil end
 elseif v==true then state[k]=nil end
end
for _,k in ipairs({'owned','lv','evo','dupes','gear','petBag','equip','petIndex','team','teamSlots'})do state[k]=state[k]or{}end
local tracked={'owned','lv','evo','dupes','gear','petBag','equip','petIndex','petSkinOn','petSkinHide','petId','petSeq','team','teamSlot','teams','baseForm','favorite'}
for _,def in pairs(Pets.Stack)do table.insert(tracked,def.field)end
local function same(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not same(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local function save()
 settings.patch={};settings.removed={}
 for _,k in ipairs(tracked)do
  local v,b=state[k],baseline[k]
  if type(v)=='table'then
   local diff,removed={},{}
   for id,item in pairs(v)do if not same(item,type(b)=='table'and b[id]or nil)then diff[id]=copied(item)end end
   if type(b)=='table'then for id in pairs(b)do if v[id]==nil then table.insert(removed,id)end end end
   if next(diff)then settings.patch[k]=diff end
   if #removed>0 then settings.removed[k]=removed end
  elseif v~=b then if v==nil then settings.removed[k]=true else settings.patch[k]=v end end
 end
 if type(writefile)=='function'then local ok,err=pcall(writefile,settingsPath,H:JSONEncode(settings));if not ok then table.insert(app.errors,tostring(err))end end
end
local function data()return state end
local status
local function tell(s)if status then status.Text=tostring(s)end end
local function make(class,parent,props)
 local n=Instance.new(class);for k,v in pairs(props or{})do n[k]=v end;n.Parent=parent;return n
end
local gui=make('ScreenGui',player.PlayerGui,{Name='APLPreview',ResetOnSpawn=false,DisplayOrder=1000,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local nativeGui=make('ScreenGui',player.PlayerGui,{Name='APLNativePreview',ResetOnSpawn=false,DisplayOrder=800,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
app.gui=gui;app.nativeGui=nativeGui
local nativeHud=make('Frame',nativeGui,{Name='HUD',Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
local originalScreen=ctx.hud:FindFirstAncestorOfClass('ScreenGui')
if originalScreen then nativeGui.ScreenInsets=originalScreen.ScreenInsets;nativeGui.IgnoreGuiInset=originalScreen.IgnoreGuiInset;gui.ScreenInsets=originalScreen.ScreenInsets;gui.IgnoreGuiInset=originalScreen.IgnoreGuiInset end
local nativeScale=make('UIScale',nativeHud,{Scale=1})
local sourceScale=ctx.hud:FindFirstChildOfClass('UIScale')
local function syncNativeLayout()
 nativeHud.Size=ctx.hud.Size;nativeHud.Position=ctx.hud.Position;nativeHud.AnchorPoint=ctx.hud.AnchorPoint
 nativeScale.Scale=sourceScale and sourceScale.Scale or 1
end
syncNativeLayout()
for _,property in ipairs({'Size','Position','AnchorPoint'})do table.insert(app.connections,ctx.hud:GetPropertyChangedSignal(property):Connect(syncNativeLayout))end
if sourceScale then table.insert(app.connections,sourceScale:GetPropertyChangedSignal('Scale'):Connect(syncNativeLayout))end
local function amount(v)return math.clamp(math.floor(tonumber(v)or 1),1,9999)end
local function qualityRange(grades,id)
 for i,g in ipairs(grades)do if g.id==id then return g.min,(grades[i-1]and grades[i-1].min or 1)end end
 error('Unknown quality: '..tostring(id))
end
local function rollGear(key,grade,level)
 local def=assert(Equip.Defs[key]);local lo,hi=qualityRange(Equip.Grades,grade)
 local stats={}
 -- One random percentile per piece keeps every stat inside the requested native grade.
 local q=grade=='X'and 1 or lo+(hi-lo)*(.08+math.random()*.84)
 for _,stat in ipairs(def.stats)do local low,high=Equip.RollRange(key,stat);stats[stat]=low+(high-low)*q end
 if grade=='X'then stats.x=1 end
 local item={t=key,r=def.r,l=level,s=stats}
 assert(Equip.Grade(item).id==grade,'Native gear grade mismatch')
 return item
end
local function rollPet(key,grade,stars,shiny,form)
 local def=assert(Pets.Defs[key]);local lo,hi=qualityRange(Pets.Grades,grade)
 local q=lo+(hi-lo)*(.12+math.random()*.76)
 local stats=Pets.NewRoll(key,function()return q end)
 local sh
 if shiny and def.canShiny then
  local selectedForm=def.shinyForms and(form=='Random'and math.random(def.shinyForms)or math.clamp(tonumber(form)or 1,1,def.shinyForms))or true
  sh=Pets.ShOfForm(selectedForm)
 end
 assert(Pets.Grade(key,stats).id==grade,'Native pet grade mismatch')
 return {k=key,s=stats,st=stars,sh=sh}
end
local opts={bagAmount=1,spawnAmount=1,amount=1,quality='S',stars=5,shiny=false,form='Random',gearLevel=0}
function app:addUnitCopies(key,n)
 local def=assert(Pets.UnitStacks[key],'This fighter has no inventory item in the game; use Spawn')
 state[def.field]=(state[def.field]or 0)+amount(n);save();tell('Added copies to Inventory');return state[def.field]
end
function app:spawnUnit(key,n)
 assert(Defs.Chars[key]);n=amount(n)
 if state.owned[key]==nil then state.owned[key]=0;state.lv[key]=1;state.evo[key]=Defs.Chars[key].born==true;n-=1 end
 state.dupes[key]=(state.dupes[key]or 0)+n;save();tell('Spawned in Heroes');return state.dupes[key]
end
function app:add(kind,key,n)
 n=amount(n or opts.amount);local ids={}
 if kind=='Units'then self:spawnUnit(key,n)
 elseif kind=='Gear'then
  for _=1,n do local id='CP_'..H:GenerateGUID(false);state.gear[id]=rollGear(key,opts.quality,opts.gearLevel);table.insert(ids,id)end
 elseif kind=='Pet'then
  for _=1,n do local item=rollPet(key,opts.quality,opts.stars,opts.shiny,opts.form);local id=Pets.Add(state,key,item.s,item.st,item.sh);table.insert(ids,id)end
 else local def=assert(Pets.Stack[key]);state[def.field]=(state[def.field]or 0)+n end
 save();tell('Added '..n..' '..key);return ids
end
app.data=data;app.settings=settings;app.options=opts;app.rollGear=rollGear;app.rollPet=rollPet

assert(type(decompile)=='function','Catalog Pixel requires native interface inspection support')
local native,Kit
local tradeState
local closeWindows,openNative,refreshNative,updatePetView
local localCall
local events={}
local fakeNet={}
function fakeNet.Func(name)return {InvokeServer=function(_,...)return localCall(name,...)end}end
function fakeNet.Event(name)
 if not events[name]then events[name]=Instance.new('BindableEvent')end
 return {OnClientEvent=events[name].Event,FireServer=function(_,...)return localCall(name,...)end}
end
local loadNative
local function sandboxRequire(module)
 if module==RS.Shared.Net then return fakeNet end
 if module==RS.Client.PlayerData then
  return {Get=data,Data=data,Changed=function()return {Disconnect=function()end}end,On=function()return {Disconnect=function()end}end,WaitForReplyData=function()end,Predict=function(fn,args)
   if type(fn)=='function'then local ok,result=pcall(fn,state,args);if ok then save();return result end end
  end}
 end
 if module.Parent==RS.Client and(module.Name=='UIKit'or module.Name=='Menus'or module.Name:match('UI$'))then return loadNative(module.Name)end
 return require(module)
end
loadNative=function(name)
 if app.modules[name]then return app.modules[name]end
 local module=assert(RS.Client:FindFirstChild(name),'Native module missing: '..name)
 local source=assert(decompile(module))
 -- Some inspectors emit the reserved word as a parameter type, which Luau cannot compile.
 source=source:gsub(':%s*function([,%)])',': any%1')
 local chunk,err=loadstring(source,'CatalogPixel.Native.'..name)
 assert(chunk,err)
 local scope=setmetatable({script=module,require=sandboxRequire},{__index=getfenv()})
 setfenv(chunk,scope)
 local result=chunk();app.modules[name]=result;return result
end
Kit=loadNative('UIKit')
native=loadNative('TradeUI');app.native=native
local function empty()return {gear={},pets={},chars={},eggs={}}end
closeWindows=function()
 for _,n in ipairs(nativeHud:GetChildren())do if n:IsA('GuiObject')then n.Visible=false end end
end
local function contextFor(name)
 local source=findContext(RS.Client[name])or ctx
 local c={}
 -- Read-only rendering helpers remain native; every navigation/mutation callback is replaced.
 for _,key in ipairs({'sprite','gradeBadge','blackout','crestImage','banner','medalSource','clock','rushRest'})do c[key]=source[key]or ctx[key]end
 c.hud=nativeHud;c.gui=nativeGui;c.hudScale=nativeScale
 c.hudRefs={heroesDots={}}
 c.data=data;c.closeAll=closeWindows;c.toast=tell;c.refresh=function()if refreshNative then refreshNative()end end
 c.openTeam=function()openNative('Units')end;c.openPets=function()openNative('Pet')end
 c.openBag=function()openNative('Item')end;c.openSmith=function()openNative('Gear')end
 c.openDetail=function(key)loadNative('TeamUI').OpenDetail(key)end
 c.openRoll=function()tell('Use the local catalog to add copies')end
 c.openCosmetics=function()tell('Select the native appearance from the catalog')end
 for _,k in ipairs({'hatch','openWbBag','openCrests','wearSkin','openRaid','openRush','buyPass'})do c[k]=function()tell('This action is outside the local catalog')end end
 c.useSecret=function(key)
  local def=Pets.UnitStacks[key];if not def or(state[def.field]or 0)<1 then return end
  state[def.field]-=1
  if state.owned[key]==nil then state.owned[key]=0;state.lv[key]=1;state.evo[key]=def.evo==true
  else state.owned[key]=math.min(Defs.MaxStars,(state.owned[key]or 0)+1)end
  save();refreshNative();return {ok=true}
 end
 return c
end
local function initNative(name)
 local m=loadNative(name)
 if not app.initialized[name]then
  app.initialized[name]=true
  local ok,err=pcall(m.Init,contextFor(name))
  if not ok then app.initialized[name]=nil;error(name..': '..tostring(err))end
 end
 return m
end
native.Init(contextFor('TradeUI'));app.initialized.TradeUI=true
openNative=function(kind,key)
 if kind=='Units'then initNative('LevelUI');initNative('BondUI');initNative('SkillUI');initNative('Menus');initNative('TeamUI').Open()
 elseif kind=='Pet'then initNative('PetsUI').Open('bag')
 elseif kind=='Gear'then initNative('Menus').OpenGear()
 else initNative('InventoryUI').Open(key)end
end
refreshNative=function()
 for _,name in ipairs({'InventoryUI','PetsUI','TeamUI','Menus'})do
  local m=app.initialized[name]and app.modules[name]
  if m then
   local fn=name=='Menus'and m.RefreshGear or m.Refresh
   if fn then local ok,err=pcall(fn);if not ok then table.insert(app.errors,name..': '..tostring(err))end end
  end
 end
end
local livePet=require(RS.Client.PetView)
local petView
local hiddenPets={}
updatePetView=function()
 if app.dead then return end
 if not petView then
  local live=livePet.Current()
  if not live or not live.root or not live.root.Parent then return end
  petView=loadNative('PetView');petView.Init({units=live.root.Parent})
 end
 local snap=Pets.Snap(state)
 if snap then snap.id=tostring(state.petId)..':'..tostring(snap.form)..':'..tostring(snap.skin);petView.Set(snap,true)else petView.Clear()end
 app.petOverride=true
end
table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function()
 if app.petOverride then
  local current=livePet.Current()
  if current and current.root and current.root.Parent then
   if hiddenPets[current.root]==nil then hiddenPets[current.root]=current.root.Visible end
   current.root.Visible=false
  end
 end
end))
local function restorePets()
 if petView then petView.Clear()end
 app.petOverride=false
 for n,visible in pairs(hiddenPets)do if n.Parent then n.Visible=visible end end
end
local function refreshTrade()if tradeState then native.Show(tradeState)end end
function app:openTrade(name)
 settings.partner=tostring(name or settings.partner):match('^%s*(.-)%s*$');save()
 tradeState={partner=settings.partner~=''and settings.partner or'Local Bot',you=empty(),them=empty(),youReady=false,themReady=false}
 native.Show(tradeState);return tradeState
end
function app:partnerReady()if tradeState then tradeState.themReady=not tradeState.themReady;refreshTrade()end end
local function tradeCall(action,kind,id,count)
 if action=='yes'then app:openTrade(settings.partner);return {ok=true}end
 if action=='no'then return {ok=true}end
 if action=='ask'then app:inviteBot();return {ok=true}end
 if action=='cancel'then tradeState=nil;native.Event('closed',{msg='Local trade closed'});return {ok=true}end
 if not tradeState then return {ok=false,msg='Open a local trade first'}end
 if action=='ready'then tradeState.youReady=kind==true;refreshTrade();return {ok=true}end
 if action=='add'or action=='remove'then
  local category=({gear='gear',pet='pets',char='chars',egg='eggs'})[kind]
  if not category then return {ok=false,msg='Unsupported offer type'}end
  local list=tradeState.you[category]
  if action=='remove'then
   for i=#list,1,-1 do if list[i].id==id or list[i].k==id then table.remove(list,i)end end
  else
   local item=kind=='gear'and state.gear[id]or kind=='pet'and state.petBag[id]
   if kind=='egg'then
    local available=Pets.Eggs(state,id);if available<1 then return {ok=false,msg='No copies available'}end
    local n=math.clamp(amount(count),1,available)
    for _,v in ipairs(list)do if v.k==id then v.n=math.min(available,v.n+n);tradeState.youReady=false;refreshTrade();return {ok=true}end end
    item={k=id,n=n}
   elseif item then item=copied(item);item.id=id
   else return {ok=false,msg='This item is not in the local bag'}end
   for _,v in ipairs(list)do if v.id and v.id==item.id then return {ok=true}end end
   table.insert(list,item)
  end
  tradeState.youReady=false;refreshTrade();return {ok=true}
 end
 return {ok=false,msg='Unsupported local trade action'}
end
localCall=function(channel,action,a,b,c)
 if channel=='Trade'then return tradeCall(action,a,b,c)end
 if channel=='Pet'then
  if action=='equip'then if not state.petBag[a]then return {ok=false,msg='Pet missing'}end;state.petId=a;updatePetView()
  elseif action=='unequip'then state.petId=nil;updatePetView()
  elseif action=='lock'then local item=state.petBag[a];if item then item.lk=b end
  elseif action=='shiny'then local item=state.petBag[a];if item and item.sh~=nil then item.sh=Pets.ShSet(item.sh,not Pets.ShOn(item.sh));updatePetView()end
  elseif action=='fuse'then
   local item,other=state.petBag[a],state.petBag[b]
   if not item or not other or item.k~=other.k or(item.st or 0)>=Pets.MaxStars then return {ok=false,msg='Choose a matching spare copy'}end
   item.st=(item.st or 0)+1;state.petBag[b]=nil;save();return {ok=true,stars=item.st}
  else return {ok=false,msg='Use Spawn in Catalog Pixel for local pet copies'}end
 elseif channel=='Gear'then
  if action=='equip'then
   if not state.owned[a]or not state.gear[c]then return {ok=false,msg='Choose a hero and a gear piece'}end
   for _,slots in pairs(state.equip)do for i,id in pairs(slots)do if id==c then slots[i]=''end end end
   state.equip[a]=state.equip[a]or{'',''};state.equip[a][math.clamp(tonumber(b)or 1,1,2)]=c
  elseif action=='unequip'then if state.equip[a]then state.equip[a][b]=''end
  elseif action=='lock'then if state.gear[a]then state.gear[a].lk=b end
  elseif action=='upgrade'then if state.gear[a]then state.gear[a].l=math.min(10,(state.gear[a].l or 0)+1)end
  else return {ok=false,msg='Use Catalog Pixel to spawn local gear'}end
 elseif channel=='Level'and action=='dupe'then
  if(state.dupes[a]or 0)<1 or(state.owned[a]or 0)>=Defs.MaxStars then return {ok=false,msg='No usable spare copies'}end
  state.dupes[a]-=1;state.owned[a]+=1;save();return {ok=true,stars=state.owned[a]}
 elseif channel=='Evolve'then state.evo[action]=true
 elseif channel=='SetTeam'then state.team=copied(action)
 elseif channel=='TeamSlot'then state.teamSlot=action
 elseif channel=='TeamSave'then state.teams=state.teams or{};state.teams[action]=copied(a)
 elseif channel=='TeamView'then return {ok=true}
 else return {ok=false,msg='This action is outside the local catalog'}end
 save();return {ok=true}
end
function app:inviteBot()
 assert(self.bot,'Spawn the local bot first')
 native.Event('request',{fromId=self.bot.id,from=self.bot.name,time=30})
end
function app:offer(kind,id,theirs,n)
 if not tradeState then self:openTrade()end
 if not theirs then return tradeCall('add',kind,id,n)end
 local item=kind=='gear'and state.gear[id]or kind=='pet'and state.petBag[id]
 if item then item=copied(item);item.id=id;table.insert(tradeState.them[kind=='gear'and'gear'or'pets'],item);tradeState.youReady=false;refreshTrade()end
end
app.openNative=openNative;app.refreshNative=refreshNative;app.localCall=localCall;app.tradeState=function()return tradeState end
app.restorePets=restorePets;app.nativeHud=nativeHud;app.initNative=initNative

local blue=Color3.fromRGB(52,111,187)
local bg=Color3.fromRGB(19,22,31)
local muted=Color3.fromRGB(160,174,194)
local function round(n)
 make('UICorner',n,{CornerRadius=UDim.new(0,7)})
 make('UIStroke',n,{Color=Color3.fromRGB(61,76,98),Thickness=1})
end
local panel=make('Frame',gui,{Name='Window',Active=true,BackgroundColor3=bg,Size=UDim2.fromOffset(570,690),Position=UDim2.fromScale(.03,.12)})
round(panel);app.panel=panel
local scale=make('UIScale',panel,{Scale=1})
local function resize()
 local size=workspace.CurrentCamera.ViewportSize
 scale.Scale=math.min(1,(size.Y-40)/690,(size.X-24)/570)
end
resize();table.insert(app.connections,workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'):Connect(resize))
local function text(parent,value,x,y,w,h,size)
 return make('TextLabel',parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,TextColor3=Color3.new(1,1,1),TextSize=size or 14,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true})
end
local function button(parent,value,x,y,w,h,callback,color)
 local b=make('TextButton',parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=color or blue,TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=13,AutoButtonColor=true})
 round(b);b.Activated:Connect(function()
  local ok,why=xpcall(callback,debug.traceback)
  if not ok then tell(why);table.insert(app.errors,tostring(why));warn('[Catalog Pixel] '..tostring(why))end
 end);return b
end
local function box(parent,value,x,y,w,h)
 local b=make('TextBox',parent,{Text=tostring(value),Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=Color3.fromRGB(31,36,48),TextColor3=Color3.new(1,1,1),Font=Enum.Font.Gotham,TextSize=14,ClearTextOnFocus=false})
 round(b);return b
end
local function drag(handle,target,onTap)
 handle.Active=true
 local active,start,origin,moved
 table.insert(app.connections,input.InputBegan:Connect(function(io)
  if io.UserInputType==Enum.UserInputType.MouseButton1 or io.UserInputType==Enum.UserInputType.Touch then
   if not target.Visible or not handle.Visible or input:GetFocusedTextBox()then return end
   local point=Vector2.new(io.Position.X,io.Position.Y)
   local pos,size=handle.AbsolutePosition,handle.AbsoluteSize
   if point.X<pos.X or point.X>pos.X+size.X or point.Y<pos.Y or point.Y>pos.Y+size.Y then return end
   active=io;start=Vector2.new(io.Position.X,io.Position.Y);origin=target.Position;moved=false
  end
 end))
 table.insert(app.connections,input.InputChanged:Connect(function(io)
  if not active then return end
  if io==active or(io.UserInputType==Enum.UserInputType.MouseMovement and active.UserInputType==Enum.UserInputType.MouseButton1)then
   local delta=Vector2.new(io.Position.X,io.Position.Y)-start
   if delta.Magnitude>6 then moved=true end
   if moved then
    local view=workspace.CurrentCamera.ViewportSize
    local x=origin.X.Scale*view.X+origin.X.Offset+delta.X
    local y=origin.Y.Scale*view.Y+origin.Y.Offset+delta.Y
    target.Position=UDim2.fromOffset(math.clamp(x,0,math.max(0,view.X-target.AbsoluteSize.X)),math.clamp(y,0,math.max(0,view.Y-50)))
   end
  end
 end))
 table.insert(app.connections,input.InputEnded:Connect(function(io)
  if active and(io==active or io.UserInputType==Enum.UserInputType.MouseButton1 and active.UserInputType==Enum.UserInputType.MouseButton1)then
   active=nil;if not moved and onTap then onTap()end
  end
 end))
end
local header=make('Frame',panel,{Name='DragHeader',BackgroundTransparency=1,Position=UDim2.fromOffset(0,0),Size=UDim2.fromOffset(465,64)})
text(header,'Catalog Pixel',18,8,390,30,18)
text(header,'v2.0.0 · Local preview · P to toggle',18,37,390,20,11)
drag(header,panel)
local logo=make('TextButton',gui,{Name='FloatingLogo',Text='CP',Font=Enum.Font.GothamBold,TextSize=20,TextColor3=Color3.new(1,1,1),BackgroundColor3=blue,Size=UDim2.fromOffset(48,48),Position=UDim2.fromScale(.01,.58)})
round(logo);app.logo=logo
local function toggle()panel.Visible=not panel.Visible end
drag(logo,logo,toggle)
button(panel,'—',470,12,38,32,toggle)
button(panel,'X',516,12,36,32,function()app:close()end,Color3.fromRGB(159,57,67))
table.insert(app.connections,input.InputBegan:Connect(function(io,processed)
 if io.KeyCode==Enum.KeyCode.P and not input:GetFocusedTextBox()then toggle()end
end))
local page=make('Frame',panel,{Name='Page',Position=UDim2.fromOffset(14,112),Size=UDim2.fromOffset(542,548),BackgroundTransparency=1})
status=text(panel,'Ready · local display',16,664,535,20,11);status.TextColor3=muted
local selected,category='','Units'
local subtype='Pet'
local rarity=0
local query=''
local render
local function rarityName(n,kind)
 local info
 if kind=='Gear'then info=require(RS.Shared.Meta).GearRarities[n]
 elseif kind=='Pet'then info=Pets.Rarities[n]
 else info=n==6 and Defs.DivineRarity or n==5 and Defs.SecretRarity or Defs.Rarities[n]end
 return type(info)=='table'and info.name or tostring(n)
end
local function rows(kindOverride)
 local kind=kindOverride or(category=='Units'and'Units'or subtype)
 local defs=kind=='Units'and Defs.Chars or kind=='Gear'and Equip.Defs or kind=='Pet'and Pets.Defs or Pets.Stack
 local list={}
 for key,def in pairs(defs)do
  if type(def)=='table'and type(key)=='string'then
   local name=def.name or key
   local r=kind=='Units'and(def.born and(def.divine and 6 or 5)or def.rarity)or def.rarity or def.r or 0
   if(rarity==0 or kind~='Units'or r==rarity)and(name..' '..key):lower():find(query:lower(),1,true)then table.insert(list,{key=key,name=name,rarity=r,def=def})end
  end
 end
 table.sort(list,function(a,b)if a.rarity~=b.rarity then return a.rarity>b.rarity end;return a.name<b.name end)
 return list
end
local function numberEdit(parent,label,key,x,y,w)
 text(parent,label,x,y,w,18,11)
 local edit=box(parent,opts[key],x,y+21,w,32)
 local function commit()opts[key]=amount(edit.Text);edit.Text=tostring(opts[key])end
 edit.FocusLost:Connect(commit)
 return commit
end
local function cycle(parent,label,values,get,set,x,y,w)
 local b
 b=button(parent,label..': '..tostring(get()),x,y,w,32,function()
  local i=table.find(values,get())or 0;set(values[i%#values+1]);b.Text=label..': '..tostring(get())
 end)
 return b
end
local function selection(parent,row)
 local kind=category=='Units'and'Units'or subtype
 text(parent,row.name..' · '..rarityName(row.rarity,kind),10,3,520,28,15)
 if kind=='Units'then
  local commitBag=numberEdit(parent,'Inventory copies','bagAmount',8,40,245)
  local commitSpawn=numberEdit(parent,'Heroes copies','spawnAmount',277,40,250)
  local bag=button(parent,'Add / Open Bag',8,104,245,38,function()commitBag();app:addUnitCopies(row.key,opts.bagAmount);openNative('Item',Pets.UnitStacks[row.key].key)end)
  if not Pets.UnitStacks[row.key]then bag.Text='No inventory item';bag.Active=false;bag.AutoButtonColor=false end
  button(parent,'Spawn → Heroes',277,104,250,38,function()commitSpawn();app:spawnUnit(row.key,opts.spawnAmount);openNative('Units')end)
  button(parent,'Open Inventory',8,157,245,36,function()openNative('Item')end)
  button(parent,'Open Heroes',277,157,250,36,function()openNative('Units')end)
 elseif kind=='Pet'then
  local commit=numberEdit(parent,'Quantity','amount',8,34,110)
  if not table.find({'S','A','B','C','D'},opts.quality)then opts.quality='S'end
  cycle(parent,'Roll',{'S','A','B','C','D'},function()return opts.quality end,function(v)opts.quality=v end,130,55,110)
  cycle(parent,'Stars',{0,1,2,3,4,5},function()return opts.stars end,function(v)opts.stars=v end,250,55,110)
  cycle(parent,'Shiny',{'OFF','ON'},function()return opts.shiny and'ON'or'OFF'end,function(v)opts.shiny=v=='ON'end,371,55,156)
  if row.def.shinyForms then
   local forms={'Random'};for i=1,row.def.shinyForms do table.insert(forms,i)end
   cycle(parent,'Shiny color',forms,function()return opts.form end,function(v)opts.form=v end,8,99,245)
   local art=make('Frame',parent,{Name='ShinySwatches',Size=UDim2.fromOffset(250,40),Position=UDim2.fromOffset(277,95),BackgroundTransparency=1})
   for i=1,row.def.shinyForms do local a=Pets.Art(row.key,i);local image=require(RS.Client.Assets).Id(a);local b=make('ImageButton',art,{Name='Form'..i,Image=image,ScaleType=Enum.ScaleType.Fit,BackgroundTransparency=1,Size=UDim2.fromOffset(46,40),Position=UDim2.fromOffset((i-1)*58,0)});b.Activated:Connect(function()opts.form=i;render()end)end
  end
  button(parent,'Spawn → Pets',8,147,245,36,function()commit();local ids=app:add('Pet',row.key);initNative('PetsUI').Open(ids[1])end)
  button(parent,'Open Pets',277,147,250,36,function()openNative('Pet')end)
  button(parent,'Random all pets',8,192,519,30,function()
   commit();for _=1,opts.amount do app:add('Pet',Pets.Keys[math.random(#Pets.Keys)],1)end;openNative('Pet')
  end)
 elseif kind=='Gear'then
  local commit=numberEdit(parent,'Quantity','amount',8,40,150)
  cycle(parent,'Quality',{'X','S','A','B','C','D'},function()return opts.quality end,function(v)opts.quality=v end,174,61,165)
  cycle(parent,'Level',{'Base','+10'},function()return opts.gearLevel==10 and'+10'or'Base'end,function(v)opts.gearLevel=v=='+10'and 10 or 0 end,353,61,174)
  button(parent,'Spawn → Gear',8,112,245,38,function()commit();app:add('Gear',row.key);openNative('Gear')end)
  button(parent,'Open Gear',277,112,250,38,function()openNative('Gear')end)
  text(parent,'Each piece rolls valid random stats for its quality. Equip replaces the selected hero’s displayed gear.',8,162,519,48,12)
 else
  local commit=numberEdit(parent,'Quantity','amount',8,43,519)
  button(parent,'Spawn / Add to Bag',8,120,245,40,function()commit();app:add('Item',row.key);openNative('Item',row.key)end)
  button(parent,'Open Inventory',277,120,250,40,function()openNative('Item')end)
 end
end
function app:spawnBot(name,level)
 name=tostring(name):match('^%s*(.-)%s*$');assert(name~='','Enter a username')
 settings.partner=name;settings.botLevel=amount(level);save()
 self.bot={name=name,id=-100,level=settings.botLevel}
 local chip=ctx.hud:FindFirstChild('FriendBoostChip',true)
 if chip and not self.friendChip then
  self.friendChip=chip:Clone();self.friendChip.Name='CatalogPixelFriendBoost';self.friendChip.Parent=chip.Parent
  self.friendChip.Visible=true;self.friendChip.ZIndex=chip.ZIndex+1
  for _,n in ipairs(self.friendChip:GetDescendants())do if n:IsA('TextLabel')and n.Text:find('%%')then n.Text='+5%'end end
 end
 local notice=make('Frame',gui,{Name='BotJoined',Size=UDim2.fromOffset(400,60),Position=UDim2.new(.5,-200,0,22),BackgroundColor3=bg});round(notice)
 local image=make('ImageLabel',notice,{BackgroundTransparency=1,Size=UDim2.fromOffset(42,42),Position=UDim2.fromOffset(10,9),Image='rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150'})
 text(notice,name..' joined you',62,5,325,50,14)
 task.spawn(function()
  local ok,id=pcall(P.GetUserIdFromNameAsync,P,name)
  if ok and app.bot and app.bot.name==name then app.bot.id=id;if image.Parent then image.Image='rbxthumb://type=AvatarHeadShot&id='..id..'&w=150&h=150'end end
 end)
 task.delay(5,function()if notice.Parent then notice:Destroy()end end)
 tell('Local bot ready · '..name)
 return self.bot
end
local function tradePage()
 text(page,'Trade with bot · Local only',0,0,535,30,16)
 local target=box(page,settings.partner or'',0,40,366,40);target.PlaceholderText='Username'
 local level=box(page,settings.botLevel or 50,379,40,162,40)
 button(page,'Spawn bot in server',0,94,541,42,function()app:spawnBot(target.Text,level.Text)end)
 button(page,'Bot invites you',0,150,260,42,function()app:inviteBot()end)
 button(page,'Open Trade UI',276,150,265,42,function()app:openTrade(target.Text)end)
 button(page,'Partner Ready',0,207,260,38,function()app:partnerReady()end)
 button(page,'Clear Trade',276,207,265,38,function()localCall('Trade','cancel')end)
 text(page,'Use + GEAR, + PET and + ITEM in the native Trade window to offer copies from your local inventory.',0,270,535,62,13)
 button(page,'Open Inventory',0,354,171,38,function()openNative('Item')end)
 button(page,'Open Pets',184,354,171,38,function()openNative('Pet')end)
 button(page,'Open Gear',368,354,173,38,function()openNative('Gear')end)
 text(page,'P or the draggable CP logo toggles this panel. The panel stays above Trade and item pickers.',0,425,535,58,13)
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
 local search=box(page,query,0,0,541,36)
 search.PlaceholderText=category=='Units'and'Search fighter...'or'Search item...'
 search.FocusLost:Connect(function()query=search.Text;selected='';render()end)
 local types=category=='Units'and{'All','Div','Sec','Myth','Leg','Epic'}or{'Pet','Gear','Item'}
 for i,name in ipairs(types)do
  button(page,name,(i-1)*(541/#types),47,541/#types-6,30,function()
   if category=='Units'then rarity=({0,6,5,4,3,2})[i]else subtype=name end
   selected='';render()
  end)
 end
 local list=make('ScrollingFrame',page,{Name='Catalog',Position=UDim2.fromOffset(0,88),Size=UDim2.fromOffset(541,216),BackgroundTransparency=1,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),ScrollBarThickness=5})
 make('UIListLayout',list,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
 local all=rows()
 if selected==''and all[1]then selected=all[1].key end
 local chosen
 for index,row in ipairs(all)do
  if row.key==selected then chosen=row end
  local card=make('Frame',list,{Name='Row_'..row.key,LayoutOrder=index,Size=UDim2.new(1,-8,0,64),BackgroundColor3=selected==row.key and Color3.fromRGB(38,66,58)or Color3.fromRGB(31,36,48)})
  round(card)
  local ok,err=pcall(function()
   if category=='Units'then ctx.sprite(card,row.key,row.def.born==true,{Size=UDim2.fromOffset(50,54),Position=UDim2.fromOffset(4,4)})
   elseif subtype=='Gear'then Kit.gearCell(card,{t=row.key,r=row.def.r,l=0,s=Equip.Perfect(row.key)},{size=52,ZIndex=3,Position=UDim2.fromOffset(3,5)})
   elseif subtype=='Pet'then initNative('PetsUI').Cell(card,{k=row.key,s=Pets.CleanRoll(row.key,{}),st=0},{size=52,ZIndex=3,Position=UDim2.fromOffset(3,5)})
   else native.Cell(card,'egg',{k=row.key,n=1},{size=52,ZIndex=3,Position=UDim2.fromOffset(3,5)})end
  end)
  if not ok then table.insert(app.errors,'Icon '..row.key..': '..tostring(err))end
  text(card,row.name,64,4,315,28,14)
  local sub=text(card,(category=='Units'and'Fighter'or subtype)..' · '..rarityName(row.rarity,category=='Units'and'Unit'or subtype),64,32,315,20,11);sub.TextColor3=muted
  button(card,'Select',416,12,100,38,function()selected=row.key;render()end)
 end
 if chosen then
  local detail=make('Frame',page,{Name='Selection',Size=UDim2.fromOffset(541,230),Position=UDim2.fromOffset(0,314),BackgroundColor3=Color3.fromRGB(23,28,39)})
  round(detail);selection(detail,chosen)
 end
 tell(#all..' matching entries · v'..app.version)
end
for i,name in ipairs({'Units','Items','Shop','Trade','More'})do
 button(panel,name,14+(i-1)*109,70,103,32,function()category=name;selected='';rarity=0;query='';render()end)
end
function app:close()
 if self.dead then return end;self.dead=true;save()
 pcall(native.Event,'closed',{msg='Local trade closed'})
 for _,c in ipairs(self.connections)do c:Disconnect()end
 self.hudPinned={};for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end
 restorePets()
 if self.friendChip then self.friendChip:Destroy()end
 for _,e in pairs(events)do e:Destroy()end
 for _,n in ipairs(nativeHud:GetChildren())do Kit.isOngoing[n]=nil end
 gui:Destroy();nativeGui:Destroy()
 if env.APLPreview==self then env.APLPreview=nil end
end
gui.Destroying:Connect(function()app:close()end)
app.render=render;app.rows=rows;app.toggle=toggle
app.navigate=function(cat,sub)category=cat;subtype=sub or subtype;selected='';query='';rarity=0;render()end
app.drawBag=function()openNative('Item')end
for key,value in pairs(settings.hud or{})do pcall(app.applyHUD,app,key,value)end
render()
if settings.patch.petId~=nil then task.defer(updatePetView)end
return app
