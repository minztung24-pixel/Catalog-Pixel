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
native=loadNative('TradeUI');app.native=native;app.tradeRenderer='native';settings.tradeUIMode=nil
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
native.Init(contextFor('TradeUI'));app.initialized.TradeUI=true;initializedModules.TradeUI=native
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
