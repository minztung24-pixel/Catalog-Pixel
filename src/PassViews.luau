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
