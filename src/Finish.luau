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
