-- Catalog Pixel local catalog. v2.3.25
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
local app={version='2.3.25',connections={},hudValues={},dead=false,modules={},initialized={},errors={},restoreCallbacks={}}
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
