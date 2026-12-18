-- Anime Pixel Legends local catalog. v2.1.0
local P=game:GetService('Players')
local player=P.LocalPlayer
local RS=game:GetService('ReplicatedStorage')
local H=game:GetService('HttpService')
local input=game:GetService('UserInputService')
assert(game.GameId==10774764208,'Open the supported game before running Catalog Pixel')
local env=getgenv()
if env.APLPreview and type(env.APLPreview.close)=='function'then env.APLPreview:close()end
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
   if type(v)=='table'and v.data and(v.hud or v.units)then return v end
   if type(v)=='function'then local found=scan(v,depth+1);if found then return found end end
  end
 end
 for _,f in pairs(require(module))do local c=scan(f,0);if c then contextCache[module]=c;return c end end
end
local ctx=assert(findContext(RS.Client.TradeUI),'Wait for the game interface to finish loading')
local app={version='2.1.0',connections={},hudValues={},dead=false,modules={},initialized={},errors={},restoreCallbacks={}}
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
local settings={schema=2,patch={},removed={},hud={},partner='',botLevel=50}
local function readSettings(path)
 if type(readfile)~='function'then return end
 local ok,v=pcall(function()return H:JSONDecode(readfile(path))end)
 if ok and type(v)=='table'then return v end
end
local saved=readSettings(settingsPath)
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
local tracked={'owned','lv','evo','dupes','gear','petBag','equip','petIndex','petSkinOn','petSkinHide','petId','petSeq','team','teamSlot','teams','baseForm','favorite','fskin','fskinUn','skin'}
for _,def in pairs(Pets.Stack)do table.insert(tracked,def.field)end
local function same(a,b)
 if type(a)~=type(b)then return false end
 if type(a)~='table'then return a==b end
 for k,v in pairs(a)do if not same(v,b[k])then return false end end
 for k in pairs(b)do if a[k]==nil then return false end end
 return true
end
local function save()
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
 if type(writefile)=='function'then local ok,err=pcall(writefile,settingsPath,H:JSONEncode(settings));if not ok then table.insert(app.errors,tostring(err))end end
end
local function data()return state end
local function syncData()
 -- Rebase local display changes over new server snapshots without dropping spawned copies.
 save()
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
local function rollGear(key,grade,level)
 local def=assert(Equip.Defs[key]);local lo,hi=qualityRange(Equip.Grades,grade)
 local stats={}
 -- One random percentile per piece keeps every stat inside the requested native grade.
 local q=grade=='X'and 1 or lo+(hi-lo)*(.08+math.random()*.84)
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
 state[def.field]=(state[def.field]or 0)+amount(n);save();tell('Added copies to Inventory');return state[def.field]
end
function app:spawnUnit(key,n,level)
 assert(Defs.Chars[key]);n=amount(n)
 if state.owned[key]==nil then state.owned[key]=0;n-=1 end
 state.lv[key]=math.clamp(math.floor(tonumber(level or opts.unitLevel)or 80),1,80)
 state.evo[key]=state.lv[key]>60 or state.evo[key]==true or Defs.Chars[key].born==true
 state.dupes[key]=(state.dupes[key]or 0)+n;save();tell('Spawned in Heroes');return state.dupes[key]
end
function app:add(kind,key,n)
 n=amount(n or opts.amount);local ids={}
 if kind=='Units'then self:spawnUnit(key,n)
 elseif kind=='Gear'then
  for _=1,n do local id='CP_'..H:GenerateGUID(false);state.gear[id]=rollGear(key,opts.quality,opts.gearLevel);table.insert(ids,id)end
 elseif kind=='Pet'then
  for _=1,n do
   local item=rollPet(key,opts.quality,opts.stars,opts.shiny,opts.form)
   local temporary=Pets.Add(state,key,item.s,item.st,item.sh)
   local id='CP_PET_'..H:GenerateGUID(false);state.petBag[id]=state.petBag[temporary];state.petBag[temporary]=nil;table.insert(ids,id)
  end
 elseif kind=='PetSkin'then local def=assert(Pets.Stack['psk_'..key]);state[def.field]=(state[def.field]or 0)+n
 else local def=assert(Pets.Stack[key]);state[def.field]=(state[def.field]or 0)+n end
 save();tell('Added '..n..' '..key);return ids
end
app.data=data;app.settings=settings;app.options=opts;app.rollGear=rollGear;app.rollPet=rollPet;app.syncData=syncData;app.save=save

