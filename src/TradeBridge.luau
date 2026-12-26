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
