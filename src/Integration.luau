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