local archivedToast=[==[{"class":"ImageLabel","children":[{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"UIListLayout","Wraps":false,"Padding":{"v":[0,12],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"UIListLayout","Wraps":false,"Padding":{"v":[0,12],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Vertical","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Top","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"UIListLayout","Wraps":false,"Padding":{"v":[0,0],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"TextLabel","children":[],"props":{"LayoutOrder":1,"TextWrapped":true,"TextStrokeColor3":{"v":[0,0,0],"t":"Color3"},"TextStrokeTransparency":1,"AnchorPoint":{"v":[0,0],"t":"Vector2"},"TextTruncate":{"v":"Enum.TextTruncate.None","t":"EnumItem"},"Visible":true,"ZIndex":1,"TextSize":20,"Size":{"v":[1,0,0,22],"t":"UDim2"},"ClipsDescendants":false,"RichText":false,"BorderSizePixel":1,"TextColor3":{"v":[0.9686274528503418,0.9686274528503418,0.9725490212440491],"t":"Color3"},"BackgroundTransparency":1,"Text":"","TextTransparency":0,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Rotation":0,"Position":{"v":[0,0,0,0],"t":"UDim2"},"Name":"ToastTitle","TextXAlignment":{"v":"Enum.TextXAlignment.Left","t":"EnumItem"},"FontFace":{"v":["rbxasset://fonts/families/BuilderSans.json","Enum.FontWeight.Bold","Enum.FontStyle.Normal"],"t":"Font"},"TextYAlignment":{"v":"Enum.TextYAlignment.Center","t":"EnumItem"},"TextScaled":false,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"}}}],"props":{"LayoutOrder":2,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":1,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastTextFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,-48,0,22],"t":"UDim2"}}},{"class":"Frame","children":[{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.Name","t":"EnumItem"},"Name":"ListLayout","Wraps":false,"Padding":{"v":[0,6],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"Frame","children":[{"class":"UIPadding","children":[],"props":{"PaddingTop":{"v":[0,3],"t":"UDim"},"Name":"Padding","PaddingBottom":{"v":[0,3],"t":"UDim"},"PaddingLeft":{"v":[0,3],"t":"UDim"},"PaddingRight":{"v":[0,3],"t":"UDim"}}},{"class":"UIListLayout","children":[],"props":{"FillDirection":{"v":"Enum.FillDirection.Horizontal","t":"EnumItem"},"HorizontalAlignment":{"v":"Enum.HorizontalAlignment.Left","t":"EnumItem"},"VerticalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"},"VerticalAlignment":{"v":"Enum.VerticalAlignment.Center","t":"EnumItem"},"SortOrder":{"v":"Enum.SortOrder.LayoutOrder","t":"EnumItem"},"Name":"ListLayout","Wraps":false,"Padding":{"v":[0,-9],"t":"UDim"},"ItemLineAlignment":{"v":"Enum.ItemLineAlignment.Automatic","t":"EnumItem"},"HorizontalFlex":{"v":"Enum.UIFlexAlignment.None","t":"EnumItem"}}},{"class":"ImageLabel","children":[{"class":"UICorner","children":[],"props":{"Name":"Corner","CornerRadius":{"v":[0,50],"t":"UDim"}}},{"class":"UIStroke","children":[],"props":{"Thickness":3,"Transparency":0,"Name":"Stroke","Color":{"v":[0.125490203499794,0.13333334028720857,0.15294118225574494],"t":"Color3"},"LineJoinMode":{"v":"Enum.LineJoinMode.Round","t":"EnumItem"},"ApplyStrokeMode":{"v":"Enum.ApplyStrokeMode.Border","t":"EnumItem"}}},{"class":"Frame","children":[{"class":"UICorner","children":[],"props":{"Name":"Corner","CornerRadius":{"v":[0,50],"t":"UDim"}}},{"class":"UIStroke","children":[],"props":{"Thickness":1,"Transparency":0,"Name":"Stroke","Color":{"v":[0.20000000298023225,0.37254902720451357,1],"t":"Color3"},"LineJoinMode":{"v":"Enum.LineJoinMode.Round","t":"EnumItem"},"ApplyStrokeMode":{"v":"Enum.ApplyStrokeMode.Border","t":"EnumItem"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":1,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"emphasisBorder","Position":{"v":[0,-1,0,-1],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":3,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,2,1,2],"t":"UDim2"}}}],"props":{"Visible":true,"ImageTransparency":0,"AnchorPoint":{"v":[0,0],"t":"Vector2"},"Image":"rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150","ImageRectSize":{"v":[0,0],"t":"Vector2"},"ZIndex":2,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[0,36,0,36],"t":"UDim2"},"ScaleType":{"v":"Enum.ScaleType.Stretch","t":"EnumItem"},"ClipsDescendants":false,"ResampleMode":{"v":"Enum.ResamplerMode.Default","t":"EnumItem"},"LayoutOrder":1,"ImageColor3":{"v":[1,1,1],"t":"Color3"},"SliceCenter":{"v":[0,0,0,0],"t":"Rect"},"Rotation":0,"ImageRectOffset":{"v":[0,0],"t":"Vector2"},"Name":"Face_1","Position":{"v":[0,0,0,0],"t":"UDim2"},"SliceScale":1,"BackgroundTransparency":0,"BorderSizePixel":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"Faces","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.XY","t":"EnumItem"},"Size":{"v":[0,0,0,0],"t":"UDim2"}}}],"props":{"LayoutOrder":1,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"FacesFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.XY","t":"EnumItem"},"Size":{"v":[0,0,0,0],"t":"UDim2"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastIcon","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[0,36,0,36],"t":"UDim2"}}}],"props":{"LayoutOrder":1,"ClipsDescendants":false,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastMessageFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,0,1,0],"t":"UDim2"}}},{"class":"UIPadding","children":[],"props":{"PaddingTop":{"v":[0,12],"t":"UDim"},"Name":"UIPadding","PaddingBottom":{"v":[0,12],"t":"UDim"},"PaddingLeft":{"v":[0,12],"t":"UDim"},"PaddingRight":{"v":[0,12],"t":"UDim"}}}],"props":{"LayoutOrder":0,"ClipsDescendants":true,"Visible":true,"BorderSizePixel":0,"BackgroundTransparency":1,"Rotation":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"},"Name":"ToastFrame","Position":{"v":[0,0,0,0],"t":"UDim2"},"AnchorPoint":{"v":[0,0],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,0,1,0],"t":"UDim2"}}},{"class":"UIScale","children":[],"props":{"Name":"Scaler","Scale":1}}],"props":{"Visible":true,"ImageTransparency":0,"AnchorPoint":{"v":[0.5,0.5],"t":"Vector2"},"Image":"rbxasset://LuaPackages/Packages/_Index/FoundationImages/FoundationImages/SpriteSheets/img_set_1x_3.png","ImageRectSize":{"v":[21,21],"t":"Vector2"},"ZIndex":1,"AutomaticSize":{"v":"Enum.AutomaticSize.None","t":"EnumItem"},"Size":{"v":[1,0,1,0],"t":"UDim2"},"ScaleType":{"v":"Enum.ScaleType.Slice","t":"EnumItem"},"ClipsDescendants":false,"ResampleMode":{"v":"Enum.ResamplerMode.Default","t":"EnumItem"},"LayoutOrder":1,"ImageColor3":{"v":[0.15294118225574494,0.16078431904315949,0.1882352977991104],"t":"Color3"},"SliceCenter":{"v":[10,10,11,11],"t":"Rect"},"Rotation":0,"ImageRectOffset":{"v":[490,168],"t":"Vector2"},"Name":"Toast","Position":{"v":[0.5,0,0.5,0],"t":"UDim2"},"SliceScale":1,"BackgroundTransparency":1,"BorderSizePixel":0,"BackgroundColor3":{"v":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"t":"Color3"}}}]==]
if not app.nativeJoinSource and archivedToast then
 local function enum(s)
  local kind,item=s:match('^Enum%.([%w_]+)%.([%w_]+)$')
  return kind and Enum[kind][item]or nil
 end
 local function decode(v)
  if type(v)~='table'then return v end
  local a=v.v
  if v.t=='Color3'then return Color3.new(unpack(a))
  elseif v.t=='UDim'then return UDim.new(unpack(a))
  elseif v.t=='UDim2'then return UDim2.new(unpack(a))
  elseif v.t=='Vector2'then return Vector2.new(unpack(a))
  elseif v.t=='Rect'then return Rect.new(unpack(a))
  elseif v.t=='EnumItem'then return enum(a)
  elseif v.t=='Font'then return Font.new(a[1],enum(a[2]),enum(a[3]))end
 end
 local function restore(row)
  local n=Instance.new(row.class)
  for k,v in pairs(row.props)do n[k]=decode(v)end
  for _,child in ipairs(row.children)do restore(child).Parent=n end
  return n
 end
 local ok,source=pcall(function()return restore(H:JSONDecode(archivedToast))end)
 if ok then app.nativeJoinSource=source;app.archivedJoinTemplate=true else table.insert(app.errors,'Toast template: '..tostring(source))end
end

assert(type(decompile)=='function','Catalog Pixel requires native interface inspection support')
local native,Kit
local tradeState
local closeWindows,openNative,refreshNative,updatePetView,openCosmetics
local localCall
local events={}
local fakeNet={}
function fakeNet.Func(name)return {InvokeServer=function(_,...)return localCall(name,...)end}end
function fakeNet.Event(name)
 if not events[name]then events[name]=Instance.new('BindableEvent')end
 return {OnClientEvent=events[name].Event,FireServer=function(_,...)return localCall(name,...)end}
end
local loadNative
local realMeta=require(RS.Shared.Meta)
local displayMeta=table.clone(realMeta)
local function statsData(d)
 local s=table.clone(d);local real=ctx.data()
 for _,k in ipairs({'gear','equip','petBag','petId','petSkinOn','petSkinHide'})do s[k]=real[k]end
 return s
end
for _,name in ipairs({'FighterStats','TeamPower','TeamBonusOf','TeamBonuses','GearBonus'})do
 displayMeta[name]=function(d,...)return realMeta[name](statsData(d),...)end
end
app.statsForHero=displayMeta.FighterStats
local function sandboxRequire(module)
 if module==RS.Shared.Net then return fakeNet end
 if module==RS.Shared.Meta then return displayMeta end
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
 c.sprite=function(parent,key,evo,options)
  options=table.clone(options or{})
  if options.skin==nil then options.skin=Defs.SkinShown(state,key)or false end
  return ctx.sprite(parent,key,evo,options)
 end
 c.hud=nativeHud;c.gui=nativeGui;c.hudScale=nativeScale
 c.hudRefs={heroesDots={}}
 c.data=data;c.closeAll=closeWindows;c.toast=tell;c.refresh=function()if refreshNative then refreshNative()end end
 c.openTeam=function()openNative('Units')end;c.openPets=function()openNative('Pet')end
 c.openBag=function()openNative('Item')end;c.openSmith=function()openNative('Gear')end
 c.openDetail=function(key)loadNative('TeamUI').OpenDetail(key)end
 c.openRoll=function()tell('Use the local catalog to add copies')end
 c.openCosmetics=function(key)openCosmetics(key)end
 for _,k in ipairs({'hatch','openWbBag','openCrests','openRaid','openRush','buyPass'})do c[k]=function()tell('This action is outside the local catalog')end end
 c.wearSkin=function(key,unit)return localCall('Pet','fskin',key,unit or Defs.FighterSkins[key].char)end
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
 app.navigationCount=(app.navigationCount or 0)+1
 syncData()
 if kind=='Units'then initNative('LevelUI');initNative('BondUI');initNative('SkillUI');initNative('Menus');initNative('TeamUI').Open()
 elseif kind=='Pet'then initNative('PetsUI').Open(key)
 elseif kind=='PetSkin'then initNative('PetsUI').Open(nil,nil,'skins')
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
 if snap and Pets.SkinHidden(state,state.petId)then snap.skin=nil end
 if snap then snap.id=tostring(state.petId)..':'..tostring(snap.form)..':'..tostring(snap.skin)..':'..tostring(snap.hide);petView.Set(snap,true)else petView.Clear()end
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
local tradeEpoch=0
local function finishIfReady()
 if not tradeState or not(tradeState.youReady and tradeState.themReady)then return end
 local session=tradeState;tradeEpoch+=1;local token=tradeEpoch
 session.countdown=3;native.Show(session)
 task.delay(3,function()
  if app.dead or tradeState~=session or token~=tradeEpoch or not(session.youReady and session.themReady)then return end
  local got=copied(session.them)
  tradeState=nil;tradeEpoch+=1;app.lastTradeDone=true
  native.Event('done',{got=got})
 end)
end
local function refreshTrade()
 tradeEpoch+=1
 if tradeState then tradeState.countdown=nil;native.Show(tradeState);finishIfReady()end
end
function app:openTrade(name)
 self.lastTradeDone=false
 settings.partner=tostring(name or settings.partner):match('^%s*(.-)%s*$');save()
 tradeState={partner=settings.partner~=''and settings.partner or'Local Bot',you=empty(),them=empty(),youReady=false,themReady=false}
 native.Show(tradeState);return tradeState
end
function app:partnerReady()if tradeState then tradeState.themReady=not tradeState.themReady;refreshTrade()end end
local function tradeCall(action,kind,id,count)
 if action=='yes'then
  local session=app:openTrade(settings.partner)
  task.delay(2,function()if not app.dead and tradeState==session then session.themReady=true;refreshTrade()end end)
  return {ok=true}
 end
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
  elseif action=='skin'then local ok,msg=Pets.SkinWear(state,a,b);if not ok then return {ok=false,msg=msg}end;updatePetView()
  elseif action=='skinoff'then Pets.SkinOff(state,a);updatePetView()
  elseif action=='skinvis'then Pets.SkinHide(state,a,b);updatePetView()
  elseif action=='fskin'then local ok,msg,used=Pets.FSkinWear(state,a,b);if not ok then return {ok=false,msg=msg}end;save();if app.updateUnitVisuals then app:updateUnitVisuals()end;refreshNative();return {ok=true,used=used}
  elseif action=='fskinoff'then Pets.FSkinOff(state,a);if app.updateUnitVisuals then app:updateUnitVisuals()end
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
 save();task.defer(refreshNative);return {ok=true}
end
function app:inviteBot()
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
app.openNative=openNative;app.refreshNative=refreshNative;app.localCall=localCall;app.tradeState=function()return tradeState end
app.restorePets=restorePets;app.nativeHud=nativeHud;app.initNative=initNative

-- One local display model is shared by game shortcuts and the catalog.
local liveUI=require(RS.Client.UI)
local routes={
 InventoryUI={Open=function(key)return openNative('Item',key)end},
 PetsUI={Open=function(id,egg,tab)
  syncData();return initNative('PetsUI').Open(id,egg,tab)
 end,Equip=function(id)return initNative('PetsUI').Equip(id)end},
 Menus={OpenGear=function()return openNative('Gear')end,PickGear=function(...)initNative('Menus').PickGear(...)end},
 TeamUI={Open=function()return openNative('Units')end,OpenDetail=function(key,...)
  openNative('Units');return initNative('TeamUI').OpenDetail(key,...)
 end},
 UI={OpenCosmetics=function(key)return openCosmetics(key)end}
}
function app:installRoutes()
 for name,entries in pairs(routes)do
  local live=require(RS.Client[name])
  findContext(RS.Client[name])
  for key,callback in pairs(entries)do
   local original=live[key]
   if type(hookfunction)=='function'and type(original)=='function'then
    local ok,previous=pcall(hookfunction,original,callback)
    if ok and type(previous)=='function'then
     self.capturedRoutes=self.capturedRoutes or{};self.capturedRoutes[name..'.'..key]=true
     table.insert(self.restoreCallbacks,function()hookfunction(original,previous)end)
    end
   end
   live[key]=callback
   table.insert(self.restoreCallbacks,function()if live[key]==callback then live[key]=original end end)
  end
 end
 local disconnect=require(RS.Client.PlayerData).Changed(function()
  if app.dead or app.rebasePending then return end
  app.rebasePending=true
  task.defer(function()
   app.rebasePending=false;if app.dead then return end
   syncData();refreshNative()
  end)
 end)
 if type(disconnect)=='function'then table.insert(self.restoreCallbacks,disconnect)end
end
local cosmetics
local function buildCosmetics()
 if cosmetics then return cosmetics end
 initNative('LevelUI');initNative('BondUI');initNative('SkillUI');initNative('Menus');initNative('TeamUI')
 local source=decompile(RS.Client.UI)
 local start=assert(source:find('local u916 = nil;',1,true),'Native cosmetic layout changed')
 local stop=assert(source:find('function u1.PassBought',start,true),'Native cosmetic boundary changed')
 local part=source:sub(start,stop-1)..'\nreturn u1'
 part=part:gsub(':%s*function([,%)])',': any%1')
 local module={RebuildCards=function()app:updateUnitVisuals()end}
 local scope=setmetatable({u1=module,u7=state,u3=nativeHud,Defs=Defs,Pets=Pets,UIKit=Kit,
  C=Kit.C,new=Kit.new,label=Kit.label,button=Kit.button,Assets=require(RS.Client.Assets),
  sprite=contextFor('TeamUI').sprite,toast=tell,Net=fakeNet,Audio=require(RS.Client.Audio),
  PlayerData={WaitForReplyData=function()end},TeamUI=app.modules.TeamUI},{__index=getfenv()})
 local f,e=loadstring(part,'CatalogPixel.Native.Cosmetics');assert(f,e);setfenv(f,scope)
 cosmetics=f();return cosmetics
end
openCosmetics=function(key)syncData();buildCosmetics().OpenCosmetics(key)end
function app:setUnitSkin(key,on)
 state.fskin=state.fskin or{};state.fskinUn=state.fskinUn or{}
 local skin
 for _,id in ipairs(Defs.FighterSkinKeys)do if Defs.FighterSkins[id].char==key then skin=id;break end end
 assert(skin,'No native skin for this unit')
 if on then state.fskinUn[skin]=true;state.fskin[key]=skin else state.fskin[key]=nil end
 save();self:updateUnitVisuals();refreshNative();if cosmetics then cosmetics.RefreshCosmetics()end
 return skin
end
local Field=require(RS.Client.Field)
local originalSkins=setmetatable({},{__mode='k'})
function app:updateUnitVisuals()
 for _,view in pairs(Field.views)do
  local removed=settings.removed.fskin
  local overridden=(settings.patch.fskin or{})[view.key]~=nil or type(removed)=='table'and table.find(removed,view.key)~=nil
  if view.side=='team'and view.root and view.root.Parent and overridden then
   if not originalSkins[view]then originalSkins[view]={skin=view.skin}end
   local selectedSkin=Defs.SkinShown(state,view.key)
   if view.skin~=selectedSkin then view.skin=selectedSkin;Field.SetForm(view,view.evo)end
  elseif originalSkins[view]and view.root and view.root.Parent then
   view.skin=originalSkins[view].skin;Field.SetForm(view,view.evo);originalSkins[view]=nil
  end
 end
end
table.insert(app.restoreCallbacks,function()
 for view,original in pairs(originalSkins)do if view.root and view.root.Parent then view.skin=original.skin;Field.SetForm(view,view.evo)end end
end)
local tickAt=0
table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function()
 if os.clock()-tickAt<.25 then return end;tickAt=os.clock();app:updateUnitVisuals()
 if settings.patch.petId~=nil and not app.petOverride then updatePetView()end
end))
function app:addPetSkin(key,n)return self:add('PetSkin',key,n)end
function app:wearPetSkin(key,id)
 id=id or state.petId;assert(id,'Equip or select a pet first')
 local result=localCall('Pet','skin',key,id);assert(result.ok,result.msg);return result
end
app.openCosmetics=openCosmetics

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
 scale.Scale=math.min(1,(view.Y-36)/panelH,(view.X-24)/width)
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
local subtitle=text(header,'v2.1.0',12,30,130,14,10);subtitle.TextColor3=muted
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
local function rememberScroll()
 local list=page:FindFirstChild('Catalog');if list then scrolls[app.renderedKey or(category..':'..subtype)]=list.CanvasPosition end
end
local modeButton
function app:setLayout(value)
 rememberScroll();layout=value=='Mini'and'Mini'or'Full';settings.layout=layout;save();resize()
 self.layout=layout
 page.Size=UDim2.fromOffset(W,panelH-130);status.Position=UDim2.fromOffset(12,panelH-24);status.Size=UDim2.fromOffset(W,18)
 modeButton.Text=layout=='Mini'and'Full'or'Mini'
 for i,b in ipairs(tabs)do b.Position=UDim2.fromOffset(12+(i-1)*(W+5)/5,60);b.Size=UDim2.fromOffset((W-20)/5,30)end
 if render then render()end
end
modeButton=button(panel,'Mini',0,10,48,32,function()app:setLayout(layout=='Mini'and'Full'or'Mini')end)
modeButton.Position=UDim2.new(1,-150,0,10)
local hide=button(panel,'P',0,10,40,32,toggle);hide.Position=UDim2.new(1,-96,0,10)
local exit=button(panel,'X',0,10,36,32,function()app:close()end,Color3.fromRGB(164,47,72));exit.Position=UDim2.new(1,-48,0,10)
table.insert(app.connections,workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'):Connect(resize))
local function rarityName(n,kind)
 local info=kind=='Gear'and realMeta.GearRarities[n]or kind=='Pet'and Pets.Rarities[n]or kind=='PetSkin'and Pets.SkinRarity[n]or(n==6 and Defs.DivineRarity or n==5 and Defs.SecretRarity or Defs.Rarities[n])
 return type(info)=='table'and info.name or tostring(n)
end
local function rows(kindOverride)
 local kind=kindOverride or(category=='Units'and'Units'or subtype)
 local defs=kind=='Units'and Defs.Chars or kind=='Gear'and Equip.Defs or kind=='Pet'and Pets.Defs or kind=='PetSkin'and Pets.Skins or Pets.Stack
 local list={}
 for key,def in pairs(defs)do if type(def)=='table'and type(key)=='string'then
  local name=def.name or key
  local r=kind=='Units'and(def.born and(def.divine and 6 or 5)or def.rarity)or def.rarity or def.r or 0
  if(rarity==0 or kind~='Units'or r==rarity)and(name..' '..key):lower():find(query:lower(),1,true)then table.insert(list,{key=key,name=name,rarity=r,def=def})end
 end end
 table.sort(list,function(a,b)if a.rarity~=b.rarity then return a.rarity>b.rarity end;return a.name<b.name end)
 return list
end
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
  local function commit()opts[key]=math.clamp(math.floor(tonumber(b.Text)or 1),1,maxValue or 9999);b.Text=tostring(opts[key]);save()end
  b.FocusLost:Connect(commit);return commit
 end
 local function cycle(frame,label,values,get,set,x,w)
  local b;b=button(frame,label..': '..tostring(get()),x,0,w,32,function()local i=table.find(values,get())or 0;set(values[i%#values+1]);save();b.Text=label..': '..tostring(get())end)
  return b
 end
 if kind=='Units'then
  local f,w=line(2,50);local bag=edit(f,'Bag copies','bagAmount',0,w);local spawn=edit(f,'Heroes copies','spawnAmount',w+8,w)
  local l,lw=line(2,50);local level=edit(l,'Level (1–80)','unitLevel',0,lw,80)
  for _,id in ipairs(Defs.FighterSkinKeys)do if Defs.FighterSkins[id].char==row.key then
   button(l,Defs.FighterSkinOn(state,row.key)and'Skin: ON'or'Skin: OFF',lw+8,19,lw,30,function()app:setUnitSkin(row.key,not Defs.FighterSkinOn(state,row.key));render()end);break
  end end
  local a,aw=line(2,36)
  local add=button(a,'Add to Bag',0,0,aw,36,function()bag();app:addUnitCopies(row.key,opts.bagAmount);refreshNative()end,blue)
  if not Pets.UnitStacks[row.key]then add.Text='No Bag item';add.Interactable=false end
  button(a,'Spawn Heroes',aw+8,0,aw,36,function()spawn();level();app:spawnUnit(row.key,opts.spawnAmount,opts.unitLevel);refreshNative()end,blue)
  local o,ow=line(2,34);button(o,'Open Bag',0,0,ow,34,function()openNative('Item')end);button(o,'Open Heroes',ow+8,0,ow,34,function()openNative('Units')end)
 elseif kind=='Pet'then
  if opts.quality=='X'then opts.quality='S'end
  local f,w=line(2,50);local commit=edit(f,'Quantity','amount',0,w)
  cycle(f,'Roll',{'S','A','B','C','D'},function()return opts.quality end,function(v)opts.quality=v end,w+8,w).Position=UDim2.fromOffset(w+8,19)
  local s,sw=line(2,32);cycle(s,'Stars',{0,1,2,3,4,5},function()return opts.stars end,function(v)opts.stars=v end,0,sw)
  cycle(s,'Shiny',{'OFF','ON'},function()return opts.shiny and'ON'or'OFF'end,function(v)opts.shiny=v=='ON'end,sw+8,sw)
  if row.def.shinyForms then
   local f,fw=line(1,36);local forms={'Random',1,2,3,4}
   cycle(f,'Color',forms,function()return opts.form end,function(v)opts.form=v end,0,math.floor(fw*.4))
   for i=1,row.def.shinyForms do
    local b=make('ImageButton',f,{Name='Form'..i,Image=require(RS.Client.Assets).Id(Pets.Art(row.key,i)),BackgroundTransparency=1,ScaleType=Enum.ScaleType.Fit,Position=UDim2.new(.42,((i-1)*fw*.14),0,0),Size=UDim2.fromOffset(fw*.13,36)})
    b.Activated:Connect(function()opts.form=i;save();render()end)
   end
  end
  local a,aw=line(2,34);button(a,'Spawn Pets',0,0,aw,34,function()commit();app:add('Pet',row.key);refreshNative()end,blue);button(a,'Open Pets',aw+8,0,aw,34,function()openNative('Pet')end)
  local t,tw=line(1,32);button(t,'Spawn random pets',0,0,tw,32,function()commit();for _=1,opts.amount do app:add('Pet',Pets.Keys[math.random(#Pets.Keys)],1)end;refreshNative()end)
 elseif kind=='PetSkin'then
  local f,w=line(1,50);local commit=edit(f,'Quantity','amount',0,w)
  local a,aw=line(2,36);button(a,'Add Skin',0,0,aw,36,function()commit();app:addPetSkin(row.key,opts.amount);refreshNative()end,blue)
  button(a,'Wear Skin',aw+8,0,aw,36,function()app:wearPetSkin(row.key);refreshNative()end,blue)
  local o,ow=line(1,34);button(o,'Open Pets / Skins',0,0,ow,34,function()openNative('PetSkin')end)
  local n,nw=line(1,34);text(n,'Wear uses the equipped pet; the native Skins tab lets you pick another pet.',0,0,nw,34,11)
 elseif kind=='Gear'then
  local f,w=line(1,50);local commit=edit(f,'Quantity','amount',0,w)
  local q,qw=line(2,32);cycle(q,'Grade',{'X','S','A','B','C','D'},function()return opts.quality end,function(v)opts.quality=v end,0,qw)
  cycle(q,'Level',{'Base','+10'},function()return opts.gearLevel==10 and'+10'or'Base'end,function(v)opts.gearLevel=v=='+10'and 10 or 0 end,qw+8,qw)
  local a,aw=line(2,36);button(a,'Spawn Gear',0,0,aw,36,function()commit();app:add('Gear',row.key);refreshNative()end,blue);button(a,'Open Gear',aw+8,0,aw,36,function()openNative('Gear')end)
  local n,nw=line(1,34);text(n,'Equip changes the displayed slot. Current combat stats stay unchanged.',0,0,nw,34,11)
 else
  local f,w=line(1,50);local commit=edit(f,'Quantity','amount',0,w)
  local a,aw=line(2,36);button(a,'Add to Bag',0,0,aw,36,function()commit();app:add('Item',row.key);refreshNative()end,blue);button(a,'Open Bag',aw+8,0,aw,36,function()openNative('Item',row.key)end)
 end
 parent.CanvasSize=UDim2.fromOffset(0,y+8)
end
local function friendSource()return ctx.hud:FindFirstChild('FriendBoostChip',true)end
local function readBoost(chip)
 if not chip or not chip.Visible then return 0 end
 for _,n in ipairs(chip:GetDescendants())do if n:IsA('TextLabel')then local p=n.Text:match('(%d+)%%');if p then return tonumber(p)end end end
 return 0
end
function app:updateFriendBoost()
 local original=friendSource()
 if not self.bot then return end
 if not self.friendChip and original then
  self.friendChip=original:Clone();self.friendChip.Name='CatalogPixelFriendBoost';self.friendChip.Parent=original.Parent;self.friendChip.ZIndex=original.ZIndex+1
 end
 if self.friendChip then
  self.friendChip.Visible=true
  local percent=readBoost(original)+5;self.friendPercent=percent
  for _,n in ipairs(self.friendChip:GetDescendants())do if n:IsA('TextLabel')and n.Text:find('%%')then n.Text='+'..percent..'%'end end
 end
end
function app:removeBot()
 if self.invitedId then native.Answer(self.invitedId,false);self.invitedId=nil end
 self.bot=nil
 if self.friendChip then self.friendChip:Destroy();self.friendChip=nil end
 if self.joinNotice then self.joinNotice:Destroy();self.joinNotice=nil end
 localCall('Trade','cancel');tell('Bot removed')
end
function app:spawnBot(name)
 name=tostring(name):match('^%s*(.-)%s*$');assert(name~='','Enter a username')
 settings.partner=name;settings.botLevel=nil;save()
 self.bot={name=name,id=-100};self:updateFriendBoost()
 if self.joinNotice then self.joinNotice:Destroy()end
 local notice,avatar,label
 local template=self.nativeJoinSource
 if template then
  notice=template:Clone()
  if notice then
   notice.Name='BotJoined';notice.AnchorPoint=Vector2.new(.5,0);notice.Size=UDim2.fromOffset(400,60);notice.Position=UDim2.new(.5,0,0,16);notice.Visible=true;notice.Parent=gui
   avatar=notice:FindFirstChild('Face_1',true);label=notice:FindFirstChild('ToastTitle',true)
   self.nativeJoinTemplate=true
  end
 end
 if not notice then
  notice=make('Frame',gui,{Name='BotJoined',Size=UDim2.fromOffset(400,60),Position=UDim2.new(.5,-200,0,16),BackgroundColor3=Color3.fromRGB(18,21,29)})
  make('UICorner',notice,{CornerRadius=UDim.new(0,8)})
  avatar=make('ImageLabel',notice,{Name='Avatar',BackgroundTransparency=1,Size=UDim2.fromOffset(36,36),Position=UDim2.fromOffset(12,12),Image='rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150'})
  make('UICorner',avatar,{CornerRadius=UDim.new(1,0)})
  label=text(notice,name..' joined you',60,0,328,60,20);label.FontFace=Font.new('rbxasset://fonts/families/BuilderSans.json',Enum.FontWeight.Bold)
 end
 if label then label.Text=name..' joined you'end
 self.joinNotice=notice
 task.spawn(function()
  local ok,id=pcall(P.GetUserIdFromNameAsync,P,name)
  if ok and app.bot and app.bot.name==name then
   app.bot.id=id
   if avatar and avatar.Parent then avatar.Image='rbxthumb://type=AvatarHeadShot&id='..id..'&w=150&h=150'end
   local infoOk,infos=pcall(function()return game:GetService('UserService'):GetUserInfosByUserIdsAsync({id})end)
   if infoOk and infos[1]and label and label.Parent then label.Text=infos[1].DisplayName..' joined you'end
  end
 end)
 task.delay(6,function()if notice.Parent then notice:Destroy()end end)
 tell('Bot joined · local preview');return self.bot
end
local boostClock=0
table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function()
 if os.clock()-boostClock>.5 then boostClock=os.clock();app:updateFriendBoost()end
end))
local function tradePage()
 text(page,'Trade bot · Local',0,0,W,24,14)
 local target=box(page,settings.partner or'',0,32,W,36);target.PlaceholderText='Username'
 local half=(W-8)/2
 button(page,'Bot join',0,80,half,36,function()app:spawnBot(target.Text)end,blue)
 button(page,'Remove bot',half+8,80,half,36,function()app:removeBot()end)
 button(page,'Bot invites you',0,126,half,36,function()app:inviteBot()end,blue)
 button(page,'Open Trade',half+8,126,half,36,function()app:openTrade(target.Text)end)
 button(page,'Partner Ready',0,172,half,36,function()app:partnerReady()end)
 button(page,'Cancel Trade',half+8,172,half,36,function()localCall('Trade','cancel')end)
 text(page,'After Accept: bot Ready in 2 seconds. Both Ready: native completion screen.',0,225,W,44,12)
 button(page,'Open Bag',0,288,half,34,function()openNative('Item')end)
 button(page,'Open Pets',half+8,288,half,34,function()openNative('Pet')end)
 button(page,'Open Gear',0,332,W,34,function()openNative('Gear')end)
end

local hudRefs={};for _,v in pairs(debug.getupvalues(require(RS.Client.UI).SetHUD))do if type(v)=='table'and v.wave and v.best then hudRefs=v;break end end
function app:applyHUD(key,value)
 value=math.max(0,math.floor(tonumber(value)or 0));settings.hud[key]=value;save()
 local targets={};local ref=hudRefs[key];if key=='level'then ref=hudRefs.level end
 if typeof(ref)=='Instance'and ref:IsA('TextLabel')then targets[ref]=key=='wave'and'WAVE '..value or key=='best'and'BEST '..value or Kit.fmt(value)end
 if key=='unitLevel'then for _,n in ipairs(ctx.hud:GetDescendants())do if n:IsA('TextLabel')and n.Text:match('^LV%d+$')then targets[n]='LV'..value end end end
 if key=='xp'then assert(hudRefs.xp and hudRefs.xp.set,'Native XP bar unavailable');value=math.clamp(value,0,99);hudRefs.xp.set(value/100,value..'%');tell('Applied XP bar');return 1 end
 local count=0
 for n,t in pairs(targets)do count+=1;if not self.hudValues[n]then self.hudValues[n]=n.Text end;n.Text=t
  self.hudPinned=self.hudPinned or{};self.hudPinned[n]=t
  self.hudWatch=self.hudWatch or{};if not self.hudWatch[n]then self.hudWatch[n]=n:GetPropertyChangedSignal('Text'):Connect(function()local target=self.hudPinned[n];if target and n.Text~=target then self.hudValues[n]=n.Text;n.Text=target end end);table.insert(self.connections,self.hudWatch[n])end
 end
 assert(count>0,'No visible native HUD target for '..key);tell('Applied '..key..' display');return count
end
function app:resetHUD()
 self.hudPinned={};for n,t in pairs(self.hudValues)do if n.Parent then n.Text=t end end;self.hudValues={}
 local real=ctx.data();if hudRefs.xp and hudRefs.xp.set then local level=real.level or 1;pcall(require(RS.Client.UI).Xp,{level=level,xp=real.xp or 0})end
 settings.hud={};save()
end
local function hudPage()
 local fields={{'Player level','level'},{'Unit level','unitLevel'},{'Blue gems','gems'},{'Pink gems','paidGems'},{'Wave','wave'},{'XP %','xp'},{'Best','best'}}
 local edits={}
 for i,field in ipairs(fields)do
  local label,key=field[1],field[2];local y=(i-1)*48
  text(page,label,0,y,W*.39,32,12)
  local b=box(page,settings.hud[key]or ctx.data()[key]or 0,W*.4,y,W*.33,32);edits[key]=b
  button(page,'Apply',W*.76,y,W*.24,32,function()app:applyHUD(key,tonumber(b.Text)or 0)end)
 end
 button(page,'Apply All',0,352,(W-8)/2,34,function()for k,b in pairs(edits)do app:applyHUD(k,tonumber(b.Text)or 0)end end,blue)
 button(page,'Reset HUD',(W+8)/2,352,(W-8)/2,34,function()app:resetHUD()end)
end

function render()
 rememberScroll()
 app.renderedKey=category..':'..subtype
 page:ClearAllChildren()
 for i,name in ipairs({'Units','Items','Shop','Trade','More'})do if tabs[i]then tabs[i].BackgroundColor3=category==name and blue or surface end end
 if category=='Shop'then return end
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
 for index,row in ipairs(all)do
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
 if chosen then
  local detail=make('ScrollingFrame',page,{Name='Selection',Size=UDim2.fromOffset(W,panelH-130-listH-90),Position=UDim2.fromOffset(0,listH+90),BackgroundColor3=Color3.fromRGB(27,27,41),CanvasSize=UDim2.new(),ScrollBarThickness=4,BorderSizePixel=0})
  round(detail);selection(detail,chosen)
 end
 tell(#all..' entries · '..layout)
end
for i,name in ipairs({'Units','Items','Shop','Trade','More'})do
 tabs[i]=button(panel,name,0,60,80,30,function()rememberScroll();category=name;selected='';rarity=0;query='';render()end)
end
function app:close()
 if self.dead then return end;self.dead=true;save()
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
if settings.patch.petId~=nil then task.defer(updatePetView)end
return app
