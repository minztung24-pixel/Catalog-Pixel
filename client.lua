-- Catalog Pixel local catalog. v2.3.24
local function startCatalog()
local P=game:GetService('Players')
local player=P.LocalPlayer
local RS=game:GetService('ReplicatedStorage')
local H=game:GetService('HttpService')
local input=game:GetService('UserInputService')
assert(game.GameId==10774764208,'Open the supported game before running Catalog Pixel')
local env=getgenv()
-- Screens can be native children of Client.Screens or legacy Client modules.
local clientModules={}
local function clientModule(name)
 if clientModules[name]then return clientModules[name]end
 local root=RS:WaitForChild('Client',15);assert(root,'Client modules are not ready')
 local first,tail=name:match('^([^/]+)/(.*)$');first=first or name
 local screens=root:FindFirstChild('Screens')
 local node=screens and screens:FindFirstChild(first)or root:FindFirstChild(first)
 if tail then for part in tail:gmatch('[^/]+')do node=node and node:FindFirstChild(part)end end
 assert(node and node:IsA('ModuleScript'),'Native module missing: '..name)
 clientModules[name]=node;return node
end
local carriedBot=env.APLPreview and env.APLPreview.bot
carriedBot=carriedBot and not carriedBot.profileForgotten and {name=carriedBot.name,profile=carriedBot.profile and table.clone(carriedBot.profile)}or nil
if env.APLPreview and type(env.APLPreview.close)=='function'then env.APLPreview:close()end
if env.APLPreview and type(env.APLPreview.abort)=='function'then env.APLPreview:abort()end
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
local contextCache={}
local function findContext(module)
 if contextCache[module]then return contextCache[module]end
 local seen={}
 local function scan(f,depth)
  if type(f)~='function'or seen[f]or depth>5 then return end;seen[f]=true
  for _,v in pairs(debug.getupvalues(f))do
   if type(v)=='table'and rawget(v,'data')and(rawget(v,'hud')or rawget(v,'units'))then return v end
   if type(v)=='function'then local found=scan(v,depth+1);if found then return found end end
  end
 end
 for _,f in pairs(require(module))do local c=scan(f,0);if c then contextCache[module]=c;return c end end
end
local liveRoot=require(clientModule('UI'))
local function optionalContext(name)
 local ok,result=pcall(function()return findContext(clientModule(name))end)
 return ok and result or nil
end
local ctx=optionalContext('TradeUI')or optionalContext('TeamUI')
if not ctx then
 local liveHud=require(clientModule('Hud'))
 ctx={hud=liveHud.Frame(),data=liveRoot.Data,sprite=liveRoot.Sprite,gradeBadge=liveRoot.GradeBadge,
  blackout=liveRoot.Blackout,banner=liveRoot.Banner,medalSource=liveRoot.MedalSource,closeAll=liveRoot.CloseAll}
end
assert(ctx and ctx.hud and type(ctx.data)=='function'and ctx.data(),'Wait for the game interface to finish loading')
local app={version='2.3.24',connections={},hudValues={},dead=false,modules={},initialized={},errors={},restoreCallbacks={}}
app.clientModule=clientModule
function app:abort()
 if self.dead then return end;self.dead=true
 for _,c in ipairs(self.connections)do pcall(function()c:Disconnect()end)end
 for i=#self.restoreCallbacks,1,-1 do pcall(self.restoreCallbacks[i])end
 for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end
 for _,key in ipairs({'gui','nativeGui','nativeJoinSource','friendChip','friendDetail'})do if self[key]then self[key]:Destroy()end end
 if env.APLPreview==self then env.APLPreview=nil end
end
pcall(function()
 local core=game:GetService('CoreGui')
 local social=core and core:FindFirstChild('SocialContextToast')
 local template=social and social:FindFirstChild('Toast',true)
 if template then app.nativeJoinSource=template:Clone()end
end)
env.APLPreview=app
local baseline=copied(ctx.data())
local state=copied(baseline)
local settingsPath='CatalogPixel-v2-'..player.UserId..'.json'
local backupPath=settingsPath..'.backup'
local settings={schema=2,patch={},removed={},hud={},partner='',botLevel=50}
local function readSettings(path)
 if type(readfile)~='function'then return end
 local ok,v=pcall(function()return H:JSONDecode(readfile(path))end)
 if ok and type(v)=='table'then return v end
end
local saved=readSettings(settingsPath)
if not(saved and saved.schema==2 and type(saved.patch)=='table')then
 local backup=readSettings(backupPath)
 if backup and backup.schema==2 and type(backup.patch)=='table'then saved=backup;app.recoveredSettings=true end
