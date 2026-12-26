-- Own controller over a saved native layout; no TradeUI module is required.
local function createTradeBackup(w)
 -- TRADE_LAYOUT_ARCHIVE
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
