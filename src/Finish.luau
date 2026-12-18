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
 local types=category=='Units'and{'All','Div','Sec','Myth','Leg','Epic'}or{'Pet','Skin','Gear','Item'}
 local step=(W+5)/#types
 for i,name in ipairs(types)do
  button(page,name,(i-1)*step,42,step-5,28,function()
   rememberScroll()
   if category=='Units'then rarity=({0,6,5,4,3,2})[i]else subtype=({'Pet','PetSkin','Gear','Item'})[i]end
   selected='';render()
  end,category~='Units'and subtype==({'Pet','PetSkin','Gear','Item'})[i]and blue or nil)
 end
 local listH=layout=='Mini'and 156 or 196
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
   if category=='Units'then ctx.sprite(card,row.key,row.def.born==true,{skin=Defs.SkinShown(state,row.key)or false,Size=UDim2.fromOffset(46,48),Position=UDim2.fromOffset(3,4)})
   elseif subtype=='Gear'then Kit.gearCell(card,{t=row.key,r=row.def.r,l=0,s=Equip.Perfect(row.key)},{size=48,ZIndex=3,Position=UDim2.fromOffset(3,5)})
   elseif subtype=='Pet'then
    local cell=initNative('PetsUI').Cell(card,{k=row.key,s=Pets.CleanRoll(row.key,{}),st=0},{size=48,ZIndex=3,Position=UDim2.fromOffset(3,5)})
    local grade=cell:FindFirstChild('Grade');if grade then grade:Destroy()end
   elseif subtype=='PetSkin'then make('ImageLabel',card,{BackgroundTransparency=1,Image=require(RS.Client.Assets).Id(Pets.Art('',false,row.key)),ScaleType=Enum.ScaleType.Fit,ResampleMode=Enum.ResamplerMode.Pixelated,Size=UDim2.fromOffset(48,48),Position=UDim2.fromOffset(3,5)})
   else native.Cell(card,'egg',{k=row.key,n=1},{size=48,ZIndex=3})end
  end)
  if not ok then table.insert(app.errors,'Icon '..row.key..': '..tostring(err))end
  text(card,row.name,58,4,W-146,28,12)
  local sub=text(card,rarityName(row.rarity,category=='Units'and'Unit'or subtype),58,34,W-146,17,10);sub.TextColor3=muted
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
 end
 tell(#all..' entries · '..layout)
end
for i,name in ipairs(tabNames)do
 tabs[i]=button(panel,name,0,60,80,30,function()rememberScroll();category=name;selected='';rarity=0;query='';render()end)
end
function app:close()
 if self.dead then return end;self.dead=true;save();flushSave()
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
app.navigate=function(cat,sub)rememberScroll();category=cat;subtype=sub or subtype;selected='';query='';rarity=0;render()end
app.drawBag=function()openNative('Item')end
for key,value in pairs(settings.hud or{})do pcall(app.applyHUD,app,key,value)end
app:installRoutes()
app:setLayout(layout)
if settings.patch.petId~=nil or settings.patch.petSkinOn or settings.patch.petSkinHide then task.defer(updatePetView)end
return app