end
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
local tracked={'owned','lv','evo','dupes','gear','petBag','equip','petIndex','petSkinOn','petSkinHide','petId','petSeq','team','teamSlot','teams','baseForm','favorite','fskin','fskinUn','skin','passOwn','crownXP','gems','paidGems','packs','speed','opts'}
for _,def in pairs(Pets.Stack)do table.insert(tracked,def.field)end
local function same(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not same(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local pendingWrite=false
local lastWritten
local lastSnapshot
app.metrics={writes=0,nativeRefreshes=0,rebases=0,visualRebuilds=0}
local function flushSave()
 if env.APLPreview~=app then pendingWrite=false;return false end
 pendingWrite=false
 if type(writefile)~='function'then app.persistenceError='File saving is unavailable in this runtime';return false end
 if lastSnapshot and same(settings,lastSnapshot)then return true end
 local encoded=H:JSONEncode(settings)
 if encoded==lastWritten then return true end
 -- A complete second copy is written before replacing the primary settings file.
 local backupOK,backupError=pcall(writefile,backupPath,encoded)
 local ok,err=pcall(writefile,settingsPath,encoded)
 if ok or backupOK then app.metrics.writes+=1 end
 if ok and backupOK then lastWritten=encoded;lastSnapshot=copied(settings)end
 app.persistenceError=not ok and tostring(err)or not backupOK and tostring(backupError)or nil
 if app.persistenceError then table.insert(app.errors,app.persistenceError)end
 return ok and backupOK
end
local batching=0
local function save(immediate)
 if app.dead or env.APLPreview~=app then return end
 if batching>0 then return end
 if app.notifyNative then app.notifyNative()end
 if app.beforeSave and not app.dead then app.beforeSave()end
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
 if immediate then flushSave()
 elseif not pendingWrite then pendingWrite=true;task.delay(.4,function()if pendingWrite and not app.dead then flushSave()end end)end
end
function app:checkpoint()if self.dead then return false end;save(true);return not self.persistenceError end
table.insert(app.connections,input.WindowFocusReleased:Connect(function()if pendingWrite then app:checkpoint()end end))
table.insert(app.connections,player.OnTeleport:Connect(function()app:checkpoint()end))
table.insert(app.connections,P.PlayerRemoving:Connect(function(leaving)if leaving==player then app:checkpoint()end end))
local function data()return state end
local function syncData()
 -- Rebase local display changes over new server snapshots without dropping spawned copies.
 app.metrics.rebases+=1
 baseline=copied(ctx.data())
 local merged=copied(baseline)
 for k,v in pairs(settings.patch)do
  if type(v)=='table'then merged[k]=merged[k]or{};for id,item in pairs(v)do merged[k][id]=copied(item)end
  else merged[k]=v end
 end
 for k,v in pairs(settings.removed)do
  if type(v)=='table'and type(merged[k])=='table'then for _,id in ipairs(v)do merged[k][id]=nil end
  elseif v==true then merged[k]=nil end
 end
 table.clear(state);for k,v in pairs(merged)do state[k]=v end
 for _,k in ipairs({'owned','lv','evo','dupes','gear','petBag','equip','petIndex','team','fskin','fskinUn'})do state[k]=state[k]or{}end
 if app.reconcileGearTeam and app:reconcileGearTeam()then save()end
end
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
local function rollGear(key,grade,level,replacementQ)
 local def=assert(Equip.Defs[key]);local lo,hi=qualityRange(Equip.Grades,grade)
 local stats={}
 -- One random percentile per piece keeps every stat inside the requested native grade.
 local q=replacementQ or(grade=='X'and 1 or lo+(hi-lo)*(.08+math.random()*.84))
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
 if not def.shinyForms then
  if form=='Normal'then shiny=false elseif form=='Shiny'then shiny=true elseif form=='Random'then shiny=math.random(2)==2 end
 end
 if shiny and def.canShiny then
  local selectedForm=def.shinyForms and(form=='Random'and math.random(def.shinyForms)or math.clamp(tonumber(form)or 1,1,def.shinyForms))or true
  sh=Pets.ShOfForm(selectedForm)
 end
 assert(Pets.Grade(key,stats).id==grade,'Native pet grade mismatch')
 return {k=key,s=stats,st=stars,sh=sh}
end
local opts=settings.controls or{}
for k,v in pairs({bagAmount=1,spawnAmount=1,amount=1,quality='S',stars=5,shiny=false,form='Random',gearLevel=0,unitLevel=80})do if opts[k]==nil then opts[k]=v end end
settings.controls=opts
function app:addUnitCopies(key,n)
 local def=assert(Pets.UnitStacks[key],'This fighter has no inventory item in the game; use Spawn')
 state[def.field]=(state[def.field]or 0)+amount(n);save(true);tell('Added copies to Inventory');return state[def.field]
end
function app:spawnUnit(key,n,level)
 assert(Defs.Chars[key]);n=amount(n)
 if state.owned[key]==nil then state.owned[key]=0;n-=1 end
 state.lv[key]=math.clamp(math.floor(tonumber(level or opts.unitLevel)or 80),1,80)
 state.evo[key]=state.lv[key]>60 or state.evo[key]==true or Defs.Chars[key].born==true
 state.owned[key]=math.min(5,state.owned[key]);state.dupes[key]=math.min(math.max(0,5-state.owned[key]),(state.dupes[key]or 0)+n);save(true);tell('Spawned in Heroes · max +5');return state.dupes[key]
end
function app:add(kind,key,n)
 n=amount(n or opts.amount);local ids={}
 if kind=='Units'then self:spawnUnit(key,n)
 elseif kind=='Gear'then
  for _=1,n do local id='CP_'..H:GenerateGUID(false);state.gear[id]=rollGear(key,opts.quality,opts.gearLevel);table.insert(ids,id)end
 elseif kind=='Pet'then
  for _=1,n do
   local item=rollPet(key,opts.quality,opts.stars,opts.shiny,Pets.Defs[key].shinyForms and opts.form or(opts.petColors or{})[key])
   local temporary=Pets.Add(state,key,item.s,item.st,item.sh)
   local id='CP_PET_'..H:GenerateGUID(false);state.petBag[id]=state.petBag[temporary];state.petBag[temporary]=nil;table.insert(ids,id)
  end
 elseif kind=='PetSkin'or kind=='Charm'then local def=assert(Pets.Stack['psk_'..key]);state[def.field]=(state[def.field]or 0)+n
 else local def=assert(Pets.Stack[key]);state[def.field]=(state[def.field]or 0)+n end
 save(true);tell('Added '..n..' '..key);return ids
end
app.data=data;app.settings=settings;app.options=opts;app.rollGear=rollGear;app.rollPet=rollPet;app.syncData=syncData;app.save=save

function app:batch(fn)
 batching+=1
 local result={xpcall(fn,debug.traceback)}
 batching-=1
 if batching==0 then save(true)end
 assert(result[1],result[2]);return unpack(result,2)
end
app.flushSave=flushSave
for key,grade in pairs(state.owned)do
 state.owned[key]=math.min(5,grade)
 state.dupes[key]=math.min(math.max(0,5-state.owned[key]),state.dupes[key]or 0)
end

local archivedToast=[==[{"class":"ImageLabel","children":[{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"UIListLayout","Wraps":false,"Padding":{"v":[0,12],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"UIListLayout","Wraps":false,"Padding":{"v":[0,12],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Vertical","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Top","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"UIListLayout","Wraps":false,"Padding":{"v":[0,0],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"TextLabel","children":[],"props":{"LayoutOrder":1,"TextWrapped":true,"TextStrokeColor3":{"v":[0,0,0],"t":"Color3"},"TextStrokeTransparency":1,"AnchorPoint":{"v":[0,0],"t":"Vector2"},"TextTruncate":{"v":"Enum.TextTruncate.None","t":"EnumItem"},"Visible":true,"ZIndex":1,"TextSize":20,"Size":{"v":[1,0,0,22],"t":"UDim2"},"ClipsDescendants":false,"RichText":false,"BorderSizePixel":1,"TextColor3":{"v":[0.9686274528503418,0.9686274528503418,0.9725490212440491],"t":"Color3"},"BackgroundTransparency":1,"Text":"","TextTransparency":0,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Rotation":0,"Position":{"v":[0,0,0,0],"t":"UDim2"},"Name":"ToastTitle","TextXAlignment":{"v":"Enum.TextXAlignment.Left","t":"EnumItem"},"FontFace":{"v":["rbxasset://fonts/families/BuilderSans.json","Enum.FontWeight.Bold","Enum.FontStyle.Normal"],"t":"Font"},"TextYAlignment":{"v":"Enum.TextYAlignment.Center","t":"EnumItem"},"TextScaled":false,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"}}}],"props":{"LayoutOrder":2,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":1,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastTextFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,-48,0,22],"t":"UDim2"}}},{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.Name","t":"EnumItem"},"Name":"ListLayout","Wraps":false,"Padding":{"v":[0,6],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"Frame","children":[{"class":"UIPadding","children":[],"props":{"PaddingTop":{"v":[0,3],"t":"UDim"},"Name":"Padding","PaddingBottom":{"v":[0,3],"t":"UDim"},"PaddingLeft":{"v":[0,3],"t":"UDim"},"PaddingRight":{"v":[0,3],"t":"UDim"}}},{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"ListLayout","Wraps":false,"Padding":{"v":[0,-9],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"ImageLabel","children":[{"class":"UICorner","children":[],"props":{"Name":"Corner","CornerRadius":{"v":[0,50],"t":"UDim"}}},{"class":"UIStroke","children":[],"props":{"Thickness":3,"Transparency":0,"Name":"Stroke","Color":{"v":[0.125490203499794,0.13333334028720857,0.15294118225574494],"t":"Color3"},"LineJoinMode":{"v":"Enum.LineJoinMode.Round","t":"EnumItem"},"ApplyStrokeMode":{"v":"Enum.ApplyStrokeMode.Border","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"UICorner","children":[],"props":{"Name":"Corner","CornerRadius":{"v":[0,50],"t":"UDim"}}},{"class":"UIStroke","children":[],"props":{"Thickness":1,"Transparency":0,"Name":"Stroke","Color":{"v":[0.20000000298023225,0.37254902720451357,1],"t":"Color3"},"LineJoinMode":{"v":"Enum.LineJoinMode.Round","t":"EnumItem"},"ApplyStrokeMode":{"v":"Enum.ApplyStrokeMode.Border","t":"EnumItem"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":1,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"emphasisBorder","Position":{"v":[0,-1,0,-1],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":3,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,2,1,2],"t":"UDim2"}}}],"props":{"Visible":true,"ImageTransparency":0,"AnchorPoint":{"v":[0,0],"t":"Vector2"},"Image":"rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150","ImageRectSize":{"v":[0,0],"t":"Vector2"},"ZIndex":2,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[0,36,0,36],"t":"UDim2"},"ScaleType":{"v":"Enum.ScaleType.Stretch","t":"EnumItem"},"ClipsDescendants":false,"ResampleMode":{"v":"Enum.ResamplerMode.Default","t":"EnumItem"},"LayoutOrder":1,"ImageColor3":{"v":[1,1,1],"t":"Color3"},"SliceCenter":{"v":[0,0,0,0],"t":"Rect"},"Rotation":0,"ImageRectOffset":{"v":[0,0],"t":"Vector2"},"Name":"Face_1","Position":{"v":[0,0,0,0],"t":"UDim2"},"SliceScale":1,"BackgroundTransparency":0,"BorderSizePixel":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"Faces","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.XY","t":"EnumItem"},"Size":{"v":[0,0,0,0],"t":"UDim2"}}}],"props":{"LayoutOrder":1,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"FacesFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.XY","t":"EnumItem"},"Size":{"v":[0,0,0,0],"t":"UDim2"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastIcon","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[0,36,0,36],"t":"UDim2"}}}],"props":{"LayoutOrder":1,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastMessageFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,0,1,0],"t":"UDim2"}}},{"class":"UIPadding","children":[],"props":{"PaddingTop":{"v":[0,12],"t":"UDim"},"Name":"UIPadding","PaddingBottom":{"v":[0,12],"t":"UDim"},"PaddingLeft":{"v":[0,12],"t":"UDim"},"PaddingRight":{"v":[0,12],"t":"UDim"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":true,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,0,1,0],"t":"UDim2"}}},{"class":"UIScale","children":[],"props":{"Name":"Scaler","Scale":1}}],"props":{"Visible":true,"ImageTransparency":0,"AnchorPoint":{"v":[0.5,0.5],"t":"Vector2"},"Image":"rbxasset://LuaPackages/Packages/_Index/FoundationImages/FoundationImages/SpriteSheets/img_set_1x_3.png","ImageRectSize":{"v":[21,21],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,0,1,0],"t":"UDim2"},"ScaleType":{"v":"Enum.ScaleType.Slice","t":"EnumItem"},"ClipsDescendants":false,"ResampleMode":{"v":"Enum.ResamplerMode.Default","t":"EnumItem"},"LayoutOrder":1,"ImageColor3":{"v":[0.15294118225574494,0.16078431904315949,0.1882352977991104],"t":"Color3"},"SliceCenter":{"v":[10,10,11,11],"t":"Rect"},"Rotation":0,"ImageRectOffset":{"v":[490,168],"t":"Vector2"},"Name":"Toast","Position":{"v":[0.5,0,0.5,0],"t":"UDim2"},"SliceScale":1,"BackgroundTransparency":1,"BorderSizePixel":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"}}}]==]
if not app.nativeJoinSource and archivedToast then
 local function enum(s)
  local kind,item=s:match('^Enum%.([%w_]+)%.([%w_]+)$')
  return kind and Enum[kind][item]or nil
 end
 local function decode(v)
  if type(v)~='table'then return v end
  local a=v.v
  if v.t=='Color3'then return Color3.new(unpack(a))
  elseif v.t=='UDim'then return UDim.new(unpack(a))
  elseif v.t=='UDim2'then return UDim2.new(unpack(a))
  elseif v.t=='Vector2'then return Vector2.new(unpack(a))
  elseif v.t=='Rect'then return Rect.new(unpack(a))
  elseif v.t=='EnumItem'then return enum(a)
  elseif v.t=='Font'then return Font.new(a[1],enum(a[2]),enum(a[3]))end
 end
 local function restore(row)
  local n=Instance.new(row.class)
  for k,v in pairs(row.props)do n[k]=decode(v)end
  for _,child in ipairs(row.children)do restore(child).Parent=n end
  return n
 end
 local ok,source=pcall(function()return restore(H:JSONDecode(archivedToast))end)
 if ok then app.nativeJoinSource=source;app.archivedJoinTemplate=true else table.insert(app.errors,'Toast template: '..tostring(source))end
end

-- Own controller over a saved native layout; no TradeUI module is required.
local function createTradeBackup(w)
 local archivedTradeLayout=[==[{"children":[{"children":[],"class":"Frame","name":"Frame","properties":{"Visible":true,"Active":false,"ClipsDescendants":false,"Selectable":false,"Rotation":0,"LayoutOrder":0,"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"AnchorPoint":{"y":0.5,"type":"Vector2","x":0.5},"Transparency":0.44999998807907104,"BackgroundTransparency":0.44999998807907104,"Position":{"y":[0.5,14],"type":"UDim2","x":[0.5,10]},"BackgroundColor3":{"b":0,"type":"Color3","g":0,"r":0},"ZIndex":60,"BorderSizePixel":0,"Size":{"y":[0,658],"type":"UDim2","x":[0,1114]}}},{"children":[{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":3,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":34,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":65,"BorderSizePixel":1,"Size":{"y":[1,-26],"type":"UDim2","x":[1,-110]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"TRADE","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,6],"type":"UDim2","x":[0,55]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageLabel","name":"ribbon","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":false,"AnchorPoint":{"y":0,"type":"Vector2","x":0.5},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":16,"type":"Vector2","x":40},"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,66],"type":"UDim2","x":[0,520]},"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":false,"ClipsDescendants":false,"SliceCenter":{"min":[12,4],"type":"Rect","max":[28,10]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"Visible":true,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":118},"BackgroundTransparency":1,"Position":{"y":[0,-30],"type":"UDim2","x":[0.5,0]},"SliceScale":4,"ImageColor3":{"b":0.27450981736183167,"type":"Color3","g":0.8235294222831726,"r":1},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":28,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":66,"BorderSizePixel":1,"Size":{"y":[1,-23],"type":"UDim2","x":[1,-52]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,7],"type":"UDim2","x":[0,44]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[],"class":"ImageLabel","name":"i_close","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":false,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":16,"type":"Vector2","x":16},"ZIndex":66,"BorderSizePixel":1,"Size":{"y":[0,30],"type":"UDim2","x":[0,30]},"ScaleType":{"value":"Enum.ScaleType.Stretch","type":"EnumItem"},"Active":false,"ClipsDescendants":false,"SliceCenter":{"min":[0,0],"type":"Rect","max":[0,0]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"Visible":true,"Rotation":0,"ImageRectOffset":{"y":34,"type":"Vector2","x":119},"BackgroundTransparency":1,"Position":{"y":[0.5,-19],"type":"UDim2","x":[0.5,-15]},"SliceScale":1,"ImageColor3":{"b":1,"type":"Color3","g":1,"r":1},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageButton","name":"Close","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":true,"AnchorPoint":{"y":0,"type":"Vector2","x":1},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":20,"type":"Vector2","x":16},"ZIndex":65,"BorderSizePixel":1,"Size":{"y":[0,60],"type":"UDim2","x":[0,60]},"Visible":true,"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":true,"ClipsDescendants":false,"SliceCenter":{"min":[4,4],"type":"Rect","max":[12,14]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"AutoButtonColor":false,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":67},"BackgroundTransparency":1,"Position":{"y":[0,-16],"type":"UDim2","x":[1,10]},"SliceScale":3,"ImageColor3":{"b":0.3137255012989044,"type":"Color3","g":0.27450981736183167,"r":0.9411764740943909},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":34,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":66,"BorderSizePixel":1,"Size":{"y":[1,-23],"type":"UDim2","x":[1,-16]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"<","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,7],"type":"UDim2","x":[0,8]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageButton","name":"NavBack","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":true,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":20,"type":"Vector2","x":16},"ZIndex":65,"BorderSizePixel":1,"Size":{"y":[0,60],"type":"UDim2","x":[0,60]},"Visible":false,"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":true,"ClipsDescendants":false,"SliceCenter":{"min":[4,4],"type":"Rect","max":[12,14]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"AutoButtonColor":false,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":67},"BackgroundTransparency":1,"Position":{"y":[0.5,-30],"type":"UDim2","x":[0,-66]},"SliceScale":3,"ImageColor3":{"b":1,"type":"Color3","g":0.6666666865348816,"r":0.3137255012989044},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":22,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,26],"type":"UDim2","x":[1,-90]},"TextXAlignment":{"value":"Enum.TextXAlignment.Left","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"YOUR OFFER","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,12],"type":"UDim2","x":[0,18]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[],"class":"ImageLabel","name":"i_check","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":false,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":16,"type":"Vector2","x":16},"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,40],"type":"UDim2","x":[0,40]},"ScaleType":{"value":"Enum.ScaleType.Stretch","type":"EnumItem"},"Active":false,"ClipsDescendants":false,"SliceCenter":{"min":[0,0],"type":"Rect","max":[0,0]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"Visible":false,"Rotation":0,"ImageRectOffset":{"y":34,"type":"Vector2","x":136},"BackgroundTransparency":1,"Position":{"y":[0,6],"type":"UDim2","x":[1,-56]},"SliceScale":1,"ImageColor3":{"b":1,"type":"Color3","g":1,"r":1},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[],"class":"UIGridLayout","name":"UIGridLayout","properties":{"VerticalAlignment":{"value":"Enum.VerticalAlignment.Top","type":"EnumItem"},"FillDirectionMaxCells":0,"HorizontalAlignment":{"value":"Enum.HorizontalAlignment.Left","type":"EnumItem"},"CellPadding":{"y":[0,10],"type":"UDim2","x":[0,12]},"CellSize":{"y":[0,110],"type":"UDim2","x":[0,110]},"SortOrder":{"value":"Enum.SortOrder.LayoutOrder","type":"EnumItem"},"FillDirection":{"value":"Enum.FillDirection.Horizontal","type":"EnumItem"}}},{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":14,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":1,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,110],"type":"UDim2","x":[0,110]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"NOTHING YET","TextWrapped":true,"TextColor3":{"b":0.8039215803146362,"type":"Color3","g":0.6274510025978088,"r":0.6666666865348816},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,0],"type":"UDim2","x":[0,0]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"Frame","name":"Offer","properties":{"Visible":true,"Active":false,"ClipsDescendants":false,"Selectable":false,"Rotation":0,"LayoutOrder":0,"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,50],"type":"UDim2","x":[0,12]},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307},"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,230],"type":"UDim2","x":[1,-24]}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":17,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":65,"BorderSizePixel":1,"Size":{"y":[1,-23],"type":"UDim2","x":[1,-16]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"+ GEAR","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,7],"type":"UDim2","x":[0,8]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageButton","name":"Add_gear","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":true,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":20,"type":"Vector2","x":16},"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,58],"type":"UDim2","x":[0,160]},"Visible":true,"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":true,"ClipsDescendants":false,"SliceCenter":{"min":[4,4],"type":"Rect","max":[12,14]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"AutoButtonColor":false,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":67},"BackgroundTransparency":1,"Position":{"y":[0,300],"type":"UDim2","x":[0,12]},"SliceScale":3,"ImageColor3":{"b":1,"type":"Color3","g":0.6666666865348816,"r":0.3137255012989044},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":17,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":65,"BorderSizePixel":1,"Size":{"y":[1,-23],"type":"UDim2","x":[1,-16]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"+ PET","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,7],"type":"UDim2","x":[0,8]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageButton","name":"Add_pet","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":true,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":20,"type":"Vector2","x":16},"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,58],"type":"UDim2","x":[0,160]},"Visible":true,"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":true,"ClipsDescendants":false,"SliceCenter":{"min":[4,4],"type":"Rect","max":[12,14]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"AutoButtonColor":false,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":67},"BackgroundTransparency":1,"Position":{"y":[0,300],"type":"UDim2","x":[0,179]},"SliceScale":3,"ImageColor3":{"b":1,"type":"Color3","g":0.6666666865348816,"r":0.3137255012989044},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":17,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":65,"BorderSizePixel":1,"Size":{"y":[1,-23],"type":"UDim2","x":[1,-16]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"+ ITEM","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,7],"type":"UDim2","x":[0,8]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageButton","name":"Add_egg","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":true,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":20,"type":"Vector2","x":16},"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,58],"type":"UDim2","x":[0,160]},"Visible":true,"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":true,"ClipsDescendants":false,"SliceCenter":{"min":[4,4],"type":"Rect","max":[12,14]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"AutoButtonColor":false,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":67},"BackgroundTransparency":1,"Position":{"y":[0,300],"type":"UDim2","x":[0,346]},"SliceScale":3,"ImageColor3":{"b":1,"type":"Color3","g":0.6666666865348816,"r":0.3137255012989044},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":1,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":14,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,34],"type":"UDim2","x":[1,-24]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"TAP ONE OF YOURS TO TAKE IT BACK OUT.  A PET GOES WITH ITS ROLL AND STARS; EGGS GO UNHATCHED, ITEMS UNUSED. FIGHTERS CAN'T BE TRADED.","TextWrapped":true,"TextColor3":{"b":0.8039215803146362,"type":"Color3","g":0.6274510025978088,"r":0.6666666865348816},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,372],"type":"UDim2","x":[0,12]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageLabel","name":"YourSide","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":false,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":16,"type":"Vector2","x":16},"ZIndex":62,"BorderSizePixel":1,"Size":{"y":[0,430],"type":"UDim2","x":[0,520]},"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":false,"ClipsDescendants":false,"SliceCenter":{"min":[3,3],"type":"Rect","max":[13,12]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"Visible":true,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":50},"BackgroundTransparency":1,"Position":{"y":[0,50],"type":"UDim2","x":[0,24]},"SliceScale":3,"ImageColor3":{"b":1,"type":"Color3","g":1,"r":1},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":22,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,26],"type":"UDim2","x":[1,-90]},"TextXAlignment":{"value":"Enum.TextXAlignment.Left","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"PARTNER'S OFFER","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,12],"type":"UDim2","x":[0,18]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[],"class":"ImageLabel","name":"i_check","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":false,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":16,"type":"Vector2","x":16},"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,40],"type":"UDim2","x":[0,40]},"ScaleType":{"value":"Enum.ScaleType.Stretch","type":"EnumItem"},"Active":false,"ClipsDescendants":false,"SliceCenter":{"min":[0,0],"type":"Rect","max":[0,0]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"Visible":false,"Rotation":0,"ImageRectOffset":{"y":34,"type":"Vector2","x":136},"BackgroundTransparency":1,"Position":{"y":[0,6],"type":"UDim2","x":[1,-56]},"SliceScale":1,"ImageColor3":{"b":1,"type":"Color3","g":1,"r":1},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[],"class":"UIGridLayout","name":"UIGridLayout","properties":{"VerticalAlignment":{"value":"Enum.VerticalAlignment.Top","type":"EnumItem"},"FillDirectionMaxCells":0,"HorizontalAlignment":{"value":"Enum.HorizontalAlignment.Left","type":"EnumItem"},"CellPadding":{"y":[0,10],"type":"UDim2","x":[0,12]},"CellSize":{"y":[0,110],"type":"UDim2","x":[0,110]},"SortOrder":{"value":"Enum.SortOrder.LayoutOrder","type":"EnumItem"},"FillDirection":{"value":"Enum.FillDirection.Horizontal","type":"EnumItem"}}},{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":14,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":1,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[0,110],"type":"UDim2","x":[0,110]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"NOTHING YET","TextWrapped":true,"TextColor3":{"b":0.8039215803146362,"type":"Color3","g":0.6274510025978088,"r":0.6666666865348816},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,0],"type":"UDim2","x":[0,0]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"Frame","name":"Offer","properties":{"Visible":true,"Active":false,"ClipsDescendants":false,"Selectable":false,"Rotation":0,"LayoutOrder":0,"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,50],"type":"UDim2","x":[0,12]},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307},"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,230],"type":"UDim2","x":[1,-24]}}},{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":1,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":14,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,34],"type":"UDim2","x":[1,-24]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"TAP A PIECE OR A PET TO SEE ITS STATS. CHECK EVERYTHING BEFORE YOU PRESS READY!","TextWrapped":true,"TextColor3":{"b":0.1568627506494522,"type":"Color3","g":0.5882353186607361,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,300],"type":"UDim2","x":[0,12]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageLabel","name":"TheirSide","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":false,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":16,"type":"Vector2","x":16},"ZIndex":62,"BorderSizePixel":1,"Size":{"y":[0,430],"type":"UDim2","x":[0,520]},"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":false,"ClipsDescendants":false,"SliceCenter":{"min":[3,3],"type":"Rect","max":[13,12]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"Visible":true,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":50},"BackgroundTransparency":1,"Position":{"y":[0,50],"type":"UDim2","x":[0,576]},"SliceScale":3,"ImageColor3":{"b":1,"type":"Color3","g":1,"r":1},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":24,"MinTextSize":1}}],"class":"TextLabel","name":"TradeStatus","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":62,"BorderSizePixel":1,"Size":{"y":[0,30],"type":"UDim2","x":[0,600]},"TextXAlignment":{"value":"Enum.TextXAlignment.Left","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"PUT IN WHAT YOU WANT TO GIVE, THEN PRESS READY","TextWrapped":true,"TextColor3":{"b":0.8039215803146362,"type":"Color3","g":0.6274510025978088,"r":0.6666666865348816},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,500],"type":"UDim2","x":[0,30]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":28,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[1,-23],"type":"UDim2","x":[1,-16]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"READY","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,7],"type":"UDim2","x":[0,8]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageButton","name":"Ready","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":true,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":20,"type":"Vector2","x":16},"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,76],"type":"UDim2","x":[0,250]},"Visible":true,"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":true,"ClipsDescendants":false,"SliceCenter":{"min":[4,4],"type":"Rect","max":[12,14]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"AutoButtonColor":false,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":67},"BackgroundTransparency":1,"Position":{"y":[0,548],"type":"UDim2","x":[1,-540]},"SliceScale":3,"ImageColor3":{"b":0.4313725531101227,"type":"Color3","g":0.8627451062202454,"r":0.3529411852359772},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}},{"children":[{"children":[{"children":[],"class":"UIStroke","name":"UIStroke","properties":{"Thickness":2,"Transparency":0,"Color":{"b":0.11764705926179886,"type":"Color3","g":0.03921568766236305,"r":0.07058823853731155},"ZIndex":1,"ApplyStrokeMode":{"value":"Enum.ApplyStrokeMode.Contextual","type":"EnumItem"}}},{"children":[],"class":"UITextSizeConstraint","name":"UITextSizeConstraint","properties":{"MaxTextSize":28,"MinTextSize":1}}],"class":"TextLabel","name":"Label","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/PressStart2P.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":false,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Selectable":false,"ZIndex":64,"BorderSizePixel":1,"Size":{"y":[1,-23],"type":"UDim2","x":[1,-16]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"CANCEL","TextWrapped":true,"TextColor3":{"b":1,"type":"Color3","g":1,"r":1},"Rotation":0,"Transparency":1,"BackgroundTransparency":1,"Position":{"y":[0,7],"type":"UDim2","x":[0,8]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":true,"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageButton","name":"CancelTrade","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":true,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":20,"type":"Vector2","x":16},"ZIndex":63,"BorderSizePixel":1,"Size":{"y":[0,76],"type":"UDim2","x":[0,250]},"Visible":true,"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":true,"ClipsDescendants":false,"SliceCenter":{"min":[4,4],"type":"Rect","max":[12,14]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"AutoButtonColor":false,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":67},"BackgroundTransparency":1,"Position":{"y":[0,548],"type":"UDim2","x":[1,-276]},"SliceScale":3,"ImageColor3":{"b":0.3137255012989044,"type":"Color3","g":0.27450981736183167,"r":0.9411764740943909},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"ImageLabel","name":"panel","properties":{"LayoutOrder":0,"ImageTransparency":0,"Selectable":false,"AnchorPoint":{"y":0.5,"type":"Vector2","x":0.5},"Image":"rbxassetid://124610969362884","ImageRectSize":{"y":32,"type":"Vector2","x":32},"ZIndex":61,"BorderSizePixel":1,"Size":{"y":[0,664],"type":"UDim2","x":[0,1120]},"ScaleType":{"value":"Enum.ScaleType.Slice","type":"EnumItem"},"Active":false,"ClipsDescendants":false,"SliceCenter":{"min":[9,9],"type":"Rect","max":[23,23]},"Transparency":1,"ResampleMode":{"value":"Enum.ResamplerMode.Pixelated","type":"EnumItem"},"Visible":true,"Rotation":0,"ImageRectOffset":{"y":0,"type":"Vector2","x":0},"BackgroundTransparency":1,"Position":{"y":[0.5,8],"type":"UDim2","x":[0.5,0]},"SliceScale":3,"ImageColor3":{"b":1,"type":"Color3","g":1,"r":1},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"BackgroundColor3":{"b":0.6470588445663452,"type":"Color3","g":0.6352941393852234,"r":0.6392157077789307}}}],"class":"TextButton","name":"Trade","properties":{"LayoutOrder":0,"FontFace":{"family":"rbxasset://fonts/families/LegacyArial.json","type":"Font","style":"Enum.FontStyle.Normal","weight":"Enum.FontWeight.Regular"},"Active":true,"TextStrokeColor3":{"b":0,"type":"Color3","g":0,"r":0},"TextStrokeTransparency":1,"AnchorPoint":{"y":0,"type":"Vector2","x":0},"TextColor3":{"b":0.20784315466880798,"type":"Color3","g":0.16470588743686676,"r":0.10588236153125763},"Selectable":true,"ZIndex":60,"BorderSizePixel":1,"Size":{"y":[1,0],"type":"UDim2","x":[1,0]},"TextXAlignment":{"value":"Enum.TextXAlignment.Center","type":"EnumItem"},"RichText":false,"Visible":true,"ClipsDescendants":false,"TextSize":8,"Text":"","TextWrapped":false,"AutoButtonColor":false,"Rotation":0,"Transparency":0.30000001192092896,"BackgroundTransparency":0.30000001192092896,"Position":{"y":[0,0],"type":"UDim2","x":[0,0]},"AutomaticSize":{"value":"Enum.AutomaticSize.None","type":"EnumItem"},"TextYAlignment":{"value":"Enum.TextYAlignment.Center","type":"EnumItem"},"TextScaled":false,"BackgroundColor3":{"b":0.054901961237192154,"type":"Color3","g":0.007843137718737125,"r":0.0235294122248888}}}]==]
 local template=H:JSONDecode(archivedTradeLayout)
 local view,root,picker,requestBox,doneBox
 local requestData,countdownAt
 local windows=setmetatable({},{__mode='k'})
 local function enum(value)
  local group,key=value:match('^Enum%.([%w_]+)%.([%w_]+)$')
  return group and Enum[group][key]
 end
 local function decode(value)
  if type(value)~='table'then return value end
  local k=value.type
  if k=='UDim2'then return UDim2.new(value.x[1],value.x[2],value.y[1],value.y[2])end
  if k=='UDim'then return UDim.new(value.scale,value.offset)end
  if k=='Vector2'then return Vector2.new(value.x,value.y)end
  if k=='Rect'then return Rect.new(value.min[1],value.min[2],value.max[1],value.max[2])end
  if k=='Color3'then return Color3.new(value.r,value.g,value.b)end
  if k=='EnumItem'then return enum(value.value)end
  if k=='Font'then return Font.new(value.family,enum(value.weight),enum(value.style))end
 end
 local function restore(record,parent)
  local n=Instance.new(record.class);n.Name=record.name
  for key,value in pairs(record.properties)do
   if key~='Transparency'or not n:IsA('GuiObject')then
    local decoded=decode(value);if decoded~=nil then n[key]=decoded end
   end
  end
  for _,child in ipairs(record.children)do restore(child,n)end
  n.Parent=parent;return n
 end
 local function connect(button,fn)
  button.Active=true;button.Selectable=true
  button.Activated:Connect(function()
   if w.app.dead then return end
   local ok,err=xpcall(fn,debug.traceback)
   if not ok then table.insert(w.app.errors,'Trade backup input: '..tostring(err));w.tell(err)end
  end)
 end
 local function label(parent,value,x,y,width,height,color)
  local n=w.make('TextLabel',parent,{BackgroundTransparency=1,Font=Enum.Font.Arcade,Text=tostring(value),TextSize=18,TextColor3=color or Color3.new(1,1,1),TextWrapped=true,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(width,height),ZIndex=74})
  w.make('UIStroke',n,{Color=Color3.fromRGB(18,10,30),Thickness=2});return n
 end
 local panelTemplate
 local function shell(name,title,width,height,onClose)
  local n=restore(template,w.hud);n.Name=name;n:SetAttribute('CatalogPixelTradeBackup',true);n.Visible=false
  local p=n:FindFirstChild('panel');panelTemplate=panelTemplate or p:Clone()
  if width then
   for _,c in ipairs(p:GetChildren())do if c.Name~='ribbon'and c.Name~='Close'and c.Name~='NavBack'then c:Destroy()end end
   p.Size=UDim2.fromOffset(width,height)
   local shadow=n:FindFirstChild('Frame');if shadow then shadow.Size=UDim2.fromOffset(width-6,height-6)end
  end
  p.ribbon.Label.Text=title;connect(p.Close,onClose);connect(p.NavBack,onClose);p.NavBack.Visible=false
  local function fit()
   if not n.Parent then return end
   local scale=p:FindFirstChild('BackupFit')or w.make('UIScale',p,{Name='BackupFit'})
   local sourceScale=w.hud:FindFirstChildOfClass('UIScale')
   local screen=w.hud.AbsoluteSize/(sourceScale and sourceScale.Scale or 1)
   scale.Scale=math.min(1,math.max(.1,(screen.X-110)/p.Size.X.Offset),math.max(.1,(screen.Y-90)/p.Size.Y.Offset))
   local shadow=n:FindFirstChild('Frame');if shadow then local s=shadow:FindFirstChild('BackupFit')or w.make('UIScale',shadow,{Name='BackupFit'});s.Scale=scale.Scale end
  end
  local connection=w.hud:GetPropertyChangedSignal('AbsoluteSize'):Connect(fit)
  n.Destroying:Connect(function()connection:Disconnect();windows[n]=nil end);fit()
  windows[n]=true;return n,p
 end
 local function showOnly(n)
  w.closeAll();for window in pairs(windows)do if window.Parent then window.Visible=window==n end end
  n.Visible=true
 end
 local function nativeButton(parent,name,value,x,y,width,height,fn,color)
  local b=panelTemplate:FindFirstChild('Ready'):Clone();b.Name=name;b.Position=UDim2.fromOffset(x,y);b.Size=UDim2.fromOffset(width,height);b.ImageColor3=color or Color3.fromRGB(80,170,255);b.Label.Text=value;b.Parent=parent;connect(b,fn);return b
 end
 local function clearCells(container)
  for _,c in ipairs(container:GetChildren())do if c:IsA('GuiObject')then c:Destroy()end end
 end
 local function cell(parent,kind,item,size,name,onClick)
  local holder=w.make('Frame',parent,{Name=name,BackgroundTransparency=1,Size=UDim2.fromOffset(size,size),ZIndex=73})
  local ok,result=pcall(w.drawCell,holder,kind,item,size)
  if not ok then
   holder:ClearAllChildren();label(holder,item.t or item.k or'ITEM',0,0,size,size)
   w.app.metrics.tradeCardFallbacks=(w.app.metrics.tradeCardFallbacks or 0)+1
  end
  local hit=w.make('TextButton',holder,{Name='Tap',Text='',BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ZIndex=90})
  connect(hit,onClick);return holder
 end
 local api={}
 local function hidePicker()
  if picker then picker.Visible=false end
  if view and root then root.Visible=true end
 end
 local function info(kind,item)
  local name=kind=='gear'and(w.Equip.Defs[item.t]or{}).name or kind=='pet'and(w.Pets.Def(item.k)or{}).name or item.k
  w.tell(name or'Item')
 end
 local function offers(container,offer,mine)
  clearCells(container);local count=0
  for _,kind in ipairs({'gear','pet','char','egg'})do
   for _,item in ipairs(offer[({gear='gear',pet='pets',char='chars',egg='eggs'})[kind]]or{})do
    count+=1
    cell(container,kind,item,110,'Offer_'..kind..'_'..tostring(item.id or item.k),function()
     if mine then w.call('remove',kind,item.id or item.k)else info(kind,item)end
    end)
   end
  end
  if count==0 then label(container,'NOTHING YET',0,0,110,110,Color3.fromRGB(170,160,205))end
 end
 function api.Show(session)
  view=session
  if not root or not root.Parent then
   root=shell('Trade','TRADE',nil,nil,function()w.call('cancel')end)
   local p=root.panel
   connect(p.Ready,function()if view then w.call('ready',not view.youReady)end end)
   connect(p.CancelTrade,function()w.call('cancel')end)
   for _,kind in ipairs({'gear','pet','egg'})do connect(p.YourSide['Add_'..kind],function()api.Pick(kind)end)end
  end
  local p=root.panel
  p.TheirSide:FindFirstChild('Label').Text=string.upper(tostring(session.partner)).."'S OFFER"
  p.YourSide.i_check.Visible=session.youReady==true;p.TheirSide.i_check.Visible=session.themReady==true
  offers(p.YourSide.Offer,session.you,true);offers(p.TheirSide.Offer,session.them,false)
  p.Ready.Label.Text=session.youReady and'UNREADY'or'READY'
  p.Ready.ImageColor3=session.youReady and Color3.fromRGB(255,150,40)or Color3.fromRGB(90,220,110)
  if session.countdown then
   if not countdownAt then countdownAt=os.clock()+session.countdown end
   p.TradeStatus.Text='BOTH READY - TRADING IN '..math.max(0,math.ceil(countdownAt-os.clock()))..'...'
  else
   countdownAt=nil
   p.TradeStatus.Text=session.youReady and('WAITING FOR '..string.upper(session.partner)..' TO PRESS READY')or session.themReady and(string.upper(session.partner)..' IS READY')or'PUT IN WHAT YOU WANT TO GIVE, THEN PRESS READY'
  end
  p.TradeStatus.TextColor3=session.themReady and Color3.fromRGB(150,230,255)or Color3.fromRGB(170,160,205)
  showOnly(root)
 end
 function api.Pick(kind)
  assert(view,'Open a local trade first')
  if picker then picker:Destroy()end
  local panel;picker,panel=shell('TradePick',kind=='gear'and'ADD GEAR'or kind=='pet'and'ADD A PET COPY'or'ADD ITEMS',kind=='egg'and 760 or 860,600,hidePicker)
  local list=w.make('ScrollingFrame',panel,{Name='TradeItemList',BackgroundTransparency=1,Position=UDim2.fromOffset(18,50),Size=UDim2.new(1,-36,1,-74),AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),ScrollBarThickness=8,ZIndex=72,BorderSizePixel=0})
  local available=w.available(kind,view);local count=0
  if kind=='egg'then
   w.make('UIListLayout',list,{Padding=UDim.new(0,10),SortOrder=Enum.SortOrder.LayoutOrder})
   for _,entry in ipairs(available)do
    count+=1;local item=entry.item
    local row=w.make('Frame',list,{Name='EggRow_'..entry.id,Size=UDim2.new(1,-10,0,112),BackgroundColor3=Color3.fromRGB(44,33,88),ZIndex=73,LayoutOrder=count})
    cell(row,'egg',item,90,'Icon',function()info('egg',item)end).Position=UDim2.fromOffset(10,10)
    label(row,entry.name or entry.id,110,8,280,26);label(row,'YOU HAVE '..entry.count,110,38,280,26)
    for i,n in ipairs({1,10,100})do
     nativeButton(row,'AddEgg_'..entry.id..'_'..n,'+'..n,110+(i-1)*160,70,150,36,function()
      local result=w.call('add','egg',entry.id,n);if result.ok then hidePicker()else w.tell(result.msg)end
     end)
    end
   end
  else
   w.make('UIGridLayout',list,{CellSize=UDim2.fromOffset(110,110),CellPadding=UDim2.fromOffset(12,12),SortOrder=Enum.SortOrder.LayoutOrder,FillDirectionMaxCells=6})
   for _,entry in ipairs(available)do
    count+=1;local c=cell(list,kind,entry.item,110,'Pick_'..entry.id,function()
     local result=w.call('add',kind,entry.id);if result.ok then hidePicker()else w.tell(result.msg)end
    end);c.LayoutOrder=count
   end
  end
  if count==0 then label(list,'NO AVAILABLE ITEMS TO TRADE',0,0,680,60,Color3.fromRGB(170,160,205))end
  showOnly(picker)
 end
 function api.Answer(id,yes)
  if not requestData or requestData.fromId~=id then return end
  requestData=nil;if requestBox then requestBox.Visible=false end
  w.call(yes and'yes'or'no',id)
 end
 function api.HasRequest()return requestData~=nil end
 function api.Event(action,payload)
  if action=='request'then
   requestData=payload;local ticket=payload
   if requestBox then requestBox:Destroy()end
   local panel;requestBox,panel=shell('TradeRequest','TRADE REQUEST',620,300,function()api.Answer(payload.fromId,false)end)
   label(panel,string.upper(payload.from)..' WANTS TO TRADE',24,70,572,60)
   nativeButton(panel,'AcceptTrade','ACCEPT',30,180,260,70,function()api.Answer(payload.fromId,true)end,Color3.fromRGB(90,220,110))
   nativeButton(panel,'DeclineTrade','DECLINE',320,180,260,70,function()api.Answer(payload.fromId,false)end,Color3.fromRGB(240,70,80))
   showOnly(requestBox)
   task.delay(payload.time or 30,function()if requestData==ticket then requestData=nil;if requestBox then requestBox.Visible=false end end end)
  elseif action=='open'or action=='update'then api.Show(payload)
  elseif action=='closed'or action=='done'then
   view=nil;countdownAt=nil
   for _,n in ipairs({root,picker,requestBox})do if n then n.Visible=false end end
   requestData=nil
   if action=='done'then
    if doneBox then doneBox:Destroy()end
    local panel;doneBox,panel=shell('TradeDone','TRADE COMPLETED!',760,460,function()doneBox.Visible=false end)
    label(panel,'TRADE COMPLETED!',30,80,700,60,Color3.fromRGB(90,220,110))
    local area=w.make('Frame',panel,{Name='ReceivedOffer',Position=UDim2.fromOffset(30,150),Size=UDim2.fromOffset(700,200),BackgroundTransparency=1})
    w.make('UIGridLayout',area,{CellSize=UDim2.fromOffset(110,110),CellPadding=UDim2.fromOffset(12,12)})
    offers(area,payload and payload.got or{},false)
    nativeButton(panel,'Done','DONE',240,360,280,70,function()doneBox.Visible=false end,Color3.fromRGB(90,220,110));showOnly(doneBox)
   elseif payload and payload.msg then w.tell(payload.msg)end
  end
 end
 function api.Close()for n in pairs(windows)do if n.Parent then n.Visible=false end end end
 function api.Cell(parent,kind,item,props)return cell(parent,kind,item,props.size or 110,props.Name or'Cell',props.Activated or function()info(kind,item)end)end
 function api.Open()if view then api.Show(view)end end
 function api.OnData()end
 function api.RefreshList()end
 function api.Init()end
 table.insert(w.app.connections,game:GetService('RunService').Heartbeat:Connect(function()
  if countdownAt and root and root.Parent and root.Visible then root.panel.TradeStatus.Text='BOTH READY - TRADING IN '..math.max(0,math.ceil(countdownAt-os.clock()))..'...'end
 end))
 table.insert(w.app.restoreCallbacks,function()if panelTemplate then panelTemplate:Destroy()end end)
 return api
end

assert(type(decompile)=='function','Catalog Pixel requires native interface inspection support')
local native,Kit
local shopDefs,shopServices,purchaseProxy
local applyTrade
local tradeState
local closeWindows,openNative,refreshNative,updatePetView,openCosmetics,restorePets
local localCall
local events={}
local fakeNet={}
function fakeNet.Func(name)return {InvokeServer=function(_,...)return localCall(name,...)end}end
function fakeNet.Event(name)
 if not events[name]then events[name]=Instance.new('BindableEvent')end
 return {OnClientEvent=events[name].Event,FireServer=function(_,...)return localCall(name,...)end}
end
local loadNative,initNative
local nativeLoads={}
local nativeInitializations={}
local initializedModules={}
local serviceProxies={}
local dataChanged=Instance.new('BindableEvent')
local localPlayerData={Get=data,Data=data,IsLoaded=function()return true end,WaitUntilLoaded=function()return state end,
 Changed=function(fn)local c=dataChanged.Event:Connect(fn);table.insert(app.connections,c);return function()c:Disconnect()end end,
 On=function()return function()end end,WaitForReplyData=function()end}
function localPlayerData.Predict(fn,args)
 if type(fn)=='function'then local ok,result=pcall(fn,state,args);if ok then save(true);return result end end
end
function localPlayerData.PredictDuring(_,_,invoke)return invoke()end
local dataNoticePending=false
app.notifyNative=function()
 if dataNoticePending or app.dead then return end;dataNoticePending=true
 task.defer(function()
  dataNoticePending=false;if app.dead then return end
  local changed={};for k in pairs(state)do changed[k]=true end
  dataChanged:Fire(changed)
 end)
end
table.insert(app.restoreCallbacks,function()dataChanged:Destroy()end)
local localScreens={Use=function(name)
 local exports=require(clientModule(name))
 return setmetatable({},{__index=function(_,key)
  if app.modules[name]then return app.modules[name][key]end
  if type(exports[key])~='function'then return exports[key]end
  -- Never decompile/yield inside a metamethod. The method body runs after lookup returns.
  return function(...)return loadNative(name)[key](...)end
 end})
end,IsPort=function(name)return clientModule(name).Parent.Name=='Screens'end}
local isolatedModules={Hud=true,Windows=true,Components=true,Pieces=true,Request=true,HeroesNav=true,WindowTabs=true,MoreNav=true,ArenaNav=true,CharmArt=true}
local localState,localVide
local function nativeConstant(module,predicate)
 local seen={}
 local function scan(fn,depth)
  if type(fn)~='function'or seen[fn]or depth>6 then return end;seen[fn]=true
  for _,v in pairs(debug.getupvalues(fn))do
   if type(v)=='table'and predicate(v)then return v end
   if type(v)=='function'then local result=scan(v,depth+1);if result then return result end end
  end
 end
 for _,fn in pairs(require(module))do local result=scan(fn,0);if result then return result end end
end
local function ownedService(name)
 if serviceProxies[name]then return serviceProxies[name]end
 local real=game:GetService(name)
 local proxy=setmetatable({},{__index=function(_,key)
  local value=real[key]
  if typeof(value)=='RBXScriptSignal'then return {
   Connect=function(_,fn)local c=value:Connect(fn);table.insert(app.connections,c);return c end,
   Once=function(_,fn)local c=value:Once(fn);table.insert(app.connections,c);return c end,
   Wait=function()return value:Wait()end}end
  if type(value)=='function'then return function(_,...)return value(real,...)end end
  return value
 end})
 serviceProxies[name]=proxy;return proxy
end
local realMeta=require(RS.Shared.Meta)
local displayMeta=table.clone(realMeta)
local displayPets=table.clone(Pets)
function app.capacityFor(d,kind)
 local key=kind=='Pet'and'petbag'or'bag'
 local bonus=kind=='Pet'and(Pets.BagBonus or 100)or(realMeta.BagBonus or 250)
 return 100+(Defs.HasPass(d,key)and bonus or 0)
end
displayMeta.BagCap=function(d)return app.capacityFor(d,'Gear')end
displayMeta.BagWarn=function(d)return displayMeta.BagCap(d)-10 end
displayPets.Cap=function(d)return app.capacityFor(d,'Pet')end

function app.gearStatsData(d)
 local real=ctx.data();local s=table.clone(d)
 s.gear=table.clone(real.gear or{});s.equip=table.clone(real.equip or{})
 for id,g in pairs(d.gear or{})do s.gear[id]=g end
 for hero,slots in pairs(d.equip or{})do
  local combined={}
  for _,id in ipairs((real.equip or{})[hero]or{})do if id~=''then table.insert(combined,id)end end
  for _,id in ipairs(slots)do if id~=''then table.insert(combined,id)end end
  s.equip[hero]=combined
 end
 return s
end
local function statsData(d)
 local s=settings.gearStatPreview and app.gearStatsData(d)or table.clone(d);local real=ctx.data()
 for _,k in ipairs({'gear','equip','petBag','petId','petSkinOn','petSkinHide','passOwn','crownXP'})do
  if not(settings.gearStatPreview and(k=='gear'or k=='equip'))then s[k]=real[k]end
 end
 return s
end
for _,name in ipairs({'FighterStats','TeamPower','TeamBonusOf','TeamBonuses','GearBonus'})do
 displayMeta[name]=function(d,...)return realMeta[name](statsData(d),...)end
end
app.statsForHero=displayMeta.FighterStats
app.statPreviewData=statsData
local function sandboxRequire(module)
 if module==RS.Shared.Net then return fakeNet end
 if module==RS.Shared.Defs and shopDefs then return shopDefs end
 if module==clientModule('Purchase')then return purchaseProxy end
 if module==RS.Shared.Meta then return displayMeta end
 if module==RS.Shared.Pets then return displayPets end
 if module==clientModule('PlayerData')then return localPlayerData end
 if module.Name=='Screens'and module.Parent==RS.Client then return localScreens end
 if module.Name=='State'and module.Parent==RS.Client then
  if not localState then
   local real=require(module);local store=real.new(localPlayerData)
   localState=table.clone(real);for k,v in pairs(store)do localState[k]=v end
   localState.HudScale=function()return nativeScale.Scale end
   table.insert(app.restoreCallbacks,store.Destroy)
  end
  return localState
 end
 if module.Name=='VideSetup'and module.Parent==RS.Client then
  if not localVide then
   localVide=table.clone(require(module))
   for _,key in ipairs({'root','mount'})do local original=localVide[key]
    localVide[key]=function(...)
     local results={original(...)}
     if type(results[1])=='function'then
      local dispose,disposed=results[1],false
      results[1]=function()
       if disposed then return end;disposed=true
       local ok,err=pcall(dispose)
       if not ok and not tostring(err):find('root already destroyed',1,true)then error(err,0)end
      end
      table.insert(app.restoreCallbacks,results[1])
     end
     return unpack(results)
    end
   end
  end
  return localVide
 end
 if module:IsDescendantOf(clientModule('Menus'))then return loadNative('Menus/'..module.Name)end
 if module.Parent==RS.Client and(module.Name=='UIKit'or isolatedModules[module.Name]or module.Name:match('UI$'))then return loadNative(module.Name)end
 if module.Parent==RS.Client:FindFirstChild('Screens')then return loadNative(module.Name)end
 return require(module)
end
loadNative=function(name)
 if app.modules[name]then return app.modules[name]end
 local pending=nativeLoads[name]
 if pending then
  assert(pending.owner~=coroutine.running(),'Recursive native load: '..name)
  while not pending.done do assert(not app.dead,'Catalog closed while loading '..name);task.wait()end
  assert(pending.ok,pending.error);return pending.result
 end
 local job={owner=coroutine.running()};nativeLoads[name]=job
 job.ok,job.result=xpcall(function()
  local module=clientModule(name)
  env.CatalogPixelSources=env.CatalogPixelSources or{}
  local source=env.CatalogPixelSources[module]
  if not source then source=assert(decompile(module));env.CatalogPixelSources[module]=source end
  source=source:gsub(':%s*function([%?%,%)])',': any%1')
  local charmSheets
  if name=='CharmArt'then
   charmSheets=nativeConstant(module,function(v)return rawget(v,0)=='CharmPendants'end)
   assert(charmSheets,'Native charm sheet layout changed')
   local replacements
   source,replacements=source:gsub('local (%w+) = { "CharmPendants",.- };','local %1 = CatalogPixelCharmSheets;')
   assert(replacements==1,'Native charm sheet declaration changed')
   -- Native growth callbacks can outlive a charm swap and retain a destroyed layer.
   source=source:gsub('if (%w+)%.Parent ~= (%w+) then%s*(%w+)%.Parent = (%w+);%s*end;',function(layer,parent,lhs,rhs)
    if layer~=lhs or parent~=rhs then return 'if '..layer..'.Parent ~= '..parent..' then '..lhs..'.Parent = '..rhs..'; end;'end
    return 'if '..layer..'.Parent ~= '..parent..' then local ok=pcall(function() '..layer..'.Parent='..parent..' end);if not ok then return end end;'
   end)
  end
  local chunk,err=loadstring(source,'CatalogPixel.Native.'..name);assert(chunk,err)
  local scope=setmetatable({script=module,require=sandboxRequire},{__index=getfenv()})
  scope.CatalogPixelCharmSheets=charmSheets
  scope.game=setmetatable({GetService=function(_,key)
   if(name=='ShopUI'or name=='GiftUI')and shopServices and shopServices[key]then return shopServices[key]end
   if key=='UserInputService'or key=='GuiService'or key=='RunService'then return ownedService(key)end
   return game:GetService(key)
  end},{__index=function(_,key)return game[key]end})
  setfenv(chunk,scope)
  local result=chunk()
  if type(result)=='table'and table.isfrozen(result)then result=table.clone(result)end
  assert(not app.dead and env.APLPreview==app,'Catalog closed while loading '..name)
  -- Imported shortcut callbacks must initialize their destination as well as top-level routes.
  if type(result)=='table'and type(result.Init)=='function'and name~='GiftUI'and name~='TradeUI'then
   for key,fn in pairs(result)do
    if type(fn)=='function'and(key:match('^Open')or key:match('^Pick'))then
     result[key]=function(...)initNative(name);return fn(...)end
    end
   end
  end
  app.modules[name]=result;return result
 end,debug.traceback)
 job.error=not job.ok and job.result or nil;job.done=true;nativeLoads[name]=nil
 assert(job.ok,job.error);return job.result
end
Kit=loadNative('UIKit')
native={};app.native=native
local function empty()return {gear={},pets={},chars={},eggs={}}end
function app:callGameUI(fn,...)
 local identity=type(getthreadidentity)=='function'and getthreadidentity()
 local scoped=identity and type(setthreadidentity)=='function'
 if scoped then setthreadidentity(2)end
 local result=table.pack(pcall(fn,...))
 if scoped then setthreadidentity(identity)end
 if not result[1]then error(result[2],0)end
 return table.unpack(result,2,result.n)
end
closeWindows=function()
 app.purchaseEpoch=(app.purchaseEpoch or 0)+1
 -- The game's closeAll now lazily loads its navigation modules. Run that
 -- native boundary as game UI even when opened by an executor input callback.
 if ctx.closeAll then app:callGameUI(ctx.closeAll)end
 for _,n in ipairs(nativeHud:GetChildren())do if n:IsA('GuiObject')then n.Visible=false end end
end
local function contextFor(name)
 local source=findContext(clientModule(name))or ctx
 local c={}
 -- Read-only rendering helpers remain native; every navigation/mutation callback is replaced.
 for _,key in ipairs({'sprite','gradeBadge','blackout','crestImage','banner','medalSource','clock','rushRest'})do c[key]=source[key]or ctx[key]end
 c.sprite=function(parent,key,evo,options)
  options=table.clone(options or{})
  if options.skin==nil then options.skin=Defs.SkinShown(state,key)or false end
  return ctx.sprite(parent,key,evo,options)
 end
 if name=='ShopUI'then
  local banner=c.banner
  c.banner=function(title,description,...)
   app.lastBanner={title=title,description=description}
   if banner then return banner(title,description,...)end
  end
 end
 c.hud=nativeHud;c.gui=nativeGui;c.hudScale=nativeScale
 c.hudRefs={heroesDots={}}
 c.data=data;c.closeAll=closeWindows;c.toast=tell;c.refresh=function()if refreshNative then refreshNative()end end
 c.openTeam=function()openNative('Units')end;c.openPets=function()openNative('Pet')end
 c.openBag=function()openNative('Item')end;c.openSmith=function()openNative('Gear')end
 c.openDetail=function(key)initNative('TeamUI').OpenDetail(key)end
 c.itemDetails=function(...)return initNative('Menus').ItemDetails(...)end
 c.openGear=function()openNative('Gear')end
 c.openRoll=function()tell('Use the local catalog to add copies')end
 c.openCosmetics=function(key)openCosmetics(key)end
 for _,k in ipairs({'hatch','openWbBag','openCrests','openRaid','openRush','buyPass'})do c[k]=function()tell('This action is outside the local catalog')end end
 c.buyPass=function(key)
  for _,row in ipairs(app.products or{})do if row.kind=='Pass'and row.key==key then return app:purchase(row.id)end end
 end
 c.wearSkin=function(key,unit)return localCall('Pet','fskin',key,unit or Defs.FighterSkins[key].char)end
 c.useSecret=function(key)
  local def=Pets.UnitStacks[key];if not def or(state[def.field]or 0)<1 then return end
  if(state.owned[key]or 0)>=5 then return {ok=false,msg='MAX +5'}end
  state[def.field]-=1
  if state.owned[key]==nil then state.owned[key]=0;state.lv[key]=1;state.evo[key]=def.evo==true
  else state.owned[key]=math.min(5,(state.owned[key]or 0)+1)end
  if state.owned[key]>=5 then state.dupes[key]=0 end
  save(true);refreshNative();return {ok=true}
 end
 if name=='HubUI'then
  c.tiles=copied(source.tiles or{});c.status=source.status
  local destinations={gear={'Menus','OpenGear'},smith={'BlacksmithUI','Open'},inventory={'InventoryUI','Open'},crests={'CrestsUI','Open'},awaken={'Menus','OpenAwakening'},ramen={'RamenUI','Open'}}
  for _,tiles in pairs(c.tiles)do for _,tile in ipairs(tiles)do
   local target=destinations[tile.id]
   if target then tile.open=function()local m=initNative(target[1]);return m[target[2]]()end end
  end end
 end
 return c
end
initNative=function(name)
 local m=loadNative(name)
 if initializedModules[name]==m and app.initialized[name]then return m end
 local pending=nativeInitializations[name]
 if pending then
  assert(pending.owner~=coroutine.running(),'Recursive native initialization: '..name)
  while not pending.done do assert(not app.dead,'Catalog closed while initializing '..name);task.wait()end
  assert(pending.ok,pending.error);return initNative(name)
 end
 local job={owner=coroutine.running()};nativeInitializations[name]=job
 app.initialized[name]=nil;initializedModules[name]=nil
 job.ok,job.error=xpcall(function()
  m.Init(contextFor(name))
  assert(not app.dead and env.APLPreview==app,'Catalog closed while initializing '..name)
  initializedModules[name]=m;app.initialized[name]=true
 end,debug.traceback)
 if not job.ok then app.initialized[name]=nil;initializedModules[name]=nil end
 job.done=true;nativeInitializations[name]=nil
 assert(job.ok,name..': '..tostring(job.error))
 return m
end
-- Guard only the Trade renderer. The session/inventory controller stays shared.
do
 local primary,backup,retired
 local switching=false
 local tradeRoots={Trade=true,TradePick=true,TradePiece=true,TradePet=true,TradeList=true,TradeDone=true,TradeRequest=true}
 local function retireNative()
  if primary and type(primary.Event)=='function'then pcall(primary.Event,'closed',{msg=''})end
  if not retired then retired=make('Frame',nativeGui,{Name='RetiredTradeUI',Visible=false,Size=UDim2.fromScale(1,1),BackgroundTransparency=1})end
  for _,n in ipairs(nativeHud:GetChildren())do
   if tradeRoots[n.Name]and not n:GetAttribute('CatalogPixelTradeBackup')then n.Parent=retired end
  end
 end
 local function available(kind,session)
  local list,used={},{}
  for _,item in ipairs(session.you[({gear='gear',pet='pets',egg='eggs'})[kind]]or{})do used[item.id or item.k]=true end
  local ok,blocked=pcall(function()return require(RS.Shared.TradeItems)end)
  if kind=='gear'then
   for id,item in pairs(state.gear or{})do
    if not used[id]and not realMeta.Wearer(state,id)and not(state.smithPending and state.smithPending.id==id)and realMeta.GearTradeable(item)and not(ok and blocked.IsGearBlocked(item))then
     local copy=copied(item);copy.id=id;table.insert(list,{id=id,item=copy,order=-(item.r or 0),name=(Equip.Defs[item.t]or{}).name or item.t})
    end
   end
  elseif kind=='pet'then
   for id,item in pairs(state.petBag or{})do
    local def=Pets.Def(item.k)
    if def and id~=state.petId and not used[id]and not(ok and blocked.IsPetBlocked(item))then
     local copy=copied(item);copy.id=id;table.insert(list,{id=id,item=copy,order=-(def.rarity or 0)*1000-(item.st or 0)*100,name=def.name or item.k})
    end
   end
  elseif kind=='egg'then
   for _,def in ipairs(Pets.Stacks)do
    local count=Pets.Eggs(state,def.key)
    if count>0 and not def.bound and not(ok and blocked.IsStackBlocked(def.key))and(def.key~='winter_egg'or state.paidOk==true)and(not Defs.IsRandomPass(def.pass)or session.canTradeVouchers==true)then
     table.insert(list,{id=def.key,item={k=def.key,n=count},count=count,name=def.name or def.key,order=0})
    end
   end
  end
  table.sort(list,function(a,b)if a.order~=b.order then return a.order<b.order end;if a.name~=b.name then return a.name<b.name end;return a.id<b.id end)
  return list
 end
 local function drawCell(parent,kind,item,size)
  if kind=='gear'then return Kit.gearCell(parent,item,{size=size,ZIndex=74})end
  if kind=='pet'then return initNative('PetsUI').Cell(parent,item,{size=size,ZIndex=74})end
  if kind=='egg'then
   local holder=app.catalogIcon(parent,'Item',item.k,size,UDim2.fromOffset(0,0))
   make('TextLabel',holder,{Name='EggCount',Text='x'..tostring(item.n or 1),Font=Enum.Font.Arcade,TextSize=20,TextColor3=Kit.C.white,TextStrokeTransparency=0,TextStrokeColor3=Kit.C.ink,BackgroundTransparency=1,Position=UDim2.new(0,0,1,-28),Size=UDim2.new(1,0,0,28),ZIndex=80});return holder
  end
 end
 local function activateBackup(reason)
  if backup then return backup end
  assert(not switching,'Trade backup initialization is already running');switching=true
  app.tradeBackupReason=tostring(reason);app.tradeRenderer='backup'
  retireNative()
  backup=createTradeBackup({app=app,make=make,hud=nativeHud,data=data,Equip=Equip,Pets=Pets,tell=tell,closeAll=function()
   -- A changed game's CloseAll must not prevent the saved window from opening.
   app.purchaseEpoch=(app.purchaseEpoch or 0)+1
   if ctx.closeAll then pcall(app.callGameUI,app,ctx.closeAll)end
   retireNative()
   for _,n in ipairs(nativeHud:GetChildren())do if n:IsA('GuiObject')then n.Visible=false end end
  end,call=function(...)return localCall('Trade',...)end,available=available,drawCell=drawCell})
  app.tradeBackup=backup;app.metrics.tradeFailovers=(app.metrics.tradeFailovers or 0)+1;switching=false
  return backup
 end
 local function contract(method)
  if method=='Show'then
   local root=nativeHud:FindFirstChild('Trade')
   if not root or not root.Visible then return false end
   for _,key in ipairs({'Ready','CancelTrade','Add_gear','Add_pet','Add_egg'})do
    local button=root:FindFirstChild(key,true)
    if not button or not button:IsA('GuiButton')then return false end
   end
  elseif method=='Pick'then
   local root=nativeHud:FindFirstChild('TradePick');if not root or not root.Visible then return false end
  end
  return true
 end
 local function invoke(method,...)
  if backup then return backup[method](...)end
  local args=table.pack(...)
  local fn=primary and primary[method]
  local result=table.pack(pcall(function()
   assert(type(fn)=='function','Trade renderer is missing '..method)
   local values=table.pack(fn(table.unpack(args,1,args.n)))
   assert(contract(method),'Trade renderer layout changed: '..method)
   if method=='Event'and args[1]=='request'then
    local request=nativeHud:FindFirstChild('TradeRequest',true);local accept=request and request:FindFirstChild('AcceptTrade',true)
    assert(request and request.Visible and accept and accept:IsA('GuiButton'),'Trade invitation layout changed')
   end
   return table.unpack(values,1,values.n)
  end))
  if result[1]then return table.unpack(result,2,result.n)end
  local renderer=activateBackup(result[2])
  if method~='Show'and tradeState then renderer.Show(copied(tradeState))end
  return renderer[method](table.unpack(args,1,args.n))
 end
 for _,method in ipairs({'Show','Event','Pick','Answer','HasRequest','Cell','Open','Close','OnData','RefreshList'})do native[method]=function(...)return invoke(method,...)end end
 local ok,err=xpcall(function()
  primary=loadNative('TradeUI')
  for _,key in ipairs({'Init','Show','Event','Pick','Answer','HasRequest','Cell','Open','Close'})do assert(type(primary[key])=='function','Trade renderer is missing '..key)end
  primary.Init(contextFor('TradeUI'));app.initialized.TradeUI=true;initializedModules.TradeUI=primary;app.tradeRenderer='native'
 end,debug.traceback)
 if not ok then activateBackup(err)end
 if primary and not backup and type(hookfunction)=='function'then
  -- Native Add buttons call their own Pick closure instead of the public proxy.
  local rawPick=primary.Pick;local previous
  previous=hookfunction(rawPick,function(kind)
   if backup then if tradeState then backup.Show(copied(tradeState))end;return backup.Pick(kind)end
   local success,result=xpcall(function()previous(kind);assert(contract('Pick'),'Trade picker layout changed')end,debug.traceback)
   if not success then local renderer=activateBackup(result);if tradeState then renderer.Show(copied(tradeState))end;return renderer.Pick(kind)end
   return result
  end)
  -- The outer proxy must call the unhooked function to avoid nested dispatch.
  primary.Pick=previous
  table.insert(app.restoreCallbacks,function()hookfunction(rawPick,previous)end)
 end
 local elapsed=0
 table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)
  elapsed+=dt;if elapsed<.5 or app.dead then return end;elapsed=0
  if not backup and tradeState then
   local root=nativeHud:FindFirstChild('Trade')
   if not root or not root:FindFirstChild('Ready',true)then activateBackup('Trade window disappeared while open').Show(copied(tradeState))end
  end
 end))
