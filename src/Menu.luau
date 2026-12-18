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
