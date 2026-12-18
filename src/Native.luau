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