end

openNative=function(kind,key)
 app.navigationCount=(app.navigationCount or 0)+1
 syncData()
 if kind=='Units'then
  initNative('LevelUI');initNative('BondUI');initNative('SkillUI');initNative('Menus')
  if RS.Client:FindFirstChild('HeroesNav')then initNative('CrestsUI')end
  initNative('TeamUI').Open()
 elseif kind=='Pet'then initNative('PetsUI').Open(key)
 elseif kind=='PetSkin'or kind=='Charm'then initNative('PetsUI').Open(nil,nil,'skins')
 elseif kind=='Gear'then initNative('Menus').OpenGear()
 else initNative('InventoryUI').Open(key)end
end
local refreshPending=false
local windowGroups={InventoryUI={'Inventory'},PetsUI={'Pets'},TeamUI={'Team','Detail','Heroes','HeroDetail'},Menus={'Gear','GearView','PickGear','PickFighter'},ShopUI={'Shop'}}
refreshNative=function()
 if app.dead or refreshPending then return end
 app.notifyNative()
 refreshPending=true
 task.delay(.15,function()
  refreshPending=false;if app.dead then return end
  for name,windows in pairs(windowGroups)do
   local m=app.initialized[name]and app.modules[name]
   local visible=false
   for _,key in ipairs(windows)do local n=nativeHud:FindFirstChild(key);if n and n.Visible then visible=true;break end end
   if m and visible then
    local fn=name=='Menus'and m.RefreshGear or m.Refresh
    if fn then local ok,err=pcall(fn);app.metrics.nativeRefreshes+=1;if not ok then table.insert(app.errors,name..': '..tostring(err))end end
   end
  end
  if app.refreshDupePage then app:refreshDupePage()end
 end)
end
local livePet=require(clientModule('PetView'))
local petView
local hiddenPets={}
local petWatch
local petLayer,petParent
local petUpdating,petQueued=false,false
local petGeneration=0
local function hidePetRoot(root)
 if not app.petOverride or not root or not root.Parent then return end
 if not hiddenPets[root]then
  local entry={visible=root.Visible};hiddenPets[root]=entry
  entry.connection=root:GetPropertyChangedSignal('Visible'):Connect(function()if app.petOverride and root.Visible then root.Visible=false end end)
 end
 if root.Visible then root.Visible=false end
end
local function adoptPetParent(live)
 local parent=live.root.Parent
 if petParent~=parent then
  if petWatch then petWatch:Disconnect()end
  petParent=parent
  -- Older versions could leave an untracked copy when their first decompile yielded.
  -- Only remove duplicate pet sprites at the local pet's exact location; keep the real view.
  for _,root in ipairs(parent:GetChildren())do
   if root~=live.root and root:IsA('GuiObject')and root.Name=='Pet'and root.Position==live.root.Position and root:FindFirstChild('Body')and root:FindFirstChild('Sprite',true)then root:Destroy()end
  end
  petWatch=parent.ChildAdded:Connect(function(root)
   if app.petOverride and root:IsA('GuiObject')and root.Name=='Pet'then hidePetRoot(root)end
  end)
  table.insert(app.connections,petWatch)
 end
 if not petLayer or not petLayer.Parent then
  petLayer=make('Frame',parent,{Name='CatalogPixelPetLayer',BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ZIndex=134})
  petLayer:SetAttribute('CatalogPixelCosmetic',true)
 elseif petLayer.Parent~=parent then petLayer.Parent=parent end
 petView.Init({units=petLayer})
 hidePetRoot(live.root)
end
updatePetView=function()
 if app.dead then return end
 app.petOverride=true
 if petUpdating then petQueued=true;return end
 petUpdating=true
 local generation=petGeneration
 local ok,err=xpcall(function()
  if not petView then petView=loadNative('PetView')end
  if app.dead or not app.petOverride or generation~=petGeneration then return end
  local live=livePet.Current()
  if not live or not live.root or not live.root.Parent then return end
  adoptPetParent(live)
  local snap=Pets.Snap(state)
  if snap and Pets.SkinHidden(state,state.petId)then snap.skin=nil end
  local existing=petView.Current()
  if existing and not existing.root.Parent then petView.Clear()end
  if snap then
   snap.id=tostring(state.petId)..':'..tostring(snap.key)..':'..tostring(snap.form)..':'..tostring(snap.skin)..':'..tostring(snap.hide)
   petView.Set(snap,true)
   local shown=petView.Current()
   if shown then shown.root.Parent=petLayer;shown.root.Position=live.root.Position;shown.root:SetAttribute('CatalogPixelCosmetic',true)end
   -- This layer belongs only to Catalog Pixel, so stale views can be disposed safely.
   for _,root in ipairs(petLayer:GetChildren())do if root:IsA('GuiObject')and(not shown or root~=shown.root)then root:Destroy()end end
  else petView.Clear()end
 end,debug.traceback)
 petUpdating=false
 if not ok then
  if not app.dead and env.APLPreview==app and generation==petGeneration then table.insert(app.errors,'Pet display: '..tostring(err))end
  restorePets();return
 end
 if petQueued and app.petOverride and not app.dead then petQueued=false;task.defer(updatePetView)end
end
restorePets=function()
 app.petOverride=false;petGeneration+=1;petQueued=false
 if petWatch then petWatch:Disconnect();petWatch=nil end
 if petView then petView.Clear()end
 if petLayer then petLayer:Destroy();petLayer=nil end
 petParent=nil
 for n,entry in pairs(hiddenPets)do
  entry.connection:Disconnect();if n.Parent then n.Visible=entry.visible end
 end
 table.clear(hiddenPets)
end
local petClock=0
table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)
 if not app.petOverride then return end
 petClock+=dt;if petClock<.2 then return end;petClock=0
 updatePetView()
 for n,entry in pairs(hiddenPets)do if not n.Parent then entry.connection:Disconnect();hiddenPets[n]=nil end end
end))
app.cosmeticPet=function()return petView and petView.Current()end
app.realPet=function()return livePet.Current()end
local originalPetEvent=livePet.Event
local petEventTarget=originalPetEvent
local function forwardPetEvent(message)
 if app.dead or not app.petOverride or type(message)~='table'then return originalPetEvent(message)end
 if message.op=='set'then
  local result=originalPetEvent(message);task.defer(updatePetView);return result
 end
 if message.op~='act'then return originalPetEvent(message)end
 updatePetView()
 local shown=petView and petView.Current()
 if not shown or not shown.root.Parent then return originalPetEvent(message)end
 local visual=copied(message)
 visual.id=shown.id;visual.key=shown.key;visual.form=shown.form
 local ok,err=pcall(petView.Event,visual)
 if ok then app.metrics.petSkillEvents=(app.metrics.petSkillEvents or 0)+1
 else table.insert(app.errors,'Pet skill display: '..tostring(err))end
end
if type(hookfunction)=='function'then
 local ok,previous=pcall(hookfunction,petEventTarget,forwardPetEvent)
 if ok and type(previous)=='function'then
  originalPetEvent=previous
  table.insert(app.restoreCallbacks,function()hookfunction(petEventTarget,previous)end)
 end
end
if not table.isfrozen(livePet)then
 livePet.Event=forwardPetEvent
 table.insert(app.restoreCallbacks,function()if livePet.Event==forwardPetEvent then livePet.Event=petEventTarget end end)
end
table.insert(app.restoreCallbacks,restorePets)
app.forwardPetEvent=forwardPetEvent
local tradeEpoch=0
local autoReadyEpoch=0
local function finishIfReady()
 if not tradeState or not(tradeState.youReady and tradeState.themReady)then return end
 local session=tradeState;tradeEpoch+=1;local token=tradeEpoch
 session.countdown=3;native.Show(copied(session))
 task.delay(3,function()
  if app.dead or tradeState~=session or token~=tradeEpoch or not(session.youReady and session.themReady)then return end
  local ok,msg=applyTrade(session)
  if not ok then session.youReady=false;session.themReady=false;session.countdown=nil;native.Show(copied(session));tell(msg);return end
  local got=copied(session.them)
  tradeState=nil;tradeEpoch+=1;app.lastTradeDone=true
  native.Event('done',{got=got})
 end)
end
local function refreshTrade()
 autoReadyEpoch+=1
 tradeEpoch+=1
 if tradeState then tradeState.countdown=nil;native.Show(copied(tradeState));finishIfReady()end
end
function app:openTrade(name)
 self.pendingBotTradeRequest=nil
 autoReadyEpoch+=1
 self.lastTradeDone=false
 settings.partner=tostring(name or settings.partner):match('^%s*(.-)%s*$');save(true)
 tradeState={partner=settings.partner~=''and settings.partner or'Local Bot',you=empty(),them=empty(),youReady=false,themReady=false}
 native.Show(copied(tradeState));return tradeState
end
function app:partnerReady()if tradeState then tradeState.themReady=not tradeState.themReady;refreshTrade()end end
local function queueBotReady(session,requiresReady)
 if not settings.tradeAutoAccept then return end
 autoReadyEpoch+=1;local token=autoReadyEpoch
 task.delay(3,function()
  if app.dead or token~=autoReadyEpoch or not settings.tradeAutoAccept or tradeState~=session or session.themReady or(requiresReady and not session.youReady)then return end
  session.themReady=true;refreshTrade()
 end)
end
function app:setTradeAutoAccept(on)
 settings.tradeAutoAccept=on==true;autoReadyEpoch+=1;save(true)
 if settings.tradeAutoAccept and tradeState and tradeState.youReady and not tradeState.themReady then queueBotReady(tradeState,true)end
 return settings.tradeAutoAccept
