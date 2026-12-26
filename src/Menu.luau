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