end
local function tradeCall(action,kind,id,count)
 if action=='yes'then
  local bot=app.botById and app:botById(app.invitedId)
  if bot then app:selectBot(bot)end
  app.invitedId=nil
  local session=app:openTrade(settings.partner)
  queueBotReady(session,false)
  return {ok=true}
 end
 if action=='no'then return {ok=true}end
 if action=='ask'then app:inviteBot();return {ok=true}end
 if action=='cancel'then app.pendingBotTradeRequest=nil;autoReadyEpoch+=1;tradeState=nil;native.Event('closed',{msg='Local trade closed'});return {ok=true}end
 if not tradeState then return {ok=false,msg='Open a local trade first'}end
 if action=='ready'then
  local session=tradeState;session.youReady=kind==true;refreshTrade()
  if session.youReady and not session.themReady then
   queueBotReady(session,true)
  end
  return {ok=true}
 end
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
 if channel=='Gift'then return app:shopCall(action,a,b,c)end
 if channel=='Setting'then
  if action=='speed'then app:setPreviewSpeed(a)
  elseif action=='opt'and type(a)=='table'then
   state.opts=state.opts or{};state.opts[a[1]]=a[2]
   if a[1]=='skipSummon'then settings.previewSkip=a[2]end
   save(true)
  else return {ok=false,msg='This setting is outside the local preview'}end
  return {ok=true}
 end
 if channel=='Pet'then
  if action=='equip'then if not state.petBag[a]then return {ok=false,msg='Pet missing'}end;state.petId=a;updatePetView()
  elseif action=='unequip'then state.petId=nil;updatePetView()
  elseif action=='lock'then local item=state.petBag[a];if item then item.lk=b end
  elseif action=='shiny'then local item=state.petBag[a];if item and item.sh~=nil then item.sh=Pets.ShSet(item.sh,not Pets.ShOn(item.sh));updatePetView()end
  elseif action=='skin'then local ok,msg=Pets.SkinWear(state,a,b);if not ok then return {ok=false,msg=msg}end;updatePetView()
  elseif action=='skinoff'then Pets.SkinOff(state,a);updatePetView()
  elseif action=='skinvis'then Pets.SkinHide(state,a,b);updatePetView()
  elseif action=='fskin'then local ok,msg,used=Pets.FSkinWear(state,a,b);if not ok then return {ok=false,msg=msg}end;save(true);if app.updateUnitVisuals then app:updateUnitVisuals()end;refreshNative();return {ok=true,used=used}
  elseif action=='fskinoff'then Pets.FSkinOff(state,a);if app.updateUnitVisuals then app:updateUnitVisuals()end
  elseif action=='fuse'then
   local item,other=state.petBag[a],state.petBag[b]
   if not item or not other or item.k~=other.k or(item.st or 0)>=Pets.MaxStars then return {ok=false,msg='Choose a matching spare copy'}end
   item.st=(item.st or 0)+1;state.petBag[b]=nil;save(true);return {ok=true,stars=item.st}
  else return {ok=false,msg='Use Spawn in Catalog Pixel for local pet copies'}end
 elseif channel=='Gear'then
  if action=='equip'then
   if not state.owned[a]or not state.gear[c]then return {ok=false,msg='Choose a hero and a gear piece'}end
   if app.prepareReplacementGear and c:match('^CP_')then app.prepareReplacementGear(c,state.gear[c].t,Equip.Grade(state.gear[c]).id)end
   settings.teamGearPreset=false
   for hero,preset in pairs(settings.gearPresets or{})do if hero==a or table.find(preset.ids,c)then settings.gearPresets[hero]=nil end end
   for _,slots in pairs(state.equip)do for i,id in pairs(slots)do if id==c then slots[i]=''end end end
   state.equip[a]=state.equip[a]or{'',''};state.equip[a][math.clamp(tonumber(b)or 1,1,2)]=c
  elseif action=='unequip'then
   settings.teamGearPreset=false;if settings.gearPresets then settings.gearPresets[a]=nil end
   if state.equip[a]then state.equip[a][b]=''end
  elseif action=='lock'then if app:isGearProtected(a)and settings.lockReplacementGear and not b then return {ok=false,msg='Turn replacement gear lock OFF first'}end;if state.gear[a]then state.gear[a].lk=b end
  elseif action=='upgrade'then if state.gear[a]then state.gear[a].l=math.min(10,(state.gear[a].l or 0)+1)end
  else return {ok=false,msg='Use Catalog Pixel to spawn local gear'}end
 elseif channel=='Level'and action=='dupe'then
  if(state.dupes[a]or 0)<1 or(state.owned[a]or 0)>=5 then return {ok=false,msg='No usable spare copies'}end
  state.dupes[a]-=1;state.owned[a]=math.min(5,state.owned[a]+1);state.dupes[a]=math.min(state.dupes[a],math.max(0,5-state.owned[a]));save(true);refreshNative();return {ok=true,stars=state.owned[a]}
 elseif channel=='Evolve'then state.evo[action]=true
 elseif channel=='SetTeam'then state.team=copied(action)
 elseif channel=='TeamSlot'then state.teamSlot=action
 elseif channel=='TeamSave'then state.teams=state.teams or{};state.teams[action]=copied(a)
 elseif channel=='TeamView'then return {ok=true}
 else return {ok=false,msg='This action is outside the local catalog'}end
 save(true);task.defer(refreshNative);return {ok=true}
end
function app:inviteBot()
 self.pendingBotTradeRequest=nil
 assert(self.bot,'Spawn the local bot first')
 self.invitedId=self.bot.id
 native.Event('request',{fromId=self.bot.id,from=self.bot.name,time=30})
end
function app:offer(kind,id,theirs,n)
 if not tradeState then self:openTrade()end
 if not theirs then return tradeCall('add',kind,id,n)end
 local item=kind=='gear'and state.gear[id]or kind=='pet'and state.petBag[id]
 if item then item=copied(item);item.id=id;table.insert(tradeState.them[kind=='gear'and'gear'or'pets'],item);tradeState.youReady=false;refreshTrade()end
end
app.openNative=openNative;app.closeWindows=closeWindows;app.refreshNative=refreshNative;app.localCall=localCall;app.tradeState=function()return tradeState end
app.restorePets=restorePets;app.nativeHud=nativeHud;app.initNative=initNative

-- One local display model is shared by game shortcuts and the catalog.
local liveUI=require(clientModule('UI'))
local routes={
 InventoryUI={Open=function(key)return openNative('Item',key)end},
 PetsUI={Open=function(id,egg,tab)
  syncData();return initNative('PetsUI').Open(id,egg,tab)
 end,Equip=function(id)return initNative('PetsUI').Equip(id)end},
 Menus={OpenGear=function()return openNative('Gear')end,PickGear=function(...)initNative('Menus').PickGear(...)end},
 TeamUI={Open=function()return openNative('Units')end,OpenDetail=function(key,...)
  openNative('Units');return initNative('TeamUI').OpenDetail(key,...)
 end},
 ShopUI={Open=function(tab)return app:openShop(tab)end},
 MoreUI={OpenSettings=function(...)return initNative('MoreUI').OpenSettings(...)end},
 GiftUI={Open=function(gift)return app:openGift(gift.key)end},
 UI={OpenCosmetics=function(key)return openCosmetics(key)end}
}
function app:installRoutes()
 for name,entries in pairs(routes)do
  local live=require(clientModule(name))
  findContext(clientModule(name))
  for key,callback in pairs(entries)do
   local original=live[key]
   if type(hookfunction)=='function'and type(original)=='function'then
    local ok,previous=pcall(hookfunction,original,callback)
    if ok and type(previous)=='function'then
     self.capturedRoutes=self.capturedRoutes or{};self.capturedRoutes[name..'.'..key]=true
     table.insert(self.restoreCallbacks,function()hookfunction(original,previous)end)
    end
   end
   if not table.isfrozen(live)then
    live[key]=callback
    table.insert(self.restoreCallbacks,function()if live[key]==callback then live[key]=original end end)
   end
  end
 end
 local disconnect=require(clientModule('PlayerData')).Changed(function()
  if app.dead or app.rebasePending then return end
  app.rebasePending=true
  task.delay(.35,function()
   app.rebasePending=false;if app.dead then return end
   syncData();refreshNative()
  end)
 end)
 if type(disconnect)=='function'then table.insert(self.restoreCallbacks,disconnect)end
end
local cosmetics
local function buildCosmetics()
 if cosmetics then return cosmetics end
 initNative('LevelUI');initNative('BondUI');initNative('SkillUI');initNative('Menus');initNative('TeamUI')
 local source=decompile(clientModule('UI'))
 local fighterStart,_,exports=source:find('function ([%w_]+)%.FighterSkin%(')
 assert(fighterStart,'Native cosmetic entry point changed')
 local prefix=source:sub(1,fighterStart-1)
 local start=assert(prefix:match('()local u%d+ = nil;%s*local u%d+ = 0;%s*$'),'Native cosmetic state changed')
 local stop=assert(source:find('function '..exports..'.PassBought',fighterStart,true),'Native cosmetic boundary changed')
 local part=source:sub(start,stop-1)..'\nreturn '..exports
 local dataName=assert(part:match('Pets%.FSkinUnlocked%((u%d+)'),'Native cosmetic data changed')
 local hudName=assert(part:match('UIKit%.window%((u%d+), "Cosmetics"'),'Native cosmetic window changed')
 local teamName=assert(part:match('(u%d+)%.RefreshDetail%('),'Native cosmetic team changed')
 part=part:gsub(':%s*function([,%)])',': any%1')
 local module={RebuildCards=function()app:updateUnitVisuals()end}
 local scope=setmetatable({u1=module,u7=state,u3=nativeHud,Defs=Defs,Pets=Pets,UIKit=Kit,
  C=Kit.C,new=Kit.new,label=Kit.label,button=Kit.button,Assets=require(clientModule('Assets')),
  sprite=contextFor('TeamUI').sprite,toast=tell,Net=fakeNet,Audio=require(clientModule('Audio')),
  PlayerData={WaitForReplyData=function()end},TeamUI=app.modules.TeamUI},{__index=getfenv()})
 scope[exports]=module;scope[dataName]=state;scope[hudName]=nativeHud;scope[teamName]=app.modules.TeamUI
 local f,e=loadstring(part,'CatalogPixel.Native.Cosmetics');assert(f,e);setfenv(f,scope)
 cosmetics=f();return cosmetics
end
openCosmetics=function(key)syncData();buildCosmetics().OpenCosmetics(key)end
function app:setUnitSkin(key,on,selectedSkin)
 state.fskin=state.fskin or{};state.fskinUn=state.fskinUn or{}
 local skin=selectedSkin or(settings.skinChoices or{})[key]
 if skin then assert(Defs.FighterSkins[skin]and Defs.FighterSkins[skin].char==key,'Skin does not belong to this unit')end
 if not skin then for _,id in ipairs(Defs.FighterSkinKeys)do if Defs.FighterSkins[id].char==key then skin=id;break end end end
 assert(skin,'No native skin for this unit')
 settings.skinChoices=settings.skinChoices or{};settings.skinChoices[key]=skin
 if on then state.fskinUn[skin]=true;state.fskin[key]=skin else state.fskin[key]=nil end
 save(true);self:updateUnitVisuals();refreshNative();if cosmetics then cosmetics.RefreshCosmetics()end
 return skin
end
local Field=require(clientModule('Field'))
local originalSkins=setmetatable({},{__mode='k'})
local baseSetForm=Field.SetForm
local function override(view)
 local removed=settings.removed.fskin
 return view.side=='team'and((settings.patch.fskin or{})[view.key]~=nil or type(removed)=='table'and table.find(removed,view.key)~=nil)
end
local setForm=function(view,evo,...)
 if not app.dead and override(view)then
  if not originalSkins[view]then originalSkins[view]={skin=view.skin}end
  view.skin=Defs.SkinShown(state,view.key)
 end
 app.metrics.visualRebuilds+=1
 return baseSetForm(view,evo,...)
end
Field.SetForm=setForm
function app:updateUnitVisuals()
 for _,view in pairs(Field.views)do
  if view.root and view.root.Parent then
   if override(view)then
    local selectedSkin=Defs.SkinShown(state,view.key)
    local skinDef=type(selectedSkin)=='string'and Defs.FighterSkins[selectedSkin]
    if view.skin~=selectedSkin or skinDef and view.img~=skinDef.img then setForm(view,view.evo)end
   elseif originalSkins[view]then
    view.skin=originalSkins[view].skin;baseSetForm(view,view.evo);originalSkins[view]=nil
   end
  end
 end
end
table.insert(app.restoreCallbacks,function()
 if Field.SetForm==setForm then Field.SetForm=baseSetForm end
 for view,original in pairs(originalSkins)do if view.root and view.root.Parent then view.skin=original.skin;baseSetForm(view,view.evo)end end
end)
app:updateUnitVisuals()
function app:addPetSkin(key,n)return self:add('PetSkin',key,n)end
function app:wearPetSkin(key,id)
 id=id or state.petId;assert(id,'Equip or select a pet first')
 local result=localCall('Pet','skin',key,id);assert(result.ok,result.msg);return result
end
app.addCharm=app.addPetSkin;app.wearCharm=app.wearPetSkin
app.openCosmetics=openCosmetics

local RobloxPrompt=(function()
-- Presentation only. Reference components/theme versions are recorded in docs/DIAG.md.
local Input=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Gui=game:GetService("GuiService")
local iconFont=Font.new("rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json",Enum.FontWeight.Regular)
local RobloxPrompt={}
local function bezier(x,x1,y1,x2,y2)
    if x<=0 or x>=1 then return x end
    local function point(t,a,b)return 3*(1-t)*(1-t)*t*a+3*(1-t)*t*t*b+t*t*t end
    local low,high=0,1
    for _=1,18 do
        local t=(low+high)/2
        if point(t,x1,x2)<x then low=t else high=t end
    end
    return point((low+high)/2,y1,y2)
end
local function number(value)
    local formatted=string.format("%.0f",value)
    repeat
        local count
        formatted,count=formatted:gsub("^(%d+)(%d%d%d)","%1,%2")
        if count==0 then return formatted end
    until false
end
function RobloxPrompt.open(playerGui,data,completed,onBuy,onCancel)
    assert(type(data.productName)=="string" and type(data.resultText)=="string","Invalid prompt text")
    assert(type(onBuy)=="function" and type(onCancel)=="function","Missing prompt callbacks")
    for _,key in ipairs({"balance","price","cost"})do
        local n=data[key]
        assert(type(n)=="number" and n>=0 and n<=9007199254740991 and n%1==0,"Invalid prompt amount")
    end
    local q=data
    local self={}
    local age,closingAge,closingOffset,closingAlpha=0,nil,0,0
    local submitted,destroyed=false,false
    local connections={}
    local closeHeartbeat
    local discountParts={}
    local expanded=false
    local reducedMotion=Gui.ReducedMotionEnabled
    local previousSelection=Gui.SelectedObject
    local insufficient=not completed and q.balance<q.cost
    local height=completed and 236 or (insufficient and 386 or (q.plusOffer and 286 or (q.discountLabel and 286 or 264)))
    local gui=Instance.new("ScreenGui")
    gui.Name="CatalogPixelCheckout";gui.ResetOnSpawn=false
    gui:SetAttribute("Simulation",true)
    gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
    gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets
    local order=0
    for _,child in ipairs(playerGui:GetChildren())do
        if child:IsA("ScreenGui")then order=math.max(order,child.DisplayOrder)end
    end
    gui.DisplayOrder=order+1
    local shade=Instance.new("TextButton",gui)
    shade.Name="Shade";shade.Size=UDim2.fromScale(1,1);shade.BackgroundColor3=Color3.fromRGB(10,10,14)
    shade.BackgroundTransparency=1;shade.Text="";shade.AutoButtonColor=false;shade.Modal=true
    local panel=Instance.new("CanvasGroup",shade)
    panel.Name="Dialog";panel.AnchorPoint=Vector2.new(.5,.5);panel.Position=UDim2.fromScale(.5,.5)
    panel.Size=UDim2.fromOffset(456,height);panel.BackgroundColor3=Color3.fromRGB(25,26,31)
    panel.BorderSizePixel=0;panel.ZIndex=2;panel.Active=true
    local corner=Instance.new("UICorner",panel);corner.CornerRadius=UDim.new(0,16)
    local stroke=Instance.new("UIStroke",panel)
    stroke.Color=Color3.fromRGB(48,50,62);stroke.Transparency=0;stroke.Thickness=1
    local scale=Instance.new("UIScale",panel)
    local function fit()
        local camera=workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(800,600)
        scale.Scale=math.min(1,math.max(1,viewport.X-24)/456,math.max(1,viewport.Y-100)/height)
    end
    fit()
    local camera=workspace.CurrentCamera
    if camera then table.insert(connections,camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit))end
    local function label(name,text,x,y,w,h,size)
        local node=Instance.new("TextLabel",panel)
        node.Name=name;node.Text=text;node.Position=UDim2.fromOffset(x,y);node.Size=UDim2.fromOffset(w,h)
        node.BackgroundTransparency=1;node.TextColor3=Color3.fromRGB(213,215,221)
        node.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json");node.TextSize=size or 18
        node.TextXAlignment=Enum.TextXAlignment.Left;node.TextWrapped=true;node.ZIndex=3
        return node
    end
    local function button(name,text,x,y,w,h,callback)
        local node=Instance.new("TextButton",panel)
        node.Name=name;node.Text=text;node.Position=UDim2.fromOffset(x,y);node.Size=UDim2.fromOffset(w,h)
        node.BackgroundColor3=Color3.fromRGB(51,95,255);node.TextColor3=Color3.fromRGB(247,247,248)
        node.TextSize=18;node.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.Medium)
        node.BorderSizePixel=0;node.ZIndex=4
        Instance.new("UICorner",node).CornerRadius=UDim.new(0,8)
        table.insert(connections,node.Activated:Connect(callback))
        return node
    end
    local function bold(node)
        node.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.Bold)
        node.TextColor3=Color3.fromRGB(247,247,248)
        return node
    end
    local function symbol(name,glyph,x,y,size)
        local icon=label(name,glyph,x,y,size,size,size)
        icon.FontFace=iconFont;icon.TextWrapped=false;icon.AutoLocalize=false
        icon.TextXAlignment=Enum.TextXAlignment.Center
        return icon
    end
    local function robux(name,x,y,size)return symbol(name,"robux",x,y,size)end
    local title=bold(label("Title",completed and "Purchase completed" or (insufficient and "Buy Robux and item" or q.title or "Buy item"),20,insufficient and 14 or 16,300,28,24))
    title.TextColor3=Color3.fromRGB(213,215,221)
    local close=button("Close","",404,8,40,40,function()self:cancel()end)
    close.BackgroundTransparency=1;close.AutoButtonColor=false
    close.MouseEnter:Connect(function()close.BackgroundColor3=Color3.fromRGB(39,41,48);close.BackgroundTransparency=0 end)
    close.MouseLeave:Connect(function()close.BackgroundTransparency=1 end)
    local closeIcon=symbol("Icon","x",8,8,24)
    closeIcon.Parent=close;closeIcon.ZIndex=5
    if completed then
        symbol("Check","circle-check",204,64,48)
        local result=label("Result",q.resultText,20,124,416,32,18)
        result.TextXAlignment=Enum.TextXAlignment.Center
    else
        robux("BalanceIcon",308,16,28)
        local balance=bold(label("Balance",number(q.balance),304,14,94,28,18))
        balance.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.Medium)
        balance.TextXAlignment=Enum.TextXAlignment.Right
        local function alignBalance()
            panel.BalanceIcon.Position=UDim2.fromOffset(398-balance.TextBounds.X-24,14);panel.BalanceIcon.Size=UDim2.fromOffset(18,28);panel.BalanceIcon.TextSize=18
        end
        table.insert(connections,balance:GetPropertyChangedSignal("TextBounds"):Connect(alignBalance))
        alignBalance()
        local icon=Instance.new("ImageLabel",panel)
        icon.Name="Icon";icon.Image=q.icon;icon.BackgroundTransparency=1
        icon.Position=UDim2.fromOffset(20,58);icon.Size=UDim2.fromOffset(72,72);icon.ZIndex=3
        if q.iconRectOffset then icon.ImageRectOffset=Vector2.new(table.unpack(q.iconRectOffset))end
        if q.iconRectSize then icon.ImageRectSize=Vector2.new(table.unpack(q.iconRectSize))end
        bold(label("Product",q.productName,100,63,336,32,18))
        robux("PriceIcon",100,92,28);panel.PriceIcon.Size=UDim2.fromOffset(18,28);panel.PriceIcon.TextSize=18
        local amount=bold(label("Price",number(q.cost),123,92,160,28,18))
        if q.cost~=q.price then
            local old=label("OriginalPrice","<s>"..number(q.price).."</s>",123,92,140,28,15)
            local originalIcon=robux("OriginalPriceIcon",0,99,14);originalIcon.TextColor3=Color3.fromRGB(150,152,163)
            local function alignPrice()local x=123+amount.TextBounds.X+8;originalIcon.Position=UDim2.fromOffset(x,99);old.Position=UDim2.fromOffset(x+18,92)end
            table.insert(connections,amount:GetPropertyChangedSignal("TextBounds"):Connect(alignPrice))
            alignPrice()
            old.RichText=true;old.TextColor3=Color3.fromRGB(150,152,163)
        end
        if insufficient then
            local pack=q.robuxPack or {amount=500,original=400,priceText="$4.99"}
            local row=button("RobuxPackage","",24,148,408,58,function()end)
            row.BackgroundColor3=Color3.fromRGB(32,34,39);row.AutoButtonColor=false
            local border=Instance.new("UIStroke",row);border.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;border.Color=Color3.fromRGB(247,247,248);border.Thickness=1.5
            local currency=robux("PackageIcon",42,168,18);currency.ZIndex=5
            local count=bold(label("PackageAmount",number(pack.amount),66,148,120,58,20));count.ZIndex=5
            local old=bold(label("PackageOriginal",number(pack.original),0,148,100,58,18));old.TextColor3=Color3.fromRGB(188,190,200);old.ZIndex=5
            local oldIcon=robux("PackageOriginalIcon",0,168,18);oldIcon.TextColor3=old.TextColor3;oldIcon.ZIndex=5
            local strike=Instance.new("Frame",panel);strike.Name="PackageStrike";strike.BackgroundColor3=old.TextColor3;strike.BorderSizePixel=0;strike.ZIndex=6
            local function alignPackage()local x=66+count.TextBounds.X+10;oldIcon.Position=UDim2.fromOffset(x,168);old.Position=UDim2.fromOffset(x+20,148);strike.Position=UDim2.fromOffset(x,177);strike.Size=UDim2.fromOffset(20+old.TextBounds.X,1)end
            table.insert(connections,count:GetPropertyChangedSignal("TextBounds"):Connect(alignPackage));alignPackage()
            table.insert(connections,old:GetPropertyChangedSignal("TextBounds"):Connect(alignPackage))
            local money=bold(label("PackagePrice",pack.priceText,302,148,112,58,20));money.TextXAlignment=Enum.TextXAlignment.Right;money.ZIndex=5
        elseif q.discountLabel then
            local row=button("DiscountToggle","",20,146,416,46,function()self:toggleDiscount()end)
            row.BackgroundTransparency=1
            local outline=Instance.new("UIStroke",row);outline.Color=Color3.fromRGB(66,68,82);outline.Transparency=.35;outline.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
            symbol("DiscountIcon","roblox-plus",32,160,18)
            local saving=bold(label("Discount","Saving",62,146,48,46,15))
            robux("SavingsIcon",114,161,16)
            bold(label("SavingsAmount",number(q.price-q.cost).." with Plus",136,146,230,46,15))
            local arrow=symbol("DiscountArrow","chevron-small-down",384,157,24)
            for _,name in ipairs({"DiscountIcon","Discount","SavingsIcon","SavingsAmount","DiscountArrow"})do panel[name].ZIndex=5 end
            local function detail(name,text,value,y,strong)
                local node=label(name,text,36,y,200,26,15)
                if strong then bold(node)end
                node.Visible=false;table.insert(discountParts,node)
                local row=Instance.new("Frame",panel)
                row.Name=name.."Values";row.BackgroundTransparency=1;row.Position=UDim2.fromOffset(236,y);row.Size=UDim2.fromOffset(184,26);row.ZIndex=5
                row.Visible=false;table.insert(discountParts,row)
                local flow=Instance.new("UIListLayout",row)
                flow.FillDirection=Enum.FillDirection.Horizontal;flow.HorizontalAlignment=Enum.HorizontalAlignment.Right;flow.VerticalAlignment=Enum.VerticalAlignment.Center;flow.SortOrder=Enum.SortOrder.LayoutOrder;flow.Padding=UDim.new(0,4)
                local negative=value:sub(1,1)=="-"
                if negative then
                    local sign=label(name.."Sign","-",0,0,10,26,15);sign.Parent=row;sign.LayoutOrder=1
                    value=value:gsub("^%-%s*","")
                end
                local currency=Instance.new("ImageLabel",row)
                currency.Name=name.."Robux";currency.Image="rbxasset://textures/ui/common/robux@3x.png";currency.BackgroundTransparency=1;currency.Size=UDim2.fromOffset(16,16);currency.LayoutOrder=2;currency.ZIndex=6
                local amount=label(name.."Amount",value,0,0,0,26,15)
                amount.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",strong and Enum.FontWeight.Bold or Enum.FontWeight.Medium)
                amount.Parent=row;amount.AutomaticSize=Enum.AutomaticSize.X;amount.TextWrapped=false;amount.TextYAlignment=Enum.TextYAlignment.Center;amount.LayoutOrder=3;amount.ZIndex=6
            end
            detail("DiscountSubtotal","Subtotal",number(q.price),198)
            detail("DiscountSavings","Roblox Plus","- "..number(q.price-q.cost),232)
            detail("DiscountTotal","Total",number(q.cost),270,true)
        end
    end
    local primary=button(completed and "OK" or "Buy",completed and "Done" or "Buy",20,height-(completed and 60 or insufficient and 129 or q.discountLabel and 60 or q.plusOffer and 118 or 86),416,40,function()
        self:activate()
    end)
    if not completed then
        local caption=Instance.new("TextLabel",primary)
        caption.Name="Caption";caption.Text=primary.Text;primary.Text=""
        caption.Size=UDim2.fromScale(1,1);caption.BackgroundTransparency=1
        caption.FontFace=primary.FontFace;caption.TextSize=primary.TextSize
        caption.TextColor3=primary.TextColor3;caption.ZIndex=primary.ZIndex+1
        local delay=Instance.new("UIGradient",primary);delay.Name="InputDelay"
        delay.Transparency=NumberSequence.new(.5)
        gui:SetAttribute("BuyReady",false);gui:SetAttribute("BuyProgress",0)
    end
    primary.Interactable=false;primary.AutoButtonColor=false;primary.Selectable=false
    local function hover(node,enter,leave)
        node.AutoButtonColor=false
        table.insert(connections,node.MouseEnter:Connect(enter))
        table.insert(connections,node.MouseLeave:Connect(leave))
    end
    hover(primary,function()if primary.Interactable then primary.BackgroundColor3=Color3.fromRGB(66,108,255)end end,function()primary.BackgroundColor3=Color3.fromRGB(51,95,255)end)
    if panel:FindFirstChild("DiscountToggle")then
        local row=panel.DiscountToggle
        hover(row,function()row.BackgroundTransparency=0;row.BackgroundColor3=Color3.fromRGB(39,41,48)end,function()row.BackgroundTransparency=1 end)
    end
    local terms
    if not completed and(insufficient or not q.plusOffer and not q.discountLabel)then
        terms=label("Terms","Your payment method will be charged. Roblox <u>Terms of Use</u> apply.",20,height-39,416,24,13)
        terms.RichText=true;terms.TextColor3=Color3.fromRGB(188,190,200)
        terms.TextXAlignment=Enum.TextXAlignment.Center
    end
    if insufficient then
        local plus=button("UpsellPlus","",20,height-81,416,40,function()if q.onPlus then q.onPlus()end end)
        plus.BackgroundColor3=Color3.fromRGB(48,49,58);plus.AutoButtonColor=false
        local mark=symbol("UpsellPlusIcon","roblox-plus",174,height-69,18);mark.ZIndex=5
        local caption=label("UpsellPlusText","Get 10% off",200,height-81,150,40,18);caption.ZIndex=5
        hover(plus,function()plus.BackgroundColor3=Color3.fromRGB(61,62,72)end,function()plus.BackgroundColor3=Color3.fromRGB(48,49,58)end)
    elseif q.plusOffer and not completed then
        local plus=button("PlusOffer","",20,height-66,416,46,function()if q.onPlus then q.onPlus()end end)
        plus.BackgroundColor3=Color3.fromRGB(32,34,39);plus.BackgroundTransparency=1;plus.AutoButtonColor=false
        local outline=Instance.new("UIStroke",plus);outline.Color=Color3.fromRGB(66,68,82);outline.Transparency=.35;outline.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
        plus.MouseEnter:Connect(function()plus.BackgroundTransparency=0;plus.BackgroundColor3=Color3.fromRGB(39,41,48)end)
        plus.MouseLeave:Connect(function()plus.BackgroundTransparency=1 end)
        symbol("PlusIcon","roblox-plus",32,height-52,18)
        label("PlusText","Get 10% off with Roblox Plus",61,height-66,280,46,15)
        local subscribe=label("Subscribe","<u>Subscribe</u>",338,height-66,84,46,15);subscribe.RichText=true
        for _,name in ipairs({"PlusIcon","PlusText","Subscribe"})do panel[name].ZIndex=plus.ZIndex+1 end
    end
    table.insert(connections,Input.InputBegan:Connect(function(input)
        if input.KeyCode==Enum.KeyCode.Escape or input.KeyCode==Enum.KeyCode.ButtonB then self:cancel()end
    end))

    gui:SetAttribute("Phase",completed and "Completed" or "Confirm")
    gui:SetAttribute("Renderer","LocalRobloxPrompt")
    gui:SetAttribute("InsufficientBalance",insufficient)
    gui:SetAttribute("RobuxUpsell",insufficient)
    gui:SetAttribute("ReducedMotion",reducedMotion)
    self.gui=gui
    gui:SetAttribute("DiscountExpanded",false)
    function self:toggleDiscount()
        if completed or insufficient or not q.discountLabel or submitted or destroyed or closingAge~=nil then return false end
        expanded=not expanded;gui:SetAttribute("DiscountExpanded",expanded)
        height=expanded and 408 or 286
        panel.Size=UDim2.fromOffset(456,height)
        primary.Position=UDim2.fromOffset(20,height-60)
        panel.DiscountToggle.Size=UDim2.fromOffset(416,expanded and 168 or 46)
        panel.DiscountArrow.Text=expanded and "chevron-small-up"or "chevron-small-down"
        for _,node in ipairs(discountParts)do node.Visible=expanded end
        fit()
        return true
    end
    local function destroy(external)
        if destroyed then return end
        destroyed=true
        if closeHeartbeat then closeHeartbeat:Disconnect();closeHeartbeat=nil end
        for _,connection in ipairs(connections)do connection:Disconnect()end
        table.clear(connections)
        if Gui.SelectedObject and Gui.SelectedObject:IsDescendantOf(gui)then
            Gui.SelectedObject=previousSelection and previousSelection.Parent and previousSelection or nil
        end
        if not external then gui:Destroy()end
    end
    table.insert(connections,gui.Destroying:Connect(function()destroy(true)end))
    function self:ready()
        return not destroyed and closingAge==nil
            and age+1e-8>=(completed and .3 or 2.8)
    end
    function self:activate()
        if submitted or not self:ready()then return false end
        submitted=true
        primary.Interactable=false
        if completed then onCancel()else
            local accepted=onBuy()
            if accepted==false then submitted=false;primary.Interactable=true;return false end
        end
        return true
    end
    function self:cancel()
        if destroyed or closingAge~=nil or submitted then return false end
        submitted=true;onCancel();return true
    end
    function self:step(dt)
        if destroyed or type(dt)~="number" or dt<0 or dt~=dt or dt==math.huge then return end
        if closingAge~=nil then
            closingAge+=dt
            local p=bezier(math.clamp(closingAge/.1,0,1),.8,0,.4,1)
            local offset=closingOffset+(32-closingOffset)*p
            panel.Position=UDim2.new(.5,0,.5,offset)
            panel.GroupTransparency=closingAlpha+(1-closingAlpha)*p
            shade.BackgroundTransparency=.25+.75*math.clamp(closingAge/.1,0,1)
            if closingAge>=.1 then destroy()end
            return
        end
        local previousAge=age
        age=math.min(age+dt,completed and .3 or 2.8)
        if age==previousAge and age>0 then return end
        local p=reducedMotion and 1 or bezier(math.clamp(age/.3,0,1),.2,0,0,1)
        panel.Position=UDim2.new(.5,0,.5,32*(1-p))
        panel.GroupTransparency=1-p
        shade.BackgroundTransparency=reducedMotion and .25 or 1-.75*math.clamp(age/.1,0,1)
        local ready=self:ready()and not submitted
        primary.Interactable=ready;primary.AutoButtonColor=false;primary.Selectable=ready
        if not completed then
            local fraction=math.clamp((age-.3)/2.5,0,1)
            local progress=ready and 1 or fraction*fraction
            gui:SetAttribute("BuyProgress",progress);gui:SetAttribute("BuyReady",ready)
            primary.InputDelay.Transparency=progress>=1 and NumberSequence.new(0)or NumberSequence.new({
                NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(math.max(0,progress-.0001),0),
                NumberSequenceKeypoint.new(math.min(1,progress+.0001),.5),NumberSequenceKeypoint.new(1,.5)})
        end
        if ready and Input.PreferredInput==Enum.PreferredInput.Gamepad and Gui.SelectedObject==nil then
            Gui.SelectedObject=primary
        end
    end
    function self:close(animated)
        if destroyed then return end
        if not animated or reducedMotion then destroy();return end
        if closingAge~=nil then return end
        gui.Name=gui.Name.."Closing";gui:SetAttribute("Phase","Closing")
        closingAge=0;closingOffset=panel.Position.Y.Offset;closingAlpha=panel.GroupTransparency
        primary.Interactable=false;close.Interactable=false
        if Run:IsRunning() and Run:IsClient()then closeHeartbeat=Run.Heartbeat:Connect(function(dt)self:step(dt)end)end
    end
    -- The modal backdrop blocks input; only X, Escape/B and the explicit buttons act.
    self:step(0)
    gui.Parent=playerGui
    return self
end
return RobloxPrompt

end)()

shopDefs=table.clone(Defs)
shopDefs.GiftByKey=table.clone(Defs.GiftByKey)
shopDefs.GiftById=table.clone(Defs.GiftById)
shopDefs.GiftOf=table.clone(Defs.GiftOf)
shopDefs.BundleByKey=table.clone(Defs.BundleByKey)
local products,productById={},{ }
local market=game:GetService('MarketplaceService')
local function product(kind,key,def)
 local row={kind=kind,key=key,def=def,name=def.name or(tostring(def.gems)..' Paid Gems'),id=def.id,price=def.robux or 0}
 if row.id==0 then return end
 local gift=Defs.GiftOf[key]
 if not gift then
  local bundle=kind=='Gem'and'CP_GEMS_'..def.id or key
  if kind=='Gem'then shopDefs.BundleByKey[bundle]={name=row.name,art='i_diamond',id=def.id,skinOnly=true}end
  gift={key='CP_GIFT_'..kind..'_'..key,bundle=bundle,id=def.id,robux=def.robux}
 end
 row.gift=gift
 shopDefs.GiftByKey[gift.key]=gift;shopDefs.GiftById[gift.id]=gift;shopDefs.GiftOf[key]=gift
 table.insert(products,row);productById[row.id]=row;productById[gift.id]=row
end
for _,d in ipairs(Defs.GemPacks)do product('Gem',tostring(d.id),d)end
for _,d in ipairs(Defs.GamePasses)do product('Pass',d.key,d)end
for _,d in ipairs(Defs.Bundles)do product('Bundle',d.key,d)end
shopDefs.GiftOnSale=function(gift)return gift~=nil and productById[gift.id]~=nil end
shopDefs.GiftName=function(gift)
 local row=gift and productById[gift.id]
 return row and string.upper(row.name)or Defs.GiftName(gift)
end
local infoCache=env.CatalogPixelShopInfo or{};env.CatalogPixelShopInfo=infoCache
local function infoOf(id)
 local row=productById[id]
 local fallback={Name=row and row.name or'Item',PriceInRobux=row and row.price or 0,IconImageAssetId=0}
 return infoCache[id]or fallback
end
local function connectTracked(signal)
 return {Connect=function(_,fn)local c=signal:Connect(fn);table.insert(app.connections,c);return c end}
end
local finished=Instance.new('BindableEvent');table.insert(app.restoreCallbacks,function()finished:Destroy()end)
local fakeMarket={PromptProductPurchaseFinished=connectTracked(finished.Event)}
function fakeMarket:GetProductInfo(id)return infoOf(id)end
function fakeMarket:GetProductInfoAsync(id)return infoOf(id)end
function fakeMarket:PromptGamePassPurchase(_,id)return app:purchase(id)end
function fakeMarket:PromptProductPurchase(_,id)return app:purchase(id)end
local botAdded,botRemoved=Instance.new('BindableEvent'),Instance.new('BindableEvent')
table.insert(app.restoreCallbacks,function()botAdded:Destroy();botRemoved:Destroy()end)
local function membershipSignal(real,localEvent)
 return {Connect=function(_,fn)
  local a=real:Connect(fn);local b=localEvent.Event:Connect(fn)
  table.insert(app.connections,a);table.insert(app.connections,b)
  return {Disconnect=function()a:Disconnect();b:Disconnect()end}
 end}
end
local shopPlayers=setmetatable({
 PlayerAdded=membershipSignal(P.PlayerAdded,botAdded),PlayerRemoving=membershipSignal(P.PlayerRemoving,botRemoved),
 GetPlayers=function()
  local list=P:GetPlayers()
  for _,bot in ipairs(app.activeBots and app:activeBots()or{})do table.insert(list,bot.player)end
  return list
 end
},{__index=function(_,key)local value=P[key];if type(value)=='function'then return function(_,...)return value(P,...)end end;return value end})
shopServices={MarketplaceService=fakeMarket,Players=shopPlayers}
local botAvatarNodes=setmetatable({},{__mode='k'})
local avatarCache=env.CatalogPixelAvatars or{};env.CatalogPixelAvatars=avatarCache
local function botAvatarImage(bot)
 return bot.avatarImage or(bot.avatarId and'rbxthumb://type=AvatarHeadShot&id='..bot.avatarId..'&w=150&h=150')or'rbxasset://textures/ui/GuiImagePlaceholder.png'
end
local function paintBotAvatar(node)
 local bot=node.Parent and app:botById(tonumber(node.Parent.Name:match('GiftRow_(-%d+)')))
 if not bot or not node.Parent then return end
 local image=botAvatarImage(bot)
 if node.Image~=image then node.Image=image end
end
local function watchBotAvatar(node)
 if not(node:IsA('ImageLabel')and node.Name=='Avatar'and node.Parent and node.Parent.Name:match('^GiftRow_%-%d+$'))then return end
 for previous,c in pairs(botAvatarNodes)do if not previous.Parent then c:Disconnect();botAvatarNodes[previous]=nil end end
 if not botAvatarNodes[node]then
  botAvatarNodes[node]=node:GetPropertyChangedSignal('Image'):Connect(function()paintBotAvatar(node)end)
 end
 paintBotAvatar(node)
end
table.insert(app.connections,nativeHud.DescendantAdded:Connect(watchBotAvatar))
table.insert(app.restoreCallbacks,function()for _,c in pairs(botAvatarNodes)do c:Disconnect()end end)
function app:refreshGiftBot()
 local window=nativeHud:FindFirstChild('GiftWindow');if not window then return end
 for _,bot in ipairs(self:activeBots())do
  local row=window:FindFirstChild('GiftRow_'..bot.id,true);local avatar=row and row:FindFirstChild('Avatar')
  if avatar then watchBotAvatar(avatar)end
 end
end
function app:resolveBotAvatar(bot)
 task.spawn(function()
  local ok,id=pcall(P.GetUserIdFromNameAsync,P,bot.name)
  if not ok or app.dead or not app:isBotActive(bot) then return end
  local cached=avatarCache[bot.name:lower()]
  if cached and cached.id==id then bot.avatarImage=cached.image end
  bot.avatarId=id;app:refreshGiftBot()
  for attempt=1,3 do
   local ready,image
   ok,image,ready=pcall(P.GetUserThumbnailAsync,P,id,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size150x150)
   if app.dead or not app:isBotActive(bot) then return end
   if ok and ready and type(image)=='string'and image~=''then bot.avatarImage=image;break end
   if attempt<3 then task.wait(.5)end
  end
  avatarCache[bot.name:lower()]={id=id,image=bot.avatarImage}
  app:refreshGiftBot()
  local image=botAvatarImage(bot)
  local loaded=pcall(function()game:GetService('ContentProvider'):PreloadAsync({image})end)
  if app.dead or not app:isBotActive(bot) then return end
  local notice=bot.notice
  if loaded and notice and notice==app.joinNotice and notice.Parent then
   local avatar=notice:FindFirstChild('Face_1',true)or notice:FindFirstChild('Avatar',true)
   if avatar then avatar.Image=image end
   notice.Visible=true;bot.noticeShown=true
   task.delay(6,function()if notice.Parent then notice:Destroy()end end)
  end
 end)
end
function app:giftRecipients()return shopPlayers:GetPlayers()end
function app:onBotChanged(old,new)
 if old then
  self.purchaseEpoch=(self.purchaseEpoch or 0)+1
  old.player.Parent=nil
  if self.pendingGift and self.pendingGift.target==old.id or self.checkoutGiftTarget==old.id then
   self.pendingGift=nil;self.giftEpoch=(self.giftEpoch or 0)+1;self.giftPhase='Cancelled'
   if self.checkout then self.checkout:close(false);self.checkout=nil;self.checkoutGiftTarget=nil end
  end
  botRemoved:Fire(old.player)
 end
 if new then botAdded:Fire(new.player)end
 task.defer(function()if not app.dead then app:refreshGiftBot()end end)
end
purchaseProxy=table.clone(require(clientModule('Purchase')))
purchaseProxy.Prompt=function(id)return app:purchase(id)~=nil end
purchaseProxy.RealProductId=function(id)return id end
for key,value in pairs(purchaseProxy)do
 if type(value)=='table'and value.Changed then
  purchaseProxy[key]=setmetatable({Changed=connectTracked(value.Changed)},{__index=function(_,field)
   local v=value[field];if type(v)=='function'then return function(_,...)return v(value,...)end end;return v
  end})
 end
end
function app:shopRows(filter)
 local list={}
 for _,row in ipairs(products)do if not filter or filter=='All'or row.kind==filter then table.insert(list,row)end end
 return list
end
function app:shopIcon(parent,row,size,position)
 local Assets=require(clientModule('Assets'))
 local art=row.def.art
 local icon
 if row.kind=='Gem'then icon=Kit.icon('pgem',parent,size,position,3)
 elseif art and Assets.Id(art)~=''then
  icon=make('ImageLabel',parent,{BackgroundTransparency=1,Image=Assets.Id(art),ScaleType=Enum.ScaleType.Fit,ResampleMode=Enum.ResamplerMode.Pixelated,Size=UDim2.fromOffset(size,size),Position=position,ZIndex=3})
 else icon=Kit.icon(row.def.icon or'h_bundle',parent,size,position,3)end
 icon.Name='ProductIcon';return icon
end
function app:shopBalance()
 return math.max(0,math.floor(tonumber(settings.shopBalance)or 51))
end
function app:applyShopBalance(value)
 local n=tonumber((tostring(value):gsub('[,%s]','')))
 assert(n and n==n and n>=0 and n<=9007199254740991,'Enter a valid Robux display amount')
 settings.shopBalance=math.floor(n);save(true)
 if self.checkout and self.checkout.gui.Parent and self.checkout.gui:GetAttribute('Phase')=='Confirm'then
  local dialog=self.checkout.gui.Shade.Dialog
  if dialog:FindFirstChild('Balance')then
   local formatted=tostring(settings.shopBalance)
   repeat local count;formatted,count=formatted:gsub('^(%d+)(%d%d%d)','%1,%2');if count==0 then break end until false
   dialog.Balance.Text=formatted
   if self.checkout.quote then
    local insufficient=settings.shopBalance<self.checkout.quote.cost
    if self.checkout.gui:GetAttribute('InsufficientBalance')~=insufficient and self.checkout.requote then return self.checkout.requote()and settings.shopBalance end
    dialog.Title.Text=insufficient and'Buy Robux and item'or'Buy item'
    dialog.Buy.Caption.Text='Buy';self.checkout.gui:SetAttribute('InsufficientBalance',insufficient)
   end
  end
 end
 tell('Robux display applied');return settings.shopBalance
end
function app:resetShopBalance()
 return self:applyShopBalance(0)
end
function app:setShopPlus(on)
 settings.shopPlus=on==true;save(true);return settings.shopPlus
end
function app:shopQuote(price)
 local full=math.max(0,math.floor(tonumber(price)or 0))
 local cost=settings.shopPlus and math.ceil(full*.9)or full
 return {price=full,cost=cost,savings=full-cost,plus=settings.shopPlus==true}
end
local function initShop()
 local shop=initNative('ShopUI');app.initialized.GiftUI=true
 return shop
end
function app:openShop(tab)
 syncData();closeWindows();return initShop().Open(tab or'gems')
end
function app:openGift(key)
 initShop()
 local gift=type(key)=='table'and key or shopDefs.GiftByKey[key]
 assert(gift,'Shop gift missing');self.pendingGift=nil;self.giftEpoch=(self.giftEpoch or 0)+1;self.giftPhase='Select';self.lastBanner=nil
 local result=loadNative('GiftUI').Open(gift);self:refreshGiftBot();return result
end
function app:shopCall(action,key,target)
 local gift=shopDefs.GiftByKey[key]
 if not gift then return {ok=false,msg='Unknown gift'}end
 initShop()
 local recipient
 for _,p in ipairs(shopPlayers:GetPlayers())do if p.UserId==target then recipient=p;break end end
 if action=='pick'or action=='send'then
  if not recipient then return {ok=false,msg='This player is no longer in the server'}end
  local window=nativeHud:FindFirstChild('GiftWindow')
  local visible=window and window.Visible
  local epoch=self.giftEpoch
  local status=window and window:FindFirstChild('GiftStatus',true)
  self.giftPhase='Checking'
  if status then status.Text='CHECKING '..string.upper(recipient.DisplayName)..'...';status.TextColor3=Kit.C.gold end
  local started=os.clock()
  if not infoCache[gift.id]then
   local ok,info=pcall(market.GetProductInfo,market,gift.id,Enum.InfoType.Product)
   if ok and type(info)=='table'then infoCache[gift.id]=info end
  end
  if visible then task.wait(math.max(0,.65-(os.clock()-started)))end
  if self.dead or epoch~=self.giftEpoch or visible and(not window.Parent or not window.Visible)then return {ok=false,msg='Gift closed'}end
  if recipient.Parent~=P then return {ok=false,msg='This player left the server'}end
  self.pendingGift={key=key,id=gift.id,target=target,name=recipient.DisplayName}
  if action=='send'then
   local voucher=Pets.VoucherOf(gift)
   local field=voucher and voucher.field
   if not field or(state[field]or 0)<1 then self.pendingGift=nil;return {ok=false,msg='No gift voucher available'}end
   state[field]-=1;save(true);self.pendingGift=nil;self.giftPhase='Sent';closeWindows();loadNative('GiftUI').Sent({key=key,name=recipient.DisplayName});refreshNative()
   return {ok=true,name=recipient.DisplayName}
  end
  self.giftPhase='Confirm'
  if status then status.Text='CONFIRM THE PURCHASE TO SEND IT TO '..string.upper(recipient.DisplayName)end
  return {ok=true,name=recipient.DisplayName}
 elseif action=='voucher'then self.pendingGift={key=key,id=gift.id,voucher=true};return {ok=true}end
 return {ok=false,msg='Use Buy or Gift in the local Shop'}
end
local function closePrompt()
 if app.checkout then app.checkout:close(false);app.checkout=nil end
 app.checkoutGiftTarget=nil
end
local function startPrompt(data,completed,onBuy,onCancel)
 closePrompt();app.checkout=RobloxPrompt.open(player.PlayerGui,data,completed,onBuy,onCancel)
 app.checkout.gui:SetAttribute('CatalogPixelLocalPreview',true)
 local clockConnection
 local owned=app.checkout
 clockConnection=game:GetService('RunService').Heartbeat:Connect(function(dt)
  if not owned.gui.Parent then clockConnection:Disconnect();return end
  owned:step(dt)
 end)
 table.insert(app.connections,clockConnection)
 return app.checkout
end
function app:purchase(id)
 local row=assert(productById[id],'Shop product missing')
 local gift=self.pendingGift and self.pendingGift.id==id and copied(self.pendingGift)or nil
 self.pendingGift=nil
 self.purchaseEpoch=(self.purchaseEpoch or 0)+1;local epoch=self.purchaseEpoch
 closePrompt()
 -- Resolve the chosen product before creating its icon; metadata never swaps artwork after display.
 if not infoCache[id]then
  local ok,current=pcall(market.GetProductInfo,market,id,row.kind=='Pass'and id==row.id and Enum.InfoType.GamePass or Enum.InfoType.Product)
  if ok and type(current)=='table'then infoCache[id]=current end
 end
 if self.dead or env.APLPreview~=self or self.purchaseEpoch~=epoch then return end
 local info=infoOf(id)
 local amount=tonumber(info.PriceInRobux)or row.price
 local quote=self:shopQuote(amount)
 local Assets=require(clientModule('Assets'))
 local nativePassIcon=row.kind=='Pass'and Assets.Id(row.def.art or'')or''
 local icon=nativePassIcon~=''and nativePassIcon or tonumber(info.IconImageAssetId)and info.IconImageAssetId>0 and'rbxassetid://'..info.IconImageAssetId or gift and Assets.Id(row.def.art or'')or''
 if icon==''then icon='rbxasset://textures/ui/GuiImagePlaceholder.png'end
 local data={productName=info.Name or row.name,resultText='You have successfully bought '..(info.Name or row.name)..'.',balance=self:shopBalance(),price=quote.price,cost=quote.cost,icon=icon,plusOffer=not quote.plus,discountLabel=quote.plus and'Saving with Plus'or nil}
 -- Package rows verified against the live Roblox prompt in this session (USD reference).
 local missing=quote.cost-data.balance
 for _,pack in ipairs({{amount=500,original=400,priceText='$4.99'},{amount=1000,original=800,priceText='$9.99'},{amount=2000,original=1700,priceText='$19.99'}})do
  if missing<=pack.amount then data.robuxPack=pack;break end
 end
 data.title='Buy item'
 data.onPlus=function()
  self:setShopPlus(true)
  self.pendingGift=gift
  self:purchase(id)
  if self.render then self.render()end
 end
 local function cancel()closePrompt();self.lastPurchaseCancelled=true;if gift then self.giftPhase='Cancelled'end end
 local function buy()
  if self:shopBalance()<data.cost then
   self.checkout.gui:SetAttribute('InsufficientBalance',true)
   return false
  end
  settings.shopBalance=math.max(0,self:shopBalance()-data.cost)
  settings.shopLog=settings.shopLog or{}
  table.insert(settings.shopLog,{product=row.key,gift=gift and gift.key,target=gift and gift.target,time=os.time()})
  if #settings.shopLog>50 then table.remove(settings.shopLog,1)end
  self.lastPurchase={id=id,key=row.key,gift=gift};save(true)
  if not gift and row.kind=='Pass'then self:setGamePass(row.key,true)end
  if not gift and row.kind=='Gem'then
   state.packs=state.packs or{}
   local key=tostring(row.id);local purchases=tonumber(state.packs[key])or 0
   local gained=row.def.gems*(purchases==0 and Defs.FirstPackBonus or 1)
   if Defs.ChristmasShop and Defs.ChristmasShop.PackAmount then
    gained=Defs.ChristmasShop.PackAmount(row.def.gems,purchases==0,purchaseProxy.FirstMultiplier(row.id),row.id,purchaseProxy.PackBonusPctNow())
   end
   state.packs[key]=purchases+1
   self:applyHUD('paidGems',(state.paidGems or 0)+gained)
   self.lastPurchase.gems=gained
  end
  if gift then self.giftPhase='Done'end
  local completed=false
  startPrompt(data,true,function()end,function()
   if completed then return end;completed=true;closePrompt()
   if gift then
    closeWindows()
    if gift.voucher then
     local voucher=Pets.VoucherOf(shopDefs.GiftByKey[gift.key]);if voucher then state[voucher.field]=(state[voucher.field]or 0)+1;save(true);refreshNative()end
     loadNative('GiftUI').Token({key=gift.key,voucher=true})
    else loadNative('GiftUI').Sent({key=gift.key,name=gift.name})end
    self.giftPhase='Sent'
   end
  end)
 end
 local prompt=startPrompt(data,false,buy,cancel)
 self.checkoutGiftTarget=gift and gift.target or nil
 prompt.quote=data
 prompt.requote=function()self.pendingGift=gift;return self:purchase(id)end
 return prompt
end
table.insert(app.restoreCallbacks,closePrompt)
app.products=products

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

local blue=Color3.fromRGB(119,78,246)
local bg=Color3.fromRGB(20,21,31)
local muted=Color3.fromRGB(157,157,181)
local surface=Color3.fromRGB(36,37,54)
local function round(n)
 make('UICorner',n,{CornerRadius=UDim.new(0,7)})
 make('UIStroke',n,{Color=Color3.fromRGB(101,78,170),Thickness=1})
end
local layout=settings.layout=='Mini'and'Mini'or'Full'
local panel=make('Frame',gui,{Name='Window',Active=true,BackgroundColor3=bg,Position=UDim2.fromScale(.03,.12)})
round(panel);app.panel=panel
local scale=make('UIScale',panel,{Scale=1})
local W,panelH
local function resize()
 local width=layout=='Mini'and 340 or 500;panelH=layout=='Mini'and 600 or 650;W=width-24
 panel.Size=UDim2.fromOffset(width,panelH)
 local view=workspace.CurrentCamera.ViewportSize
 local fit=math.min((view.Y-36)/panelH,(view.X-24)/width)
 scale.Scale=math.min(fit,math.min(1,fit)*(layout=='Mini'and(math.clamp(tonumber(settings.miniZoom)or 100,50,150)/100)or 1))
 local p=panel.Position
 panel.Position=UDim2.fromOffset(math.clamp(p.X.Scale*view.X+p.X.Offset,0,math.max(0,view.X-width*scale.Scale-12)),math.clamp(p.Y.Scale*view.Y+p.Y.Offset,0,math.max(0,view.Y-panelH*scale.Scale-12)))
end
resize()
local function text(parent,value,x,y,w,h,size)
 return make('TextLabel',parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,TextColor3=Color3.new(1,1,1),TextSize=size or 13,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true})
end
local function button(parent,value,x,y,w,h,callback,color)
 local b=make('TextButton',parent,{Text=value,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=color or surface,TextColor3=Color3.new(1,1,1),Font=Enum.Font.GothamBold,TextSize=12,AutoButtonColor=true})
 round(b);b.Activated:Connect(function()
  local ok,err=xpcall(callback,debug.traceback)
  if not ok then table.insert(app.errors,tostring(err));tell(err);warn('[Catalog Pixel] '..tostring(err))end
 end);return b
end
local function box(parent,value,x,y,w,h)
 local b=make('TextBox',parent,{Text=tostring(value),Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundColor3=surface,TextColor3=Color3.new(1,1,1),Font=Enum.Font.Gotham,TextSize=13,ClearTextOnFocus=false})
 round(b);return b
end
local function drag(handle,target,onTap)
 handle.Active=true
 local active,start,origin,moved
 table.insert(app.connections,handle.InputBegan:Connect(function(io)
  if io.UserInputType==Enum.UserInputType.MouseButton1 or io.UserInputType==Enum.UserInputType.Touch then
   active=io;start=Vector2.new(io.Position.X,io.Position.Y);origin=target.Position;moved=false
  end
 end))
 table.insert(app.connections,input.InputChanged:Connect(function(io)
  if not active then return end
  if io==active or(io.UserInputType==Enum.UserInputType.MouseMovement and active.UserInputType==Enum.UserInputType.MouseButton1)then
   local delta=Vector2.new(io.Position.X,io.Position.Y)-start
   if delta.Magnitude>6 then moved=true end
   if moved then
    local v=workspace.CurrentCamera.ViewportSize
    target.Position=UDim2.fromOffset(math.clamp(origin.X.Scale*v.X+origin.X.Offset+delta.X,0,math.max(0,v.X-target.AbsoluteSize.X)),math.clamp(origin.Y.Scale*v.Y+origin.Y.Offset+delta.Y,0,math.max(0,v.Y-target.AbsoluteSize.Y)))
   end
  end
 end))
 table.insert(app.connections,input.InputEnded:Connect(function(io)
  if active and(io==active or io.UserInputType==Enum.UserInputType.MouseButton1 and active.UserInputType==Enum.UserInputType.MouseButton1)then
   active=nil;if not moved and onTap then onTap()end
  end
 end))
end
local header=make('TextButton',panel,{Name='DragHeader',Text='',BackgroundTransparency=1,Size=UDim2.new(1,-156,0,50)})
local title=text(header,'Catalog Pixel',12,7,170,22,14)
local subtitle=text(header,'v'..app.version,12,30,130,14,10);subtitle.TextColor3=muted
drag(header,panel)
local logo=make('TextButton',gui,{Name='FloatingLogo',Text='CP',Font=Enum.Font.GothamBold,TextSize=18,TextColor3=Color3.new(1,1,1),BackgroundColor3=blue,Size=UDim2.fromOffset(42,42),Position=UDim2.fromScale(.01,.58)})
round(logo);app.logo=logo
local function toggle()panel.Visible=not panel.Visible end
drag(logo,logo,toggle)
table.insert(app.connections,input.InputBegan:Connect(function(io)if io.KeyCode==Enum.KeyCode.P and not input:GetFocusedTextBox()then toggle()end end))
local page=make('Frame',panel,{Name='Page',Position=UDim2.fromOffset(12,100),BackgroundTransparency=1})
status=text(panel,'Ready',12,0,W,18,10);status.TextColor3=muted
local selected,category='','Units'
local subtype='Pet'
local rarity,query=0,''
local render
local scrolls={}
local tabs={}
local tabNames={'Units','Items','Dupe','Shop','Trade','More'}
local catalogPages={}
local function rememberScroll()
 local list=page:FindFirstChild('Catalog');if list then scrolls[app.renderedKey or(category..':'..subtype)]=list.CanvasPosition end
 local detail=page:FindFirstChild('Selection');if detail then local key=detail:GetAttribute('CatalogPixelScrollKey');if key then scrolls[key]=detail.CanvasPosition end end
end
local modeButton
function app:setLayout(value)
 rememberScroll();layout=value=='Mini'and'Mini'or'Full';settings.layout=layout;save(true);resize()
 self.layout=layout
 if self.refreshZoom then self.refreshZoom()end
 page.Size=UDim2.fromOffset(W,panelH-130);status.Position=UDim2.fromOffset(12,panelH-24);status.Size=UDim2.fromOffset(W,18)
 modeButton.Text=layout=='Mini'and'Full'or'Mini'
 for i,b in ipairs(tabs)do b.Position=UDim2.fromOffset(12+(i-1)*(W+5)/#tabNames,60);b.Size=UDim2.fromOffset((W-5*(#tabNames-1))/#tabNames,30)end
 if render then render()end
end
modeButton=button(panel,'Mini',0,10,48,32,function()app:setLayout(layout=='Mini'and'Full'or'Mini')end)
modeButton.Position=UDim2.new(1,-150,0,10)
local hide=button(panel,'P',0,10,40,32,toggle);hide.Position=UDim2.new(1,-96,0,10)
local exit=button(panel,'X',0,10,36,32,function()app:close()end,Color3.fromRGB(164,47,72));exit.Position=UDim2.new(1,-48,0,10)
;(function()
 local row=make('Frame',panel,{Name='MiniZoom',Position=UDim2.fromOffset(94,29),Size=UDim2.fromOffset(90,22),BackgroundTransparency=1})
 local percent
 function app:refreshZoom()row.Visible=layout=='Mini';if percent then percent.Text=tostring(settings.miniZoom or 100)..'%'end end
 function app:setMiniZoom(value)
  settings.miniZoom=math.clamp(math.floor((tonumber(value)or 100)/10+.5)*10,50,150);save(true);resize();self:refreshZoom();return settings.miniZoom
 end
 button(row,'−',0,0,23,22,function()app:setMiniZoom((settings.miniZoom or 100)-10)end).Name='ZoomOut'
 percent=button(row,'100%',25,0,40,22,function()app:setMiniZoom(100)end);percent.Name='ZoomReset'
 button(row,'+',67,0,23,22,function()app:setMiniZoom((settings.miniZoom or 100)+10)end).Name='ZoomIn'
 app:refreshZoom()
end)()
table.insert(app.connections,workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'):Connect(resize))
local function rarityName(n,kind)
 local info=kind=='Gear'and realMeta.GearRarities[n]or kind=='Pet'and Pets.Rarities[n]or(kind=='PetSkin'or kind=='Charm')and Pets.SkinRarity[n]or(n==6 and Defs.DivineRarity or n==5 and Defs.SecretRarity or Defs.Rarities[n])
 return type(info)=='table'and info.name or tostring(n)
end
local function rows(kindOverride)
 local kind=kindOverride or(category=='Units'and'Units'or subtype)
 local defs=kind=='Units'and Defs.Chars or kind=='Gear'and Equip.Defs or kind=='Pet'and Pets.Defs or(kind=='PetSkin'or kind=='Charm')and Pets.Skins or kind=='UnitSkin'and Defs.FighterSkins or itemDefinitions
 local list={}
 for key,def in pairs(defs)do if type(def)=='table'and type(key)=='string'then
  local name=def.name or key
  local r=kind=='Units'and(def.born and(def.divine and 6 or 5)or def.rarity)or def.rarity or def.r or 0
  local separate=kind=='Item'and(key:match('^psk_')or key:match('^fsk_'))
  if not separate and(rarity==0 or kind~='Units'or r==rarity)and(name..' '..key):lower():find(query:lower(),1,true)then table.insert(list,{key=key,name=name,rarity=r,def=def})end
 end end
 table.sort(list,function(a,b)if a.rarity~=b.rarity then return a.rarity>b.rarity end;return a.name<b.name end)
 return list
end
local function catalogIcon(parent,kind,key,size,position)
 if kind=='Charm'or kind=='PetSkin'then key=key:gsub('^psk_','')elseif kind=='UnitSkin'then key=key:gsub('^fsk_','')end
 local holder=make('Frame',parent,{Name='CatalogIcon',BackgroundTransparency=1,Size=UDim2.fromOffset(size,size),Position=position})
 if kind=='Units'then
  ctx.sprite(holder,key,Defs.Chars[key].born==true,{skin=Defs.SkinShown(state,key)or false,Size=UDim2.fromScale(1,1)})
 elseif kind=='Gear'then Kit.gearCell(holder,{t=key,r=Equip.Defs[key].r,l=0,s=Equip.Perfect(key)},{size=size,ZIndex=3})
 elseif kind=='Pet'then
  local cell=initNative('PetsUI').Cell(holder,{k=key,s=Pets.CleanRoll(key,{}),st=0},{size=size,ZIndex=3})
  local grade=cell:FindFirstChild('Grade');if grade then grade:Destroy()end
 elseif kind=='PetSkin'or kind=='Charm'then
  local icon=make('ImageLabel',holder,{Name='CharmIcon',BackgroundTransparency=1,Size=UDim2.fromScale(1,1)})
  assert(loadNative('CharmArt').Icon(icon,key,false),'Charm icon missing: '..key)
 elseif kind=='UnitSkin'then
  local def=Defs.FighterSkins[key]
  ctx.sprite(holder,def.char,true,{skin=key,Size=UDim2.fromScale(1,1)})
 else
  local d=itemDefinitions[key]
  if not d and Defs.FighterSkins[key]then d=itemDefinitions['fsk_'..key]end
  local art=d and(d.art or{img=d.img,icon=d.icon})or{}
  if art.img then make('ImageLabel',holder,{BackgroundTransparency=1,Image=require(clientModule('Assets')).Id(art.img),ScaleType=Enum.ScaleType.Fit,ResampleMode=Enum.ResamplerMode.Pixelated,Size=UDim2.fromScale(1,1)})
  elseif art.char then ctx.sprite(holder,art.char,art.evo~=false,{skin=false,Size=UDim2.fromScale(1,1)})
  elseif art.crest then
   local draw=contextFor('InventoryUI').crestImage
   if draw then draw(holder,'crest_token',{Size=UDim2.fromScale(1,1)})
   else Kit.icon(art.icon or'i_bag',holder,size,UDim2.fromOffset(0,0),3)end
  else Kit.icon(art.icon or'i_bag',holder,size,UDim2.fromOffset(0,0),3)end
 end
 return holder
end
app.catalogIcon=catalogIcon
local quantityShortcuts={1,10,20,50,70,100}
local function selection(parent,row)
 local kind=category=='Units'and'Units'or subtype
 text(parent,row.name,8,3,W-24,24,13)
 local width=W-20;local y=32
 local function line(columns,height)
  local frame=make('Frame',parent,{Size=UDim2.fromOffset(width,height),Position=UDim2.fromOffset(8,y),BackgroundTransparency=1})
  y+=height+8
  return frame,(width-(columns-1)*8)/columns
 end
 local function edit(frame,label,key,x,w,maxValue)
  text(frame,label,x,0,w,16,10)
  local b=box(frame,opts[key],x,19,w,30)
  b.Name='Amount_'..key
  local function commit()opts[key]=math.clamp(math.floor(tonumber(b.Text)or 1),1,maxValue or 9999);b.Text=tostring(opts[key]);save(true)end
  b.FocusLost:Connect(commit);return commit,b
 end
 local function quick(frame,key,field,x,w,values)
  local buttons={}
  local gap=4;local bw=(w-gap*(#values-1))/#values
  local function highlight()
   local n=tonumber(field.Text)
   for value,b in pairs(buttons)do b.BackgroundColor3=n==value and blue or surface end
  end
  for i,value in ipairs(values)do
   local b=button(frame,tostring(value),x+(i-1)*(bw+gap),0,bw,26,function()
    opts[key]=value;field.Text=tostring(value);save(true);highlight()
   end)
   b.Name='Preset_'..key..'_'..value;b.TextSize=bw<36 and 10 or 12
   buttons[value]=b
  end
  field:GetPropertyChangedSignal('Text'):Connect(highlight);highlight()
 end
 local function cycle(frame,label,values,get,set,x,w)
  local b;b=button(frame,label..': '..tostring(get()),x,0,w,32,function()local i=table.find(values,get())or 0;set(values[i%#values+1]);save(true);b.Text=label..': '..tostring(get())end)
  return b
 end
 if kind=='Units'then
  local f=line(1,50);local bw=math.floor((width-8)*2/3);local hw=width-8-bw
  local bag,bagInput=edit(f,'Bag copies','bagAmount',0,bw);local spawn,heroInput=edit(f,'Heroes copies','spawnAmount',bw+8,hw)
  local shortcuts=line(1,26);quick(shortcuts,'bagAmount',bagInput,0,bw,quantityShortcuts);quick(shortcuts,'spawnAmount',heroInput,bw+8,hw,{1,5})
  local l,lw=line(2,50);local level=edit(l,'Level (1–80)','unitLevel',0,lw,80)
  for _,id in ipairs(Defs.FighterSkinKeys)do if Defs.FighterSkins[id].char==row.key then
   button(l,Defs.FighterSkinOn(state,row.key)and'Skin: ON'or'Skin: OFF',lw+8,19,lw,30,function()app:setUnitSkin(row.key,not Defs.FighterSkinOn(state,row.key));render()end);break
  end end
  for _,id in ipairs(Defs.FighterSkinKeys)do if Defs.FighterSkins[id].char==row.key then
   local skin,skinWidth=line(1,30)
   button(skin,Defs.FighterSkins[id].name,0,0,skinWidth,30,function()app:setUnitSkin(row.key,true,id);render()end,state.fskin[row.key]==id and blue or surface).Name='SelectSkin_'..id
  end end
  local a,aw=line(2,36)
  local add=button(a,'Add to Bag',0,0,aw,36,function()bag();app:addUnitCopies(row.key,opts.bagAmount);refreshNative()end,blue)
  if not Pets.UnitStacks[row.key]then add.Text='No Bag item';add.Interactable=false end
  button(a,'Spawn Heroes',aw+8,0,aw,36,function()spawn();level();app:spawnUnit(row.key,opts.spawnAmount,opts.unitLevel);refreshNative()end,blue)
  local o,ow=line(2,34);button(o,'Open Bag',0,0,ow,34,function()openNative('Item')end);button(o,'Open Heroes',ow+8,0,ow,34,function()openNative('Units')end)
 elseif kind=='Pet'then
  if opts.quality=='X'then opts.quality='S'end
  local f,w=line(2,50);local commit,quantity=edit(f,'Quantity','amount',0,w)
  cycle(f,'Roll',{'S','A','B','C','D'},function()return opts.quality end,function(v)opts.quality=v end,w+8,w).Position=UDim2.fromOffset(w+8,19)
  local shortcuts,sw=line(1,26);quick(shortcuts,'amount',quantity,0,sw,quantityShortcuts)
  local s,sw=line(2,32);cycle(s,'Stars',{0,1,2,3,4,5},function()return opts.stars end,function(v)opts.stars=v end,0,sw)
  if row.def.shinyForms or not row.def.canShiny then
   cycle(s,'Shiny',{'OFF','ON'},function()return opts.shiny and'ON'or'OFF'end,function(v)opts.shiny=v=='ON'end,sw+8,sw)
  else
   opts.petColors=opts.petColors or{};opts.petColors[row.key]=opts.petColors[row.key]or'Random'
   cycle(s,'Color',{'Random','Normal','Shiny'},function()return opts.petColors[row.key]end,function(v)opts.petColors[row.key]=v end,sw+8,sw).Name='PetColorMode'
   local previews,previewWidth=line(2,42)
   for index,mode in ipairs({'Normal','Shiny'})do
    local art=make('ImageButton',previews,{Name='PetColor_'..mode,Image=require(clientModule('Assets')).Id(Pets.Art(row.key,mode=='Shiny')),BackgroundTransparency=1,ScaleType=Enum.ScaleType.Fit,Position=UDim2.fromOffset((index-1)*(previewWidth+8),0),Size=UDim2.fromOffset(previewWidth,42)})
    art.Activated:Connect(function()opts.petColors[row.key]=mode;save(true);render()end)
   end
  end
  if row.def.shinyForms then
   local f,fw=line(1,36);local forms={'Random'};for i=1,row.def.shinyForms do table.insert(forms,i)end
   cycle(f,'Color',forms,function()return opts.form end,function(v)opts.form=v end,0,math.floor(fw*.4))
   for i=1,row.def.shinyForms do
    local b=make('ImageButton',f,{Name='Form'..i,Image=require(clientModule('Assets')).Id(Pets.Art(row.key,i)),BackgroundTransparency=1,ScaleType=Enum.ScaleType.Fit,Position=UDim2.new(.42,((i-1)*fw*.14),0,0),Size=UDim2.fromOffset(fw*.13,36)})
    b.Activated:Connect(function()opts.form=i;save(true);render()end)
   end
  end
  local a,aw=line(2,34);button(a,'Spawn Pets',0,0,aw,34,function()commit();app:add('Pet',row.key);refreshNative()end,blue);button(a,'Open Pets',aw+8,0,aw,34,function()openNative('Pet')end)
  local t,tw=line(1,32);button(t,'Spawn random pets',0,0,tw,32,function()commit();app:batch(function()for i=1,opts.amount do app:add('Pet',Pets.Keys[math.random(#Pets.Keys)],1);if i%50==0 then task.wait()end end end);refreshNative()end)
 elseif kind=='PetSkin'or kind=='Charm'then
  local f,w=line(1,50);local commit,quantity=edit(f,'Quantity','amount',0,w)
  local shortcuts,sw=line(1,26);quick(shortcuts,'amount',quantity,0,sw,quantityShortcuts)
  local a,aw=line(2,36);button(a,'Add Charm',0,0,aw,36,function()commit();app:addCharm(row.key,opts.amount);refreshNative()end,blue)
  button(a,'Equip Charm',aw+8,0,aw,36,function()app:wearCharm(row.key);refreshNative()end,blue)
  local o,ow=line(1,34);button(o,'Open Charms',0,0,ow,34,function()openNative('Charm')end)
  local n,nw=line(1,34);text(n,'Equip replaces the charm on the selected pet.',0,0,nw,34,11)
 elseif kind=='UnitSkin'then
  local f,w=line(1,50);local commit,quantity=edit(f,'Quantity','amount',0,w)
  local shortcuts,sw=line(1,26);quick(shortcuts,'amount',quantity,0,sw,quantityShortcuts)
  local a,aw=line(2,36)
  button(a,'Add Skin',0,0,aw,36,function()commit();app:add('UnitSkin',row.key,opts.amount);refreshNative()end,blue)
  button(a,'Equip Skin',aw+8,0,aw,36,function()
   local result=app.localCall('Pet','fskin',row.key,row.def.char);assert(result.ok,result.msg);refreshNative()
  end,blue)
  local o,ow=line(1,34);button(o,'Open Cosmetics',0,0,ow,34,function()openCosmetics(row.def.char)end)
 elseif kind=='Gear'then
  app.gearTool=app.gearTool or'Spawn'
  local mode,mw=line(4,30)
  for index,entry in ipairs({{'Spawn','Add'},{'Equip','Equip'},{'Storage','Storage'},{'Clear','Clear'}})do
   button(mode,entry[2],(index-1)*(mw+8),0,mw,30,function()app.gearTool=entry[1];parent.CanvasPosition=Vector2.zero;render()end,app.gearTool==entry[1]and blue or surface).Name='GearMode_'..entry[1]
  end
  if app.gearTool=='Spawn'then
  local f,w=line(1,50);local commit,quantity=edit(f,'Quantity','amount',0,w)
  local shortcuts,sw=line(1,26);quick(shortcuts,'amount',quantity,0,sw,quantityShortcuts)
  local q,qw=line(2,32);cycle(q,'Spawn grade',{'X','S','A','B','C','D'},function()return opts.quality end,function(v)opts.quality=v end,0,qw).Name='SpawnGearGrade'
  cycle(q,'Level',{'Base','+10'},function()return opts.gearLevel==10 and'+10'or'Base'end,function(v)opts.gearLevel=v=='+10'and 10 or 0 end,qw+8,qw).Name='SpawnGearLevel'
  local a,aw=line(2,36);button(a,'Add to Bag',0,0,aw,36,function()commit();app:add('Gear',row.key);refreshNative()end,blue).Name='AddGearToBag';button(a,'Open Bag',aw+8,0,aw,36,function()openNative('Gear')end)
  elseif app.gearTool=='Equip'then
  local show,showWidth=line(1,32)
  local display;display=button(show,settings.showTeamGearCards and'Hero Gear icons: ON'or'Hero Gear icons: OFF',0,0,showWidth,32,function()
   app:setGearCards(not settings.showTeamGearCards)
   display.Text=settings.showTeamGearCards and'Hero Gear icons: ON'or'Hero Gear icons: OFF';display.BackgroundColor3=settings.showTeamGearCards and blue or surface
  end,settings.showTeamGearCards and blue or surface);display.Name='GearCardsToggle'
  local statRow,statWidth=line(2,32)
  button(statRow,settings.gearStatPreview and'Gear stats: ON'or'Gear stats: OFF',0,0,statWidth,32,function()app:setGearStatPreview(not settings.gearStatPreview);render()end,settings.gearStatPreview and blue or surface).Name='GearStatsToggle'
  button(statRow,settings.unitStatPreview and'Unit stats: ON'or'Unit stats: OFF',statWidth+8,0,statWidth,32,function()app:setUnitStatPreview(not settings.unitStatPreview);render()end,settings.unitStatPreview and blue or surface).Name='UnitStatsToggle'
  local hint,hintWidth=line(1,24);text(hint,'Unit: level / +5 · Gear: extra bonuses · Local display',0,0,hintWidth,24,10)
  local h,hw=line(1,24)
  local teamCount=0;for i,key in ipairs(state.team)do if i<=4 and state.owned[key]~=nil then teamCount+=1 end end
  text(h,'Current team: '..teamCount..'/4 heroes',0,0,hw,24,11)
  if not table.find(state.team,app.gearHero)then app.gearHero=state.team[1]end
  for first=1,4,2 do
   local pick,pw=line(2,34)
   for offset=0,1 do local hero=state.team[first+offset]
    if hero and state.owned[hero]~=nil then
     button(pick,Defs.Chars[hero].name or hero,offset*(pw+8),0,pw,34,function()app.gearHero=hero;render()end,app.gearHero==hero and blue or surface).Name='GearHero_'..hero
    end
   end
  end
  local hero=app.gearHero
  if hero and state.owned[hero]~=nil then
   local header,headerWidth=line(1,24);text(header,Defs.Chars[hero].name..' · choose slot for selected gear',0,0,headerWidth,24,11)
   local choices,choiceWidth=line(2,80)
   for slot=1,2 do
    local id=(state.equip[hero]or{})[slot];local g=id and state.gear[id];local def=g and Equip.Defs[g.t]
    local cell=make('Frame',choices,{Name='ManualGear_'..hero..'_'..slot,BackgroundColor3=surface,Position=UDim2.fromOffset((slot-1)*(choiceWidth+8),0),Size=UDim2.fromOffset(choiceWidth,80)})
    round(cell);if g then catalogIcon(cell,'Gear',g.t,32,UDim2.fromOffset(4,4))end
    text(cell,'Slot '..slot..' · '..(def and def.name or'Empty'),40,2,choiceWidth-44,40,10)
    button(cell,'Equip selected',4,48,choiceWidth-8,26,function()app:setHeroGearType(hero,slot,row.key);render()end).Name='AssignSelectedGear'
   end
   local shown=app.statsForHero(state,hero);local summary,summaryWidth=line(1,24)
   text(summary,'Heroes stats · HP '..require(clientModule('Field')).Fmt(shown.hp)..' · ATK '..require(clientModule('Field')).Fmt(shown.atk),0,0,summaryWidth,24,11)
  end
  local lockRow,lockWidth=line(1,32)
  button(lockRow,settings.lockReplacementGear and'Lock replacements: ON'or'Lock replacements: OFF',0,0,lockWidth,32,function()app:setReplacementGearLock(not settings.lockReplacementGear);render()end,settings.lockReplacementGear and blue or surface).Name='LockReplacementGear'
  local actions,actionWidth=line(2,32)
  cycle(actions,'Grade',{'X','S'},function()return settings.teamGearPresetGrade end,function(v)app:setTeamGearPresetGrade(v)end,0,actionWidth).Name='TeamGearGrade'
  button(actions,'Open Heroes',actionWidth+8,0,actionWidth,32,function()openNative('Units')end)
  local expand,expandWidth=line(1,30)
  button(expand,app.gearTeamOptions and'Hide all-team setup'or'All-team setup',0,0,expandWidth,30,function()app.gearTeamOptions=not app.gearTeamOptions;render()end).Name='ExpandTeamGear'
  if app.gearTeamOptions then
  local slots,slotWidth=line(2,80);slots.Name='TeamGearSlots'
  for slot=1,2 do
   local key=settings.teamGearTypes[slot]
   local card=make('Frame',slots,{Name='TeamGearSlot'..slot,BackgroundColor3=surface,Position=UDim2.fromOffset((slot-1)*(slotWidth+8),0),Size=UDim2.fromOffset(slotWidth,80)})
   round(card)
   local icon=make('ImageLabel',card,{Name='GearIcon',BackgroundTransparency=1,Image=require(clientModule('Assets')).Id(key),ScaleType=Enum.ScaleType.Fit,ResampleMode=Enum.ResamplerMode.Pixelated,Position=UDim2.fromOffset(4,4),Size=UDim2.fromOffset(36,36)})
   local name=text(card,'Slot '..slot..' · '..Equip.Defs[key].name,44,2,slotWidth-48,42,10);name.Name='GearName'
   local use=button(card,'Use selected',4,48,slotWidth-8,26,function()
    app:setTeamGearType(slot,row.key)
    icon.Image=require(clientModule('Assets')).Id(row.key);name.Text='Slot '..slot..' · '..row.name
   end);use.Name='UseSelectedGear'
  end
  local e,ew=line(3,34)
  local on=settings.teamGearPreset==true
  local equip;equip=button(e,on and'Equip team: ON'or'Equip team: OFF',0,0,ew,34,function()
   app:setTeamGearPreset(not settings.teamGearPreset)
   display.Text=settings.showTeamGearCards and'Hero Gear icons: ON'or'Hero Gear icons: OFF';display.BackgroundColor3=settings.showTeamGearCards and blue or surface
   equip.Text=settings.teamGearPreset and'Equip team: ON'or'Equip team: OFF';equip.BackgroundColor3=settings.teamGearPreset and blue or surface
  end,on and blue or nil);equip.Name='GearPresetToggle'
  equip.Interactable=on or teamCount>0
  local grade=cycle(e,'Grade',{'X','S'},function()return settings.teamGearPresetGrade end,function(v)app:setTeamGearPresetGrade(v)end,ew+8,ew);grade.Name='TeamGearGrade'
  button(e,'Open Heroes',2*(ew+8),0,ew,34,function()openNative('Units')end)
  end
  local n,nw=line(1,34);text(n,'Equip changes the displayed slot. Current combat stats stay unchanged.',0,0,nw,34,11)
  end
 else
  local f,w=line(1,50);local commit,quantity=edit(f,'Quantity','amount',0,w)
  local shortcuts,sw=line(1,26);quick(shortcuts,'amount',quantity,0,sw,quantityShortcuts)
  local a,aw=line(2,36);button(a,'Add to Bag',0,0,aw,36,function()commit();app:add('Item',row.key);refreshNative()end,blue);button(a,'Open Bag',aw+8,0,aw,36,function()openNative('Item',row.key)end)
 end
 if kind=='Pet'or(kind=='Gear'and app.gearTool=='Storage')then
  local pin=settings.storagePins[kind]or{on=false,value=89}
  local shown,cap,actual=app:storageValue(kind)
  local p,pw=line(2,50)
  text(p,'Storage display (0–'..cap..')',0,0,pw,16,10)
  local value=box(p,pin.value,0,19,pw,30);value.Name='StorageDisplayValue'
  local function commit()local n=app:setStoragePin(kind,pin.on,value.Text);value.Text=tostring(math.clamp(tonumber(value.Text)or 0,0,cap));return n end
  value.FocusLost:Connect(commit)
  local toggle=button(p,pin.on and'Pin: ON'or'Pin: OFF',pw+8,19,pw,30,function()app:setStoragePin(kind,not pin.on,value.Text);render()end,pin.on and blue or nil);toggle.Name='StorageDisplayToggle'
  local t,tw=line(1,24);text(t,'Shown '..shown..'/'..cap..' · Actual '..actual,0,0,tw,24,10)
 end
 local group=(kind=='PetSkin'or kind=='Charm')and'Charm'or kind=='UnitSkin'and'Skin'or kind
 if kind~='Gear'or app.gearTool=='Clear'then
 local c,cw=line(2,34)
 local clear=button(c,'Clear this type',0,0,cw,34,function()app:clearType(group,row.key);render()end,Color3.fromRGB(130,47,70));clear.Name='ClearSelectedType'
 local all=button(c,'Clear ALL '..group,cw+8,0,cw,34,function()app:clearGroup(group);render()end,Color3.fromRGB(164,47,72));all.Name='ClearCategory'
 local undo,uw=line(1,30);button(undo,'Undo last clear',0,0,uw,30,function()app:undoClearGroup();render()end)
 end
 parent.CanvasSize=UDim2.fromOffset(0,y+8)
end
local function friendSource()
 local legacy=ctx.hud:FindFirstChild('FriendBoostChip',true)
 if legacy then return legacy end
 local players=ctx.hud:FindFirstChild('PlayersButton')
 return players and players:FindFirstChild('FriendBoost')
end
local function restoreFriendLabels()
 for node,visible in pairs(app.hiddenFriendLabels or{})do if node.Parent then node.Visible=visible end end
 app.hiddenFriendLabels={}
 if app.friendDetail then app.friendDetail:Destroy();app.friendDetail=nil end
end
table.insert(app.restoreCallbacks,restoreFriendLabels)
function app:activeBots()
 local list={};for _,bot in pairs(self.bots or{})do table.insert(list,bot)end
 table.sort(list,function(a,b)return a.id>b.id end);return list
end
function app:botById(id)return(self.bots or{})[id]end
function app:findBot(name)
 local key=tostring(name or''):match('^%s*(.-)%s*$'):gsub('^@+',''):lower()
 for _,bot in ipairs(self:activeBots())do if bot.name:lower()==key then return bot end end
end
function app:isBotActive(bot)return bot and self:botById(bot.id)==bot end
function app:selectBot(bot)
 assert(self:isBotActive(bot),'Bot is no longer joined')
 if self.pendingBotTradeRequest and self.pendingBotTradeRequest.bot~=bot then self.pendingBotTradeRequest=nil end
 self.bot=bot;settings.partner=bot.name;save(true);self:updateBotStatus();return bot
end
function app:saveJoinedBots()
 settings.joinedBots={};for _,bot in ipairs(self:activeBots())do table.insert(settings.joinedBots,{name=bot.name,profile=copied(bot.profile),forgotten=bot.profileForgotten==true})end;save(true)
end
function app:removeAllBots()
 for _,bot in ipairs(self:activeBots())do self:removeBot(bot.id)end
end
function app:updateBotStatus()
 local message=self.bot and('@'..self.bot.name..' · +5% · available in Gift')or'No bot joined'
 for _,key in ipairs({'TradeBotStatus','ShopBotStatus'})do
  local label=page:FindFirstChild(key,true);if label then label.Text=message end
 end
end
local function readBoost(chip)
 if not chip then return 0 end
 if chip:IsA('TextLabel')then return tonumber(chip.Text:match('(%d+)%%'))or 0 end
 if not chip.Visible then return 0 end
 for _,n in ipairs(chip:GetDescendants())do if n:IsA('TextLabel')then local p=n.Text:match('(%d+)%%');if p then return tonumber(p)end end end
 return 0
end
function app:updateFriendBoost()
 local original=friendSource()
 if not self.bot then return end
 if not self.friendChip and original then
  self.friendChip=original:Clone();self.friendChip.Name='CatalogPixelFriendBoost';self.friendChip.Parent=original.Parent;self.friendChip.ZIndex=original.ZIndex
 end
 if self.friendChip then
  if original then
   self.friendChip.ZIndex=original.ZIndex;self.friendChip.Position=original.Position;self.friendChip.Size=original.Size
  end
  self.friendChip.Visible=true
  local count=#self:activeBots();local percent=math.min(20,readBoost(original)+5*count);self.friendPercent=percent
  if original and original:IsA('TextLabel')then
   self.hiddenFriendLabels=self.hiddenFriendLabels or{}
   if self.hiddenFriendLabels[original]==nil then self.hiddenFriendLabels[original]=original.Visible end
   original.Visible=false
   self.friendChip.Text='+'..percent..'% FRIEND BOOST';self.friendChip.TextColor3=Kit.C.green
   local drop=ctx.hud:FindFirstChild('PlayersDrop');local detail=drop and drop:FindFirstChild('FriendBoost')
   if detail then
    if not self.friendDetail or not self.friendDetail.Parent then
     self.friendDetail=detail:Clone();self.friendDetail.Name='CatalogPixelFriendDetail';self.friendDetail.Parent=detail.Parent
    end
    if self.hiddenFriendLabels[detail]==nil then self.hiddenFriendLabels[detail]=detail.Visible end
    detail.Visible=false;self.friendDetail.Visible=true
    self.friendDetail.Text=detail.Text:gsub('FRIEND BOOST: %+%d+%%','FRIEND BOOST: +'..percent..'%%'):gsub('(%d+) FRIEND',function(n)return(tonumber(n)+count)..' FRIEND'end)
   end
  end
  for _,n in ipairs(self.friendChip:GetDescendants())do
   if n:IsA('TextLabel')then
    if n.Name=='ChipValue'then n.Text='+'..percent..'%';n.TextColor3=Kit.C.green
    elseif n.Name=='ChipName'then n.TextColor3=Kit.C.white end
   elseif n:IsA('ImageLabel')then n.ImageColor3=Kit.C.white end
  end
 end
end
function app:removeBot(id)
 local old;if id~=nil then old=self:botById(id)else old=self.bot end;if not old then return false end
 if self.pendingBotTradeRequest and self.pendingBotTradeRequest.bot==old then self.pendingBotTradeRequest=nil end
 if old.notice then if self.joinNotice==old.notice then self.joinNotice=nil end;old.notice:Destroy()end
 if self.invitedId==old.id then native.Answer(self.invitedId,false);self.invitedId=nil end
 self.bots[old.id]=nil
 if self.bot==old then self.bot=self:activeBots()[1];settings.partner=self.bot and self.bot.name or''end
 if old and self.onBotChanged then self:onBotChanged(old)end
 if self.tradeState()and self.tradeState().partner:lower()==old.name:lower()then localCall('Trade','cancel')end
 self:saveJoinedBots();self:updateBotStatus()
 if self.refreshPlayersRoster then self:refreshPlayersRoster()end
 if self.bot then self:updateFriendBoost()
 else self.friendPercent=nil;if self.friendChip then self.friendChip:Destroy();self.friendChip=nil end;restoreFriendLabels()end
 tell('Bot removed');return true
end
function app:spawnBot(name,quiet,restored)
 name=tostring(name):match('^%s*(.-)%s*$'):gsub('^@+','');assert(name~='','Enter a username')
 local joined=self:findBot(name);if joined then return self:selectBot(joined)end
 settings.partner=name;save(true)
 if self.collapseBotRoster then self:collapseBotRoster(true)end
 self.bots=self.bots or{};self.botSequence=(self.botSequence or 99)+1
 self.bot={name=name,id=-self.botSequence};self.bots[self.bot.id]=self.bot
 self.bot.player={Name=name,DisplayName=name,UserId=self.bot.id,Parent=P}
 if restored and restored.profile then
  self.bot.profile=copied(restored.profile);self.bot.profileForgotten=restored.forgotten==true
  if not self.bot.profileForgotten then self:rememberBotProfile(self.bot)end
 elseif self.buildBotProfile then self:buildBotProfile(self.bot)end
 self:saveJoinedBots()
 self:updateBotStatus()
 if self.onBotChanged then self:onBotChanged(nil,self.bot)end
 self:updateFriendBoost()
 if quiet then self:resolveBotAvatar(self.bot);return self.bot end
 if self.friendPercent then
  require(clientModule('UI')).Toast('FRIEND BOOST +'..self.friendPercent..'% GEMS',Kit.C.green)
  self.lastFriendBoostToast='FRIEND BOOST +'..self.friendPercent..'% GEMS'
 end
 if self.joinNotice then self.joinNotice:Destroy()end
 local notice,avatar,label
 local template=self.nativeJoinSource
 if template then
  notice=template:Clone()
  if notice then
   notice.Name='BotJoined';notice.AnchorPoint=Vector2.new(.5,0);notice.Size=UDim2.fromOffset(400,60);notice.Position=UDim2.new(.5,0,0,16);notice.Visible=false
   avatar=notice:FindFirstChild('Face_1',true);label=notice:FindFirstChild('ToastTitle',true)
   if avatar then avatar.Image=''end
   notice.Parent=gui
   self.nativeJoinTemplate=true
  end
 end
 if not notice then
  notice=make('Frame',gui,{Name='BotJoined',Visible=false,Size=UDim2.fromOffset(400,60),Position=UDim2.new(.5,-200,0,16),BackgroundColor3=Color3.fromRGB(18,21,29)})
  make('UICorner',notice,{CornerRadius=UDim.new(0,8)})
  avatar=make('ImageLabel',notice,{Name='Avatar',BackgroundTransparency=1,Size=UDim2.fromOffset(36,36),Position=UDim2.fromOffset(12,12),Image=''})
  make('UICorner',avatar,{CornerRadius=UDim.new(1,0)})
  label=text(notice,'@'..name..' joined you',60,0,328,60,20);label.FontFace=Font.new('rbxasset://fonts/families/BuilderSans.json',Enum.FontWeight.Bold)
 end
 if label then label.Text='@'..name..' joined you'end
 self.joinNotice=notice
 self.bot.notice=notice
 self:resolveBotAvatar(self.bot)
 if self.refreshPlayersRoster then self:refreshPlayersRoster()end
 tell('Bot joined · local preview');return self.bot
end
local boostClock=0
table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function()
 if os.clock()-boostClock>.5 then boostClock=os.clock();app:updateFriendBoost()end
end))
function app:drawActiveBots(root,y,width)
 if not self.tradeActiveOpen then return y end
 local bots=self:activeBots()
 button(root,'Remove ALL ('..#bots..')',0,y,width,32,function()self:removeAllBots();render()end,Color3.fromRGB(150,45,65)).Name='RemoveAllBots';y+=40
 for _,bot in ipairs(bots)do
  local row=make('Frame',root,{Name='ActiveBotRow',BackgroundTransparency=1,Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(width,36)});row:SetAttribute('BotId',bot.id)
  button(row,(self.bot==bot and'• 'or'')..'@'..bot.name,0,0,width-82,32,function()self:selectBot(bot);render()end,self.bot==bot and blue or surface).Name='SelectActiveBot'
  local remove=button(row,'Remove',width-76,0,76,32,function()self:removeBot(bot.id);render()end);remove.Name='RemoveActiveBot';remove:SetAttribute('BotId',bot.id);y+=40
 end
 return y
end
function app:drawSavedBots(root,y,width)
 local entries=self:savedBotProfiles()
 button(root,(self.tradeSavedOpen and'Hide saved bots'or'Saved bots')..' ('..#entries..')',0,y,width,32,function()self.tradeSavedOpen=not self.tradeSavedOpen;render()end,self.tradeSavedOpen and blue or surface).Name='SavedBotsToggle';y+=40
 if not self.tradeSavedOpen then return y end
 if #entries==0 then text(root,'No saved bots. Join a bot to save its profile.',0,y,width,32,11);return y+40 end
 local pages=math.ceil(#entries/4);local current=math.clamp(self.tradeSavedPage or 1,1,pages);self.tradeSavedPage=current
 local holder=make('Frame',root,{Name='SavedBotList',Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(width,math.min(4,#entries-(current-1)*4)*66),BackgroundTransparency=1})
 local rowY=0
 for index=(current-1)*4+1,math.min(current*4,#entries)do
  local entry=entries[index];local profile=entry.profile
  local card=make('Frame',holder,{Name='SavedBotRow',Position=UDim2.fromOffset(0,rowY),Size=UDim2.fromOffset(width,60),BackgroundColor3=surface});round(card);card:SetAttribute('BotName',entry.name)
  local portrait=make('Frame',card,{Name='SavedBotPortrait',BackgroundTransparency=1,Position=UDim2.fromOffset(6,10),Size=UDim2.fromOffset(36,36)})
  ctx.sprite(portrait,profile.fav,false,{skin=false,Size=UDim2.fromScale(1,1)})
  local name=text(card,'@'..entry.name,48,5,width-176,20,12);name.TextWrapped=false;name.TextTruncate=Enum.TextTruncate.AtEnd
  text(card,'LV '..profile.level..' · '..Kit.short(profile.power)..(profile.vipLevel>0 and' · VIP '..profile.vipLevel or' · No VIP'),48,26,width-176,30,10)
  local join=button(card,'Join',width-120,12,54,34,function()self:spawnBot(entry.name);render()end,blue);join.Name='JoinSavedBot';join:SetAttribute('BotName',entry.name)
  local remove=button(card,'Delete',width-60,12,54,34,function()self:forgetBotProfile(entry.name);render()end);remove.Name='DeleteSavedBot';remove:SetAttribute('BotName',entry.name)
  rowY+=66
 end
 y+=rowY
 if pages>1 then
  button(root,'<',0,y,36,28,function()self.tradeSavedPage=math.max(1,current-1);render()end)
  text(root,current..' / '..pages,44,y,width-88,28,11)
  button(root,'>',width-36,y,36,28,function()self.tradeSavedPage=math.min(pages,current+1);render()end);y+=36
 end
 return y+4
end
local function tradePage()
 local root=make('ScrollingFrame',page,{Name='TradeTools',Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.fromOffset(0,434),ScrollBarThickness=4,ScrollingDirection=Enum.ScrollingDirection.Y})
 local width=W-8;local half=(width-8)/2
 text(root,'Trade bot - Local',0,0,width,24,14)
 local target=box(root,settings.partner or'',0,32,width,36);target.PlaceholderText='Username';target.Name='TradeBotUsername'
 local function ensureBot()
  local name=target.Text:match('^%s*(.-)%s*$'):gsub('^@+','')
  assert(name~='','Enter a username')
  if not app.bot or app.bot.name~=name then app:spawnBot(name)end
  return app.bot
 end
 button(root,'Bot join',0,76,half,36,function()app:spawnBot(target.Text);render()end,blue).Name='TradeBotJoin'
 button(root,'Bot invites you',half+8,76,half,36,function()ensureBot();app:inviteBot()end).Name='TradeInvite'
 button(root,'Open Trade',0,120,half,36,function()local bot=ensureBot();app:openTrade(bot.name)end,blue).Name='TradeOpen'
 button(root,'Remove bots ('..#app:activeBots()..')',half+8,120,half,36,function()app.tradeActiveOpen=not app.tradeActiveOpen;render()end).Name='TradeBotRemove'
 button(root,settings.tradeAutoAccept and'Bot Auto Accept: ON'or'Bot Auto Accept: OFF',0,164,width,32,function()app:setTradeAutoAccept(not settings.tradeAutoAccept);render()end,settings.tradeAutoAccept and blue or surface).Name='TradeAutoAccept'
 text(root,'ON: bot accepts after 3 seconds. OFF: use Partner Ready.',0,200,width,26,10)
 button(root,'Partner Ready',0,232,half,34,function()app:partnerReady()end)
 button(root,'Cancel Trade',half+8,232,half,34,function()localCall('Trade','cancel')end)
 text(root,app.bot and('@'..app.bot.name..' - +5% - available in Gift')or'No bot joined',0,274,width,24,11).Name='TradeBotStatus'
 button(root,app.tradeProfileOpen and'Hide bot settings'or'Bot settings',0,306,half,32,function()app.tradeProfileOpen=not app.tradeProfileOpen;render()end,app.tradeProfileOpen and blue or surface).Name='TradeProfileToggle'
 button(root,'Open Players',half+8,306,half,32,function()app:openPlayersRoster()end).Name='OpenPlayersRoster'
 local y=346
 if app.tradeProfileOpen then
  button(root,settings.botRosterEnabled and'Bot in Players: ON'or'Bot in Players: OFF',0,y,width,32,function()app:setBotRoster(not settings.botRosterEnabled);render()end,settings.botRosterEnabled and blue or surface).Name='BotRosterToggle';y+=40
  button(root,settings.botRandomProfile and'Random profile: ON'or'Random profile: OFF',0,y,width,32,function()app:setBotRandom(not settings.botRandomProfile);render()end,settings.botRandomProfile and blue or surface).Name='BotRandomToggle';y+=40
  text(root,'Level',0,y,half,18,11);text(root,'Power (e.g. 200.5K)',half+8,y,half,18,11);y+=22
  local profile=app.bot and app.bot.profile
  local level=box(root,profile and profile.level or settings.botManualLevel or 120,0,y,half,32);level.Name='BotLevelInput'
  local power=box(root,profile and profile.power or settings.botManualPower or 180000,half+8,y,half,32);power.Name='BotPowerInput';y+=40
  level.TextEditable=not settings.botRandomProfile;power.TextEditable=not settings.botRandomProfile
  local apply=button(root,'Apply manual stats',0,y,width,32,function()app:setBotManual(level.Text,power.Text);render()end);apply.Name='ApplyBotStats';apply.Interactable=not settings.botRandomProfile;y+=40
  text(root,profile and(Defs.Chars[profile.fav].name..' - LV '..profile.level..' - '..Kit.short(profile.power)..((profile.vipLevel or 0)>0 and' - VIP '..profile.vipLevel or' - No VIP'))or'New names: Secret, Lv 90-170, Power 110.1K-300.2K. No VIP 30%; VIP 1-4 each 17.5%.',0,y,width,36,10).Name='BotProfileSummary';y+=44
 end
 y=app:drawActiveBots(root,y,width)
 y=app:drawSavedBots(root,y,width)
 button(root,'Open Bag',0,y,half,34,function()openNative('Item')end)
 button(root,'Open Pets',half+8,y,half,34,function()openNative('Pet')end);y+=42
 button(root,'Open Gear',0,y,half,34,function()openNative('Gear')end)
 button(root,'Open Heroes',half+8,y,half,34,function()openNative('Units')end).Name='TradeOpenHeroes'
 root.CanvasSize=UDim2.fromOffset(0,y+42)
end

local dupeGroup='Units'
local dupeSelected={}
function app:dupeSelection()
 local key=dupeSelected[dupeGroup]
 for _,row in ipairs(self:dupeRows(dupeGroup))do if row.key==key then return dupeGroup,key,row.n end end
 return dupeGroup,nil,0
end
function app:selectDupe(group,key)
 assert(table.find({'Units','Pet','Gear','Item','Charm','Skin'},group),'Unknown Dupe group')
 local found=false;for _,row in ipairs(self:dupeRows(group))do if row.key==key then found=true;break end end
 assert(found,'This type has no local copies')
 dupeGroup=group;dupeSelected[group]=key;category='Dupe';render()
 return self:dupeSelection()
end
function app:clearSelectedDupe()
 local group,key=self:dupeSelection()
 if not key then return false end
 self:clearType(group,key);dupeSelected[group]=nil;render();return true
end
local function dupePage()
 local groups={'Units','Pet','Gear','Item','Charm','Skin'}
 local step=(W+5)/#groups
 for i,group in ipairs(groups)do
  button(page,group,(i-1)*step,0,step-5,30,function()dupeGroup=group;render()end,dupeGroup==group and blue or surface)
 end
 local rows,total=app:dupeRows(dupeGroup)
 local chosen
 for _,row in ipairs(rows)do if row.key==dupeSelected[dupeGroup]then chosen=row;break end end
 if not chosen then dupeSelected[dupeGroup]=nil end
 text(page,total..' local copies · '..#rows..' kinds',0,40,W,24,13)
 local list=make('ScrollingFrame',page,{Name='DupeList',Size=UDim2.fromOffset(W,panelH-370),Position=UDim2.fromOffset(0,74),BackgroundTransparency=1,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4})
 make('UIListLayout',list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
 for i,row in ipairs(rows)do
  local item=make('Frame',list,{Name='Dupe_'..row.key,LayoutOrder=i,BackgroundColor3=chosen and chosen.key==row.key and Color3.fromRGB(58,41,101)or surface,Size=UDim2.new(1,-7,0,52)})
  round(item)
  local kind=dupeGroup=='Charm'and'Charm'or dupeGroup=='Skin'and'UnitSkin'or dupeGroup
  local ok,err=pcall(catalogIcon,item,kind,row.key,42,UDim2.fromOffset(4,5));if not ok then table.insert(app.errors,tostring(err))end
  text(item,row.name,54,0,W-139,52,12);text(item,'×'..row.n,W-80,0,65,52,13)
  local pick=make('TextButton',item,{Name='SelectRow',Text='',BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ZIndex=30,AutoButtonColor=false,Selectable=true})
  pick.Activated:Connect(function()app:selectDupe(dupeGroup,row.key)end)
 end
 if #rows==0 then text(list,'No local copies in this group',8,0,W-20,40,12)end
 local y=panelH-254
 local selectedText=text(page,chosen and(chosen.name..' ×'..chosen.n)or'Select a row to clear that type',0,y-28,W,24,12);selectedText.Name='DupeSelectedSummary'
 local clear=button(page,'Clear selected',0,y,W,34,function()app:clearSelectedDupe()end,chosen and Color3.fromRGB(164,47,72)or surface);clear.Name='ClearDupeSelected';clear.Interactable=chosen~=nil
 button(page,'Clear ALL '..dupeGroup,0,y+42,W,36,function()app:clearGroup(dupeGroup);dupeSelected[dupeGroup]=nil;render()end,Color3.fromRGB(164,47,72))
 button(page,'Undo last clear',0,y+86,W,30,function()app:undoClearGroup();render()end)
 tell('Dupe · '..dupeGroup..' · '..total)
end
function app:refreshDupePage()if category=='Dupe'and panel.Visible then render()end end
local shopFilter='All'
local shopTools=false
local function shopPage()
 text(page,'Robux display',0,0,W,16,10)
 local balance=box(page,app:shopBalance(),0,20,W-138,32);balance.Name='RobuxInput'
 local apply=button(page,'Apply',W-130,20,62,32,function()app:applyShopBalance(balance.Text);balance.Text=tostring(app:shopBalance())end,blue);apply.Name='ApplyRobux'
 local reset=button(page,'Reset',W-62,20,62,32,function()app:resetShopBalance();balance.Text=tostring(app:shopBalance())end);reset.Name='ResetRobux'
 local half=(W-8)/2
 button(page,'Open Shop',0,62,half,34,function()app:openShop()end,blue)
 local plus=button(page,settings.shopPlus and'Plus: ON'or'Plus: OFF',half+8,62,half,34,function()app:setShopPlus(not settings.shopPlus);render()end,settings.shopPlus and blue or surface);plus.Name='RobloxPlusToggle'
 local nativeTabs={'gems','passes','bundles','skins','recolors'}
 local step=(W+5)/5
 for i,key in ipairs(nativeTabs)do button(page,({'Gems','Passes','Bundle','Skins','Colors'})[i],(i-1)*step,104,step-5,28,function()app:openShop(key)end)end
 local filters={'All','Gem','Pass','Bundle'}
 for i,kind in ipairs(filters)do button(page,kind,(i-1)*(W+5)/4,140,(W-15)/4,28,function()shopFilter=kind;render()end,shopFilter==kind and blue or surface)end
 local tools=button(page,shopTools and'Back to products'or'Bot / Passes / VIP',0,178,W,30,function()shopTools=not shopTools;render()end,shopTools and blue or surface);tools.Name='ShopToolsToggle'
 if shopTools then
  local toolsPage=make('ScrollingFrame',page,{Name='ShopTools',Active=true,ScrollingDirection=Enum.ScrollingDirection.Y,Size=UDim2.fromOffset(W,panelH-364),Position=UDim2.fromOffset(0,218),BackgroundTransparency=1,CanvasSize=UDim2.fromOffset(0,244),ScrollBarThickness=4})
  local width=W-8;local half=(width-8)/2
  text(toolsPage,'Bot · shared with Trade',0,0,width,20,11)
  local target=box(toolsPage,settings.partner or'',0,25,width,32);target.Name='ShopBotUsername';target.PlaceholderText='@username'
  local join=button(toolsPage,'Bot join',0,65,half,32,function()app:spawnBot(target.Text);render()end,blue);join.Name='ShopBotJoin'
  local remove=button(toolsPage,'Remove bot',half+8,65,half,32,function()app:removeBot();render()end);remove.Name='ShopBotRemove'
  local status=text(toolsPage,app.bot and('@'..app.bot.name..' · +5% · available in Gift')or'No bot joined',0,101,width,26,11);status.Name='ShopBotStatus'
  local y=137
  button(toolsPage,'All passes ON',0,y,half,32,function()app:setAllGamePasses(true);render()end,blue).Name='AllPassesOn'
  button(toolsPage,'All passes OFF',half+8,y,half,32,function()app:setAllGamePasses(false);render()end).Name='AllPassesOff'
  y+=42
  for _,product in ipairs(app:shopRows('Pass'))do
   local enabled=Defs.HasPass(state,product.key)
   app:shopIcon(toolsPage,product,36,UDim2.fromOffset(0,y))
   local caption=product.name
   if product.key=='bag'or product.key=='petbag'then
    local shown,cap=app:storageValue(product.key=='bag'and'Gear'or'Pet');caption..=' · '..shown..'/'..cap
   end
   text(toolsPage,caption,42,y,width-134,36,11)
   button(toolsPage,enabled and'ON'or'OFF',width-84,y,84,36,function()app:setGamePass(product.key,not enabled);render()end,enabled and blue or surface).Name='PassToggle_'..product.key
   y+=46
  end
  text(toolsPage,'VIP · local display',0,y,width,24,12);y+=30
  local current=settings.vipRank or(CrownTrack and CrownTrack.ActiveRank(state.crownXP,state.passOwn))or 0
  local columns=5;local cellWidth=(width-24)/columns
  for i,rank in ipairs(app.vipRanks)do
   local x=((i-1)%columns)*(cellWidth+6);local top=y+math.floor((i-1)/columns)*42
   button(toolsPage,tostring(i),x,top,cellWidth,34,function()app:setVIP(i);render()end,current==i and blue or surface).Name='VIPRank_'..i
  end
  y+=math.ceil(#app.vipRanks/columns)*42
  text(toolsPage,current>0 and('VIP '..current..' · '..app.vipRanks[current].name)or'VIP OFF',0,y,width,24,12);y+=30
  button(toolsPage,'Random VIP XP',0,y,width,32,function()app:randomizeVIPXP();render()end).Name='RandomVIPXP';y+=40
  button(toolsPage,'Reset VIP',0,y,half,32,function()app:setVIP(0);render()end).Name='ResetVIP'
  button(toolsPage,'Open VIP',half+8,y,half,32,function()app:openVIP()end,blue).Name='OpenVIP'
  toolsPage.CanvasSize=UDim2.fromOffset(0,y+44)
  tell('Shop · Bot / Passes / VIP');return
 end
 local list=make('ScrollingFrame',page,{Name='ShopProducts',Size=UDim2.fromOffset(W,panelH-364),Position=UDim2.fromOffset(0,218),BackgroundTransparency=1,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4})
 make('UIListLayout',list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
 for i,row in ipairs(app:shopRows(shopFilter))do
  local storage=row.kind=='Pass'
  local item=make('Frame',list,{Name='Product_'..row.key,LayoutOrder=i,BackgroundColor3=surface,Size=UDim2.new(1,-7,0,storage and 122 or 86)})
  round(item)
  app:shopIcon(item,row,48,UDim2.fromOffset(8,18))
  text(item,row.name,64,2,W-80,36,12);text(item,'R$ '..(infoCache[row.id]and infoCache[row.id].PriceInRobux or row.price),64,42,72,34,12)
  local half=(W-154)/2
  button(item,'Buy',138,42,half,32,function()app:purchase(row.id)end,blue)
  button(item,'Gift',146+half,42,half,32,function()app:openGift(row.gift.key)end,blue)
  if storage then
   local active=Defs.HasPass(state,row.key)
   local use=button(item,active and'Pass: ON'or'Pass: OFF',64,82,W-80,30,function()app:setGamePass(row.key,not active);render()end,active and blue or surface)
   use.Name='PassToggle_'..row.key
  end
 end
 tell('Shop · local preview')
end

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

-- Synchronize local presentation adapters without changing server ownership/settings.
;(function()
 local clock=require(clientModule('BattleClock'))
 local realSpeed=clock.speed
 local setClock=clock.set
 local speedRoot,speedOriginal,speedVisible,speedWatch,speedInteractable,speedOrigin,speedScale,speedOwnScale
 local lastVip
 local skipLabels=setmetatable({},{__mode='k'})
 local skipButton=ctx.hud:FindFirstChild('AutoSkip',true)
 table.insert(app.connections,ctx.hud.DescendantAdded:Connect(function(node)
  if node:IsA('GuiButton')then task.defer(function()if not app.dead and node.Parent and node.Name=='AutoSkip'then skipButton=node end end)end
 end))
 local function speedEnabled()return Defs.HasPass(state,'speed')end
 local windows={}
 local function watchWindow(node)
  if node:IsA('GuiObject')and node.Name~='HUD'and not windows[node]then
   windows[node]=true
   table.insert(app.connections,node:GetPropertyChangedSignal('Visible'):Connect(function()if app.syncPassViews and not app.dead then app:syncPassViews()end end))
   if speedRoot and node.Visible then speedRoot.Visible=false end
  end
 end
 -- Native windows are tracked by UIKit, including the unmodified game windows.
 local function speedBlocked()
  for node in pairs(Kit.isOngoing)do if typeof(node)=='Instance'and node:IsA('GuiObject')and node.Parent and node.Visible then return true end end
  for node in pairs(require(clientModule('UIKit')).isOngoing)do if typeof(node)=='Instance'and node:IsA('GuiObject')and node.Parent then watchWindow(node);if node.Visible then return true end end end
  for node in pairs(windows)do if not node.Parent then windows[node]=nil elseif node.Visible then return true end end
  return app.purchasePrompt~=nil and app.purchasePrompt.Parent~=nil
 end
 for _,node in ipairs(nativeHud:GetChildren())do watchWindow(node)end
 table.insert(app.connections,nativeHud.ChildAdded:Connect(watchWindow))
 app.speedBlocked=speedBlocked
 local function paintSpeed()
  if not speedRoot then return end
  for _,node in ipairs(speedRoot:GetDescendants())do
   if node:IsA('TextLabel')and node.Text:match('^%d+x$')then node.Text=clock.speed..'x'end
  end
  if speedRoot:IsA('TextButton')then speedRoot.Text=clock.speed..'x'end
 end
 function app:setPreviewSpeed(value)
  local selected=math.clamp(math.floor(tonumber(value)or 1),1,Defs.MaxSpeed(state))
  settings.previewSpeed=selected;state.speed=selected;setClock(selected);paintSpeed();save(true)
  if not speedRoot then liveUI.ShowSpeed(selected)end
  if self.modules.MoreUI then self.notifyNative()end
  return selected
 end
 local function releaseSpeed()
  if speedWatch then speedWatch:Disconnect();speedWatch=nil end
  if speedRoot then speedRoot:Destroy();speedRoot=nil end
  if speedOrigin then speedOrigin:Destroy();speedOrigin=nil end
  if speedOriginal and speedOriginal.Parent then speedOriginal.Interactable=speedInteractable end
  speedOriginal=nil;setClock(realSpeed);liveUI.ShowSpeed(realSpeed)
 end
 local function syncSpeed()
  if not speedEnabled()then if speedOriginal then releaseSpeed()end;return end
  local original=hudRefs.speed or ctx.hud:FindFirstChild('Speed',true)
  if not original or not original:IsA('GuiButton')then return end
  if speedOriginal~=original or not speedRoot or not speedRoot.Parent then
   if speedOriginal then releaseSpeed()end
   speedOriginal=original;speedVisible=original.Visible;speedInteractable=original.Interactable
   speedOrigin=make('Frame',gui,{Name='CatalogPixelSpeedOrigin',BackgroundTransparency=1,Size=UDim2.new()})
   speedRoot=original:Clone();speedRoot.Name='CatalogPixelSpeed';speedRoot.Parent=gui
   speedRoot.Active=true;speedRoot.Interactable=true;speedRoot.Selectable=true
   speedScale=speedRoot:FindFirstChildOfClass('UIScale');speedOwnScale=speedScale and speedScale.Scale or 1
   if not speedScale then speedScale=make('UIScale',speedRoot,{Scale=1})end
   speedRoot.ZIndex=0;original.Interactable=false
   speedRoot:SetAttribute('CatalogPixelCosmetic',true)
   local lastTap=-math.huge
   local function tapSpeed()
    if os.clock()-lastTap<.12 then return end;lastTap=os.clock()
    app.metrics.speedTaps=(app.metrics.speedTaps or 0)+1
    app:setPreviewSpeed(clock.speed%Defs.MaxSpeed(state)+1)
   end
   speedRoot.Activated:Connect(tapSpeed)
   for _,child in ipairs(speedRoot:GetDescendants())do if child:IsA('GuiButton')then child.Activated:Connect(tapSpeed)end end
   local touch=make('TextButton',speedRoot,{Name='CatalogPixelSpeedInput',Text='',BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ZIndex=100,Active=true,Interactable=true,Selectable=true,AutoButtonColor=false})
   touch.Activated:Connect(tapSpeed)
   speedWatch=original:GetPropertyChangedSignal('Visible'):Connect(function()speedVisible=original.Visible;if speedRoot then speedRoot.Visible=speedVisible and not speedBlocked()end end)
   setClock(math.clamp(tonumber(settings.previewSpeed)or realSpeed,1,Defs.MaxSpeed(state)))
  end
  speedRoot.AnchorPoint=Vector2.zero
  speedRoot.Position=UDim2.fromOffset(original.AbsolutePosition.X-speedOrigin.AbsolutePosition.X,original.AbsolutePosition.Y-speedOrigin.AbsolutePosition.Y)
  local factor=math.max(.01,(sourceScale and sourceScale.Scale or 1)*speedOwnScale)
  speedScale.Scale=factor
  speedRoot.Size=UDim2.fromOffset(original.AbsoluteSize.X/factor,original.AbsoluteSize.Y/factor)
  local visible=speedVisible and not speedBlocked()
  local ancestor=original.Parent
  while ancestor and ancestor~=originalScreen do if ancestor:IsA('GuiObject')and not ancestor.Visible then visible=false;break end;ancestor=ancestor.Parent end
  speedRoot.Visible=visible;paintSpeed()
 end
 local target=clock.set
 if type(hookfunction)=='function'then
  local ok,previous=pcall(hookfunction,target,function(value)
   realSpeed=math.clamp(math.floor(tonumber(value)or Defs.DefaultSpeed),1,Defs.Speeds)
   return setClock(speedEnabled()and(settings.previewSpeed or realSpeed)or realSpeed)
  end)
  if ok and type(previous)=='function'then setClock=previous;table.insert(app.restoreCallbacks,function()hookfunction(target,previous)end)end
 end
 function app:syncPassViews()
  if self.dead then return end
  syncSpeed()
  local rank=Defs.VipLevel(state)
  local actual=hudRefs.vip and hudRefs.vip:GetAttribute('VipLevel')
  if hudRefs.drawVip and(lastVip~=rank or actual~=rank)then hudRefs.drawVip(rank);lastVip=rank end
  local button=skipButton and skipButton.Parent and skipButton
  if button then for _,node in ipairs(button:GetDescendants())do
   if node:IsA('TextLabel')and node.Text:find('SKIP ANIMATION:',1,true)then
    local entry=skipLabels[node]
    if Defs.HasPass(state,'autoskip')then
     if not entry then
      entry={text=node.Text};skipLabels[node]=entry
      entry.connection=node:GetPropertyChangedSignal('Text'):Connect(function()
       if entry.painting or not Defs.HasPass(state,'autoskip')then return end
       entry.text=node.Text;entry.painting=true;node.Text=settings.previewSkip~=false and'SKIP ANIMATION: ON'or'SKIP ANIMATION: OFF';entry.painting=false
      end)
     end
     entry.painting=true;node.Text=settings.previewSkip~=false and'SKIP ANIMATION: ON'or'SKIP ANIMATION: OFF';entry.painting=false
    elseif entry then entry.connection:Disconnect();node.Text=entry.text;skipLabels[node]=nil end
   end
  end end
 end
 local originalSkip=liveUI.AutoSkipOn
 local nativeVip=hudRefs.drawVip
 if type(nativeVip)=='function'and type(hookfunction)=='function'then
  local previous
  local ok,prior=pcall(hookfunction,nativeVip,function(rank)return previous(app.dead and rank or Defs.VipLevel(state))end)
  if ok and type(prior)=='function'then previous=prior;table.insert(app.restoreCallbacks,function()hookfunction(nativeVip,prior)end)end
 end
 if type(hookfunction)=='function'then
  local prior
  local ok,old=pcall(hookfunction,originalSkip,function()
   if app.dead or not Defs.HasPass(state,'autoskip')then return prior()end
   return settings.previewSkip~=false
  end)
  if ok and type(old)=='function'then prior=old;table.insert(app.restoreCallbacks,function()hookfunction(originalSkip,old)end)end
 end
 local toggleSkip=liveUI.ToggleAutoSkip
 if type(hookfunction)=='function'then
  local previous
  local ok,prior=pcall(hookfunction,toggleSkip,function()
   if not app.dead and Defs.HasPass(state,'autoskip')then
    settings.previewSkip=settings.previewSkip==false;state.opts=state.opts or{};state.opts.skipSummon=settings.previewSkip
    save(true);app:syncPassViews();return
   end
   return previous()
  end)
  if ok and type(prior)=='function'then previous=prior;table.insert(app.restoreCallbacks,function()hookfunction(toggleSkip,prior)end)end
 end
 local elapsed=0
 table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)
  elapsed+=dt;if elapsed<.2 then return end;elapsed=0;app:syncPassViews()
 end))
 table.insert(app.restoreCallbacks,function()
  releaseSpeed();if hudRefs.drawVip then hudRefs.drawVip(Defs.VipLevel(ctx.data()))end
  for node,entry in pairs(skipLabels)do entry.connection:Disconnect();if node.Parent then node.Text=entry.text end end
 end)
 app.previewSpeedButton=function()return speedRoot end
 app.speedPreviewStatus=function()return {speed=clock.speed,rate=clock.k,selected=settings.previewSpeed,taps=app.metrics.speedTaps or 0,pass=speedEnabled()}end
 app:syncPassViews()
end)()

-- Adapt native roster entries; native rows render fighter faces and every VIP badge.
;(function()
 local roster=require(clientModule('PlayersUI'))
 local secrets={}
 for key,def in pairs(Defs.Chars)do if(def.born and not def.divine)or def.rarity==5 then table.insert(secrets,key)end end
 table.sort(secrets);assert(#secrets>0,'Secret roster portraits unavailable')
 local function profileKey(name)
  return tostring(name or''):match('^%s*(.-)%s*$'):gsub('^@+',''):lower()
 end
 local function cleanProfile(profile)
  if type(profile)~='table'or not table.find(secrets,profile.fav)then return end
  local result={fav=profile.fav}
  for _,field in ipairs({'level','power','vipLevel'})do
   local value=profile[field]
   if type(value)~='number'or value~=value or math.abs(value)==math.huge then return end
   result[field]=math.floor(value)
  end
  if result.level<1 or result.level>9999 or result.power<0 or result.power>1e12 or result.vipLevel<0 or result.vipLevel>4 then return end
  return result
 end
 -- Save only validated profile fields, never player objects or runtime UI state.
 local savedProfiles={}
 for name,entry in pairs(type(settings.botProfiles)=='table'and settings.botProfiles or{})do
  local key=profileKey(name)
  local profile=type(entry)=='table'and cleanProfile(entry.profile)
  if key~=''and profile then savedProfiles[key]={name=key,profile=profile}end
 end
 settings.botProfiles=savedProfiles
 function app:rememberBotProfile(bot)
  local key=profileKey(bot.name);local profile=cleanProfile(bot.profile)
  assert(key~=''and profile,'Invalid bot profile')
  bot.profileForgotten=nil;settings.botProfiles[key]={name=key,profile=profile}
  if self:isBotActive(bot)then self:saveJoinedBots()else save(true)end
 end
 function app:savedBotProfiles()
  local list={}
  for _,entry in pairs(settings.botProfiles)do table.insert(list,copied(entry))end
  table.sort(list,function(a,b)return a.name<b.name end)
  return list
 end
 function app:forgetBotProfile(name)
  local key=profileKey(name)
  if not settings.botProfiles[key]then return false end
  settings.botProfiles[key]=nil
  for _,bot in ipairs(self:activeBots())do if profileKey(bot.name)==key then bot.profileForgotten=true end end
  self:saveJoinedBots();save(true);return true
 end
 if carriedBot and cleanProfile(carriedBot.profile)then
  if not settings.botProfiles[profileKey(carriedBot.name)]then app:rememberBotProfile(carriedBot)end
  if settings.joinedBots==nil then settings.joinedBots={{name=carriedBot.name,profile=carriedBot.profile}}end
 end
 carriedBot=nil
 function app:restoreJoinedBots()
  local entries=copied(type(settings.joinedBots)=='table'and settings.joinedBots or{});local selected=settings.partner
  for _,entry in ipairs(entries)do
   if type(entry)=='string'then entry={name=entry}end
   if type(entry)=='table'and type(entry.name)=='string'and profileKey(entry.name)~=''then
    local profile=cleanProfile(entry.profile);self:spawnBot(entry.name,true,profile and{profile=profile,forgotten=entry.forgotten}or nil)
   end
  end
  local bot=self:findBot(selected);if bot then self:selectBot(bot)end
 end
 function app:randomBotProfile()
  local level=math.random(90,170)
  local t=math.clamp((level-90)/80+(math.random()-.5)*.16,0,1)
  local vipRoll=math.random(1,40)
  return {fav=secrets[math.random(1,#secrets)],level=level,power=math.floor((110100+190100*t)/100+.5)*100,vipLevel=vipRoll<=12 and 0 or math.ceil((vipRoll-12)/7)}
 end
 function app:buildBotProfile(bot,edit)
  local saved=settings.botProfiles[profileKey(bot.name)]
  if saved and not edit then bot.profile=copied(saved.profile);return bot.profile end
  if settings.botRandomProfile then bot.profile=self:randomBotProfile()
  else bot.profile={fav=bot.profile and bot.profile.fav or secrets[math.random(1,#secrets)],level=settings.botManualLevel or 120,power=settings.botManualPower or 180000,vipLevel=bot.profile and bot.profile.vipLevel or 0}end
  self:rememberBotProfile(bot)
  return bot.profile
 end
 function app:setBotRoster(on)
  if not on and self.collapseBotRoster then self:collapseBotRoster()end
  settings.botRosterEnabled=on==true;save(true);self:refreshPlayersRoster();return settings.botRosterEnabled
 end
 function app:setBotRandom(on)
  settings.botRandomProfile=on==true
  save(true);self:refreshPlayersRoster();return settings.botRandomProfile
 end
 function app:setBotManual(level,power)
  local raw=tostring(power):lower():gsub('[,%s]','');local scale=raw:match('k$')and 1000 or raw:match('m$')and 1000000 or 1
  local value=tonumber((raw:gsub('[km]$','')))
  level=tonumber(level);assert(level and value and level==level and value==value,'Enter a valid Level and Power')
  settings.botManualLevel=math.clamp(math.floor(level),1,9999);settings.botManualPower=math.clamp(math.floor(value*scale+.5),0,1e12)
  if self.bot and not settings.botRandomProfile then self:buildBotProfile(self.bot,true)end
  save(true);self:refreshPlayersRoster()
 end
 function app:rosterEntries(entries)
  self.metrics.rosterCalls=(self.metrics.rosterCalls or 0)+1
  local list={}
  for _,entry in ipairs(entries)do
   local row=table.clone(entry)
   if row.id==player.UserId then
    row.vip=Defs.HasPass(state,'vip');row.vipLevel=Defs.VipLevel(state)
    if settings.syncRosterPower and type(settings.hud.power)=='number'then row.power=settings.hud.power end
   end
   table.insert(list,row)
  end
  for _,bot in ipairs(self:activeBots())do
  if settings.botRosterEnabled then
   local profile=bot.profile or self:buildBotProfile(bot)
   local vip=math.clamp(math.floor(profile.vipLevel or 0),0,4)
   table.insert(list,{p=bot.player,id=bot.id,name=bot.name,fav=profile.fav,favEvo=false,level=profile.level,power=profile.power,vip=vip>0,vipLevel=vip,me=false,duel=false,sovereign=false})
  end
  end
  self.metrics.rosterCount=#list
  return list
 end
 local seen={}
 local function findList(fn,depth)
  if type(fn)~='function'or seen[fn]or depth>4 then return end;seen[fn]=true
  if debug.info(fn,'n')=='ListPlayers'then return fn end
  for _,value in pairs(debug.getupvalues(fn))do local result=findList(value,depth+1);if result then return result end end
 end
 local target=findList(roster.Refresh,0);assert(target,'Native Players roster adapter unavailable')
 local previous
 previous=hookfunction(target,function()
  local list=previous()
  return app.dead and list or app:rosterEntries(list)
 end)
 local function callRoster(fn)
  local identity=type(getthreadidentity)=='function'and getthreadidentity()
  local scoped=identity and type(setthreadidentity)=='function'
  if scoped then setthreadidentity(2)end
  local ok,result=pcall(fn)
  if scoped then setthreadidentity(identity)end
  if not ok then error(result,0)end
  return result
 end
 -- Input events otherwise inherit the executor identity which created the native
 -- screen. Vide rebuilds rows synchronously here and its lazy VipBadge require
 -- must run with the same identity as a normal game UI event.
 local rosterInputs={}
 local function restoreInput(fn,record)
  hookfunction(fn,record.original);rosterInputs[fn]=nil
 end
 local function bindRosterInputs()
  for fn,record in pairs(rosterInputs)do if not record.button:IsDescendantOf(player.PlayerGui)then restoreInput(fn,record)end end
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  if not drop then return end
  for _,button in ipairs(drop:GetDescendants())do
   if button:IsA('GuiButton')then
    for _,connection in ipairs(getconnections(button.Activated))do
     local fn=connection.Function
     if fn and not rosterInputs[fn]and tostring(debug.info(fn,'s')):find('PlayersUI',1,true)then
      local original
      original=hookfunction(fn,function(...)
       local args=table.pack(...)
       return callRoster(function()return original(table.unpack(args,1,args.n))end)
      end)
      rosterInputs[fn]={button=button,original=original}
     end
    end
   end
  end
 end
 function app:refreshPlayersRoster()if not self.dead then callRoster(roster.Refresh);bindRosterInputs()end end
 function app:openPlayersRoster()
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  if drop and drop.Visible then callRoster(roster.Refresh)else callRoster(roster.Toggle)end
  bindRosterInputs()
 end
 function app:collapseBotRoster(force)
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  local row=self.bot and drop and drop:FindFirstChild('Player_'..self.bot.id,true)
  if drop and drop.Visible and(force or row and row:FindFirstChild('Actions',true))then
   callRoster(roster.Close);callRoster(roster.Toggle)
  end
 end
 function app:setRosterPowerSync(on)
  settings.syncRosterPower=on==true;save(true);self:refreshPlayersRoster();return settings.syncRosterPower
 end
 local actions=nativeConstant(clientModule('PlayersUI'),function(t)return type(rawget(t,'trade'))=='function'and type(rawget(t,'challenge'))=='function'end)
 assert(actions,'Native roster actions unavailable')
 local function route(original,handler)
  local prior
  prior=hookfunction(original,function(id,...)
   if not app.dead and type(id)=='number'and id<0 then local bot=app:botById(id);if bot then app:selectBot(bot);return handler(bot,...)end;return end
   return prior(id,...)
  end)
  table.insert(app.restoreCallbacks,function()hookfunction(original,prior)end)
 end
 function app:requestBotTrade()
  local bot=assert(self.bot,'Join the local bot first')
  if self.tradeState()then tell('A trade is already open');return false end
  if self.pendingBotTradeRequest and self.pendingBotTradeRequest.bot==bot then return false end
  local ticket={bot=bot,at=os.clock()+3};self.pendingBotTradeRequest=ticket
  self.lastBotTradeToast='ASKED '..string.upper(bot.name)..' TO TRADE - WAITING FOR AN ANSWER'
  require(clientModule('UI')).Toast(self.lastBotTradeToast,Kit.C.cyan)
  task.delay(3,function()
   if self.dead or not self:isBotActive(bot)or self.pendingBotTradeRequest~=ticket then return end
   self.pendingBotTradeRequest=nil
   if not self.tradeState()then self:openTrade(bot.name)end
  end)
  return true
 end
 route(actions.trade,function()return app:requestBotTrade()end)
 local function profileInfo(bot)
  local p=bot.profile
  tell('@'..bot.name..' · LV '..p.level..' · POWER '..Kit.short(p.power)..((p.vipLevel or 0)>0 and' · VIP '..p.vipLevel or''))
 end
 route(actions.challenge,function(bot)profileInfo(bot)end)
 if type(roster.Inspect)=='function'then route(roster.Inspect,profileInfo)end
 local elapsed=0
 local inputQueued=false
 table.insert(app.connections,ctx.hud.DescendantAdded:Connect(function(n)
  if inputQueued or not n:IsA('GuiButton')then return end
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  if not drop or not n:IsDescendantOf(drop)then return end
  inputQueued=true;task.defer(function()inputQueued=false;if not app.dead then bindRosterInputs()end end)
 end))
 table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)
  elapsed+=dt;if elapsed<.5 then return end;elapsed=0;app:refreshPlayersRoster()
 end))
 table.insert(app.restoreCallbacks,function()
  for fn,record in pairs(rosterInputs)do restoreInput(fn,record)end
  hookfunction(target,previous);callRoster(roster.Refresh)
 end)
 app:refreshPlayersRoster()
end)()

function render()
 rememberScroll()
 app.renderedKey=category..':'..subtype
 page:ClearAllChildren()
 for i,name in ipairs(tabNames)do if tabs[i]then tabs[i].BackgroundColor3=category==name and blue or surface end end
 if category=='Shop'then shopPage();return end
 if category=='Dupe'then dupePage();return end
 if category=='Trade'then tradePage();return end
 if category=='More'then hudPage();return end
 local search=box(page,query,0,0,W,32)
 search.PlaceholderText=category=='Units'and'Search unit...'or'Search...'
 search.FocusLost:Connect(function()
  if search.Text~=query then query=search.Text;selected='';scrolls[category..':'..subtype]=Vector2.zero;render()end
 end)
 local types=category=='Units'and{'All','Div','Sec','Myth','Leg','Epic'}or{'Pet','Charm','Gear','Item','Skin'}
 local step=(W+5)/#types
 for i,name in ipairs(types)do
  button(page,name,(i-1)*step,42,step-5,28,function()
   rememberScroll()
   if category=='Units'then rarity=({0,6,5,4,3,2})[i]else subtype=({'Pet','Charm','Gear','Item','UnitSkin'})[i]end
   selected='';render()
  end,category~='Units'and subtype==({'Pet','Charm','Gear','Item','UnitSkin'})[i]and blue or nil)
 end
 local listH=layout=='Mini'and 156 or 196
 if category=='Items'and subtype=='Gear'then listH=layout=='Mini'and 104 or 128 end
 local list=make('ScrollingFrame',page,{Name='Catalog',Position=UDim2.fromOffset(0,80),Size=UDim2.fromOffset(W,listH),BackgroundTransparency=1,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),ScrollBarThickness=4})
 make('UIListLayout',list,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
 local all=rows()
 if selected==''and all[1]then selected=all[1].key end
 local chosen
 for _,row in ipairs(all)do if row.key==selected then chosen=row;break end end
 local pageKey=category..':'..subtype..':'..rarity..':'..query
 local totalPages=math.max(1,math.ceil(#all/16))
 local currentPage=math.clamp(catalogPages[pageKey]or 1,1,totalPages)
 catalogPages[pageKey]=currentPage
 for index=(currentPage-1)*16+1,math.min(#all,currentPage*16)do
  local row=all[index]
  if row.key==selected then chosen=row end
  local card=make('Frame',list,{Name='Row_'..row.key,LayoutOrder=index,Size=UDim2.new(1,-7,0,58),BackgroundColor3=selected==row.key and Color3.fromRGB(47,36,77)or surface})
  round(card)
  local ok,err=pcall(function()
   catalogIcon(card,category=='Units'and'Units'or subtype,row.key,48,UDim2.fromOffset(3,5))
  end)
  if not ok then table.insert(app.errors,'Icon '..row.key..': '..tostring(err))end
  text(card,row.name,58,4,W-146,28,12)
  local sub=text(card,row.rarity>0 and rarityName(row.rarity,category=='Units'and'Unit'or subtype)or(row.def.category or'Inventory'),58,34,W-146,17,10);sub.TextColor3=muted
  button(card,'Select',W-81,12,66,32,function()selected=row.key;render()end,selected==row.key and blue or nil)
 end
 local scroll=scrolls[category..':'..subtype]
 if scroll then list.CanvasPosition=scroll end
 button(page,'<',0,listH+84,32,28,function()catalogPages[pageKey]=math.max(1,currentPage-1);render()end)
 text(page,currentPage..' / '..totalPages..' · '..#all..' items',42,listH+84,W-84,28,11)
 button(page,'>',W-32,listH+84,32,28,function()catalogPages[pageKey]=math.min(totalPages,currentPage+1);render()end)
 if chosen then
  local detail=make('ScrollingFrame',page,{Name='Selection',Size=UDim2.fromOffset(W,panelH-130-listH-122),Position=UDim2.fromOffset(0,listH+122),BackgroundColor3=Color3.fromRGB(27,27,41),CanvasSize=UDim2.new(),ScrollBarThickness=4,BorderSizePixel=0})
  round(detail);selection(detail,chosen)
  local key='detail:'..category..':'..subtype..':'..selected;detail:SetAttribute('CatalogPixelScrollKey',key)
  if scrolls[key]then detail.CanvasPosition=scrolls[key]end
 end
 tell(#all..' entries · '..layout)
end
for i,name in ipairs(tabNames)do
 tabs[i]=button(panel,name,0,60,80,30,function()rememberScroll();category=name;selected='';rarity=0;query='';render()end)
end
function app:close()
 if self.dead then return end;self:checkpoint();self.dead=true
 pcall(native.Event,'closed',{msg='Local trade closed'})
 for _,c in ipairs(self.connections)do c:Disconnect()end
 for i=#self.restoreCallbacks,1,-1 do pcall(self.restoreCallbacks[i])end
 self.hudPinned={};for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end
 restorePets()
 if self.friendChip then self.friendChip:Destroy()end
 if self.nativeJoinSource then self.nativeJoinSource:Destroy()end
 for _,e in pairs(events)do e:Destroy()end
 for _,n in ipairs(nativeHud:GetChildren())do Kit.isOngoing[n]=nil end
 gui:Destroy();nativeGui:Destroy()
 if env.APLPreview==self then env.APLPreview=nil end
end
gui.Destroying:Connect(function()app:close()end)
app.render=render;app.rows=rows;app.toggle=toggle
app.navigate=function(cat,sub)rememberScroll();category=cat;subtype=sub=='PetSkin'and'Charm'or sub or subtype;selected='';query='';rarity=0;render()end
app.drawBag=function()openNative('Item')end
for key,value in pairs(settings.hud or{})do pcall(app.applyHUD,app,key,value)end
app:installRoutes()
app:restoreJoinedBots()
app:setLayout(layout)
if settings.patch.petId~=nil or settings.patch.petSkinOn or settings.patch.petSkinHide then task.defer(updatePetView)end
return app

end
local ok,result=xpcall(startCatalog,debug.traceback)
if not ok then
 local failed=getgenv().APLPreview
 if failed and type(failed.abort)=='function'then failed:abort()end
 error('Catalog Pixel startup failed: '..tostring(result),0)
end
return result
