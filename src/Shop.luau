shopDefs=table.clone(Defs)
shopDefs.GiftByKey=table.clone(Defs.GiftByKey)
shopDefs.GiftById=table.clone(Defs.GiftById)
shopDefs.GiftOf=table.clone(Defs.GiftOf)
shopDefs.BundleByKey=table.clone(Defs.BundleByKey)
local products,productById={},{ }
local market=game:GetService('MarketplaceService')
local function product(kind,key,def)
 local row={kind=kind,key=key,def=def,name=def.name or(tostring(def.gems)..' Paid Gems'),id=def.id,price=def.robux or 0}
 if row.id==0 then return end
 local gift=Defs.GiftOf[key]
 if not gift then
  local bundle=kind=='Gem'and'CP_GEMS_'..def.id or key
  if kind=='Gem'then shopDefs.BundleByKey[bundle]={name=row.name,art='i_diamond',id=def.id,skinOnly=true}end
  gift={key='CP_GIFT_'..kind..'_'..key,bundle=bundle,id=def.id,robux=def.robux}
 end
 row.gift=gift
 shopDefs.GiftByKey[gift.key]=gift;shopDefs.GiftById[gift.id]=gift;shopDefs.GiftOf[key]=gift
 table.insert(products,row);productById[row.id]=row;productById[gift.id]=row
end
for _,d in ipairs(Defs.GemPacks)do product('Gem',tostring(d.id),d)end
for _,d in ipairs(Defs.GamePasses)do product('Pass',d.key,d)end
for _,d in ipairs(Defs.Bundles)do product('Bundle',d.key,d)end
shopDefs.GiftOnSale=function(gift)return gift~=nil and productById[gift.id]~=nil end
shopDefs.GiftName=function(gift)
 local row=gift and productById[gift.id]
 return row and string.upper(row.name)or Defs.GiftName(gift)
end
local infoCache=env.CatalogPixelShopInfo or{};env.CatalogPixelShopInfo=infoCache
local function infoOf(id)
 local row=productById[id]
 local fallback={Name=row and row.name or'Item',PriceInRobux=row and row.price or 0,IconImageAssetId=0}
 return infoCache[id]or fallback
end
local function connectTracked(signal)
 return {Connect=function(_,fn)local c=signal:Connect(fn);table.insert(app.connections,c);return c end}
end
local finished=Instance.new('BindableEvent');table.insert(app.restoreCallbacks,function()finished:Destroy()end)
local fakeMarket={PromptProductPurchaseFinished=connectTracked(finished.Event)}
function fakeMarket:GetProductInfo(id)return infoOf(id)end
function fakeMarket:GetProductInfoAsync(id)return infoOf(id)end
function fakeMarket:PromptGamePassPurchase(_,id)return app:purchase(id)end
function fakeMarket:PromptProductPurchase(_,id)return app:purchase(id)end
local botAdded,botRemoved=Instance.new('BindableEvent'),Instance.new('BindableEvent')
table.insert(app.restoreCallbacks,function()botAdded:Destroy();botRemoved:Destroy()end)
local function membershipSignal(real,localEvent)
 return {Connect=function(_,fn)
  local a=real:Connect(fn);local b=localEvent.Event:Connect(fn)
  table.insert(app.connections,a);table.insert(app.connections,b)
  return {Disconnect=function()a:Disconnect();b:Disconnect()end}
 end}
end
local shopPlayers=setmetatable({
 PlayerAdded=membershipSignal(P.PlayerAdded,botAdded),PlayerRemoving=membershipSignal(P.PlayerRemoving,botRemoved),
 GetPlayers=function()
  local list=P:GetPlayers()
  for _,bot in ipairs(app.activeBots and app:activeBots()or{})do table.insert(list,bot.player)end
  return list
 end
},{__index=function(_,key)local value=P[key];if type(value)=='function'then return function(_,...)return value(P,...)end end;return value end})
shopServices={MarketplaceService=fakeMarket,Players=shopPlayers}
local botAvatarNodes=setmetatable({},{__mode='k'})
local avatarCache=env.CatalogPixelAvatars or{};env.CatalogPixelAvatars=avatarCache
local function botAvatarImage(bot)
 return bot.avatarImage or(bot.avatarId and'rbxthumb://type=AvatarHeadShot&id='..bot.avatarId..'&w=150&h=150')or'rbxasset://textures/ui/GuiImagePlaceholder.png'
end
local function paintBotAvatar(node)
 local bot=node.Parent and app:botById(tonumber(node.Parent.Name:match('GiftRow_(-%d+)')))
 if not bot or not node.Parent then return end
 local image=botAvatarImage(bot)
 if node.Image~=image then node.Image=image end
end
local function watchBotAvatar(node)
 if not(node:IsA('ImageLabel')and node.Name=='Avatar'and node.Parent and node.Parent.Name:match('^GiftRow_%-%d+$'))then return end
 for previous,c in pairs(botAvatarNodes)do if not previous.Parent then c:Disconnect();botAvatarNodes[previous]=nil end end
 if not botAvatarNodes[node]then
  botAvatarNodes[node]=node:GetPropertyChangedSignal('Image'):Connect(function()paintBotAvatar(node)end)
 end
 paintBotAvatar(node)
end
table.insert(app.connections,nativeHud.DescendantAdded:Connect(watchBotAvatar))
table.insert(app.restoreCallbacks,function()for _,c in pairs(botAvatarNodes)do c:Disconnect()end end)
function app:refreshGiftBot()
 local window=nativeHud:FindFirstChild('GiftWindow');if not window then return end
 for _,bot in ipairs(self:activeBots())do
  local row=window:FindFirstChild('GiftRow_'..bot.id,true);local avatar=row and row:FindFirstChild('Avatar')
  if avatar then watchBotAvatar(avatar)end
 end
end
function app:resolveBotAvatar(bot)
 task.spawn(function()
  local ok,id=pcall(P.GetUserIdFromNameAsync,P,bot.name)
  if not ok or app.dead or not app:isBotActive(bot) then return end
  local cached=avatarCache[bot.name:lower()]
  if cached and cached.id==id then bot.avatarImage=cached.image end
  bot.avatarId=id;app:refreshGiftBot()
  for attempt=1,3 do
   local ready,image
   ok,image,ready=pcall(P.GetUserThumbnailAsync,P,id,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size150x150)
   if app.dead or not app:isBotActive(bot) then return end
   if ok and ready and type(image)=='string'and image~=''then bot.avatarImage=image;break end
   if attempt<3 then task.wait(.5)end
  end
  avatarCache[bot.name:lower()]={id=id,image=bot.avatarImage}
  app:refreshGiftBot()
  local image=botAvatarImage(bot)
  local loaded=pcall(function()game:GetService('ContentProvider'):PreloadAsync({image})end)
  if app.dead or not app:isBotActive(bot) then return end
  local notice=bot.notice
  if loaded and notice and notice==app.joinNotice and notice.Parent then
   local avatar=notice:FindFirstChild('Face_1',true)or notice:FindFirstChild('Avatar',true)
   if avatar then avatar.Image=image end
   notice.Visible=true;bot.noticeShown=true
   task.delay(6,function()if notice.Parent then notice:Destroy()end end)
  end
 end)
end
function app:giftRecipients()return shopPlayers:GetPlayers()end
function app:onBotChanged(old,new)
 if old then
  self.purchaseEpoch=(self.purchaseEpoch or 0)+1
  old.player.Parent=nil
  if self.pendingGift and self.pendingGift.target==old.id or self.checkoutGiftTarget==old.id then
   self.pendingGift=nil;self.giftEpoch=(self.giftEpoch or 0)+1;self.giftPhase='Cancelled'
   if self.checkout then self.checkout:close(false);self.checkout=nil;self.checkoutGiftTarget=nil end
  end
  botRemoved:Fire(old.player)
 end
 if new then botAdded:Fire(new.player)end
 task.defer(function()if not app.dead then app:refreshGiftBot()end end)
end
purchaseProxy=table.clone(require(clientModule('Purchase')))
purchaseProxy.Prompt=function(id)return app:purchase(id)~=nil end
purchaseProxy.RealProductId=function(id)return id end
for key,value in pairs(purchaseProxy)do
 if type(value)=='table'and value.Changed then
  purchaseProxy[key]=setmetatable({Changed=connectTracked(value.Changed)},{__index=function(_,field)
   local v=value[field];if type(v)=='function'then return function(_,...)return v(value,...)end end;return v
  end})
 end
end
function app:shopRows(filter)
 local list={}
 for _,row in ipairs(products)do if not filter or filter=='All'or row.kind==filter then table.insert(list,row)end end
 return list
end
function app:shopIcon(parent,row,size,position)
 local Assets=require(clientModule('Assets'))
 local art=row.def.art
 local icon
 if row.kind=='Gem'then icon=Kit.icon('pgem',parent,size,position,3)
 elseif art and Assets.Id(art)~=''then
  icon=make('ImageLabel',parent,{BackgroundTransparency=1,Image=Assets.Id(art),ScaleType=Enum.ScaleType.Fit,ResampleMode=Enum.ResamplerMode.Pixelated,Size=UDim2.fromOffset(size,size),Position=position,ZIndex=3})
 else icon=Kit.icon(row.def.icon or'h_bundle',parent,size,position,3)end
 icon.Name='ProductIcon';return icon
end
function app:shopBalance()
 return math.max(0,math.floor(tonumber(settings.shopBalance)or 51))
end
function app:applyShopBalance(value)
 local n=tonumber((tostring(value):gsub('[,%s]','')))
 assert(n and n==n and n>=0 and n<=9007199254740991,'Enter a valid Robux display amount')
 settings.shopBalance=math.floor(n);save(true)
 if self.checkout and self.checkout.gui.Parent and self.checkout.gui:GetAttribute('Phase')=='Confirm'then
  local dialog=self.checkout.gui.Shade.Dialog
  if dialog:FindFirstChild('Balance')then
   local formatted=tostring(settings.shopBalance)
   repeat local count;formatted,count=formatted:gsub('^(%d+)(%d%d%d)','%1,%2');if count==0 then break end until false
   dialog.Balance.Text=formatted
   if self.checkout.quote then
    local insufficient=settings.shopBalance<self.checkout.quote.cost
    if self.checkout.gui:GetAttribute('InsufficientBalance')~=insufficient and self.checkout.requote then return self.checkout.requote()and settings.shopBalance end
    dialog.Title.Text=insufficient and'Buy Robux and item'or'Buy item'
    dialog.Buy.Caption.Text='Buy';self.checkout.gui:SetAttribute('InsufficientBalance',insufficient)
   end
  end
 end
 tell('Robux display applied');return settings.shopBalance
end
function app:resetShopBalance()
 return self:applyShopBalance(0)
end
function app:setShopPlus(on)
 settings.shopPlus=on==true;save(true);return settings.shopPlus
end
function app:shopQuote(price)
 local full=math.max(0,math.floor(tonumber(price)or 0))
 local cost=settings.shopPlus and math.ceil(full*.9)or full
 return {price=full,cost=cost,savings=full-cost,plus=settings.shopPlus==true}
end
local function initShop()
 local shop=initNative('ShopUI');app.initialized.GiftUI=true
 return shop
end
function app:openShop(tab)
 syncData();closeWindows();return initShop().Open(tab or'gems')
end
function app:openGift(key)
 initShop()
 local gift=type(key)=='table'and key or shopDefs.GiftByKey[key]
 assert(gift,'Shop gift missing');self.pendingGift=nil;self.giftEpoch=(self.giftEpoch or 0)+1;self.giftPhase='Select';self.lastBanner=nil
 local result=loadNative('GiftUI').Open(gift);self:refreshGiftBot();return result
end
function app:shopCall(action,key,target)
 local gift=shopDefs.GiftByKey[key]
 if not gift then return {ok=false,msg='Unknown gift'}end
 initShop()
 local recipient
 for _,p in ipairs(shopPlayers:GetPlayers())do if p.UserId==target then recipient=p;break end end
 if action=='pick'or action=='send'then
  if not recipient then return {ok=false,msg='This player is no longer in the server'}end
  local window=nativeHud:FindFirstChild('GiftWindow')
  local visible=window and window.Visible
  local epoch=self.giftEpoch
  local status=window and window:FindFirstChild('GiftStatus',true)
  self.giftPhase='Checking'
  if status then status.Text='CHECKING '..string.upper(recipient.DisplayName)..'...';status.TextColor3=Kit.C.gold end
  local started=os.clock()
  if not infoCache[gift.id]then
   local ok,info=pcall(market.GetProductInfo,market,gift.id,Enum.InfoType.Product)
   if ok and type(info)=='table'then infoCache[gift.id]=info end
  end
  if visible then task.wait(math.max(0,.65-(os.clock()-started)))end
  if self.dead or epoch~=self.giftEpoch or visible and(not window.Parent or not window.Visible)then return {ok=false,msg='Gift closed'}end
  if recipient.Parent~=P then return {ok=false,msg='This player left the server'}end
  self.pendingGift={key=key,id=gift.id,target=target,name=recipient.DisplayName}
  if action=='send'then
   local voucher=Pets.VoucherOf(gift)
   local field=voucher and voucher.field
   if not field or(state[field]or 0)<1 then self.pendingGift=nil;return {ok=false,msg='No gift voucher available'}end
   state[field]-=1;save(true);self.pendingGift=nil;self.giftPhase='Sent';closeWindows();loadNative('GiftUI').Sent({key=key,name=recipient.DisplayName});refreshNative()
   return {ok=true,name=recipient.DisplayName}
  end
  self.giftPhase='Confirm'
  if status then status.Text='CONFIRM THE PURCHASE TO SEND IT TO '..string.upper(recipient.DisplayName)end
  return {ok=true,name=recipient.DisplayName}
 elseif action=='voucher'then self.pendingGift={key=key,id=gift.id,voucher=true};return {ok=true}end
 return {ok=false,msg='Use Buy or Gift in the local Shop'}
end
local function closePrompt()
 if app.checkout then app.checkout:close(false);app.checkout=nil end
 app.checkoutGiftTarget=nil
end
local function startPrompt(data,completed,onBuy,onCancel)
 closePrompt();app.checkout=RobloxPrompt.open(player.PlayerGui,data,completed,onBuy,onCancel)
 app.checkout.gui:SetAttribute('CatalogPixelLocalPreview',true)
 local clockConnection
 local owned=app.checkout
 clockConnection=game:GetService('RunService').Heartbeat:Connect(function(dt)
  if not owned.gui.Parent then clockConnection:Disconnect();return end
  owned:step(dt)
 end)
 table.insert(app.connections,clockConnection)
 return app.checkout
end
function app:purchase(id)
 local row=assert(productById[id],'Shop product missing')
 local gift=self.pendingGift and self.pendingGift.id==id and copied(self.pendingGift)or nil
 self.pendingGift=nil
 self.purchaseEpoch=(self.purchaseEpoch or 0)+1;local epoch=self.purchaseEpoch
 closePrompt()
 -- Resolve the chosen product before creating its icon; metadata never swaps artwork after display.
 if not infoCache[id]then
  local ok,current=pcall(market.GetProductInfo,market,id,row.kind=='Pass'and id==row.id and Enum.InfoType.GamePass or Enum.InfoType.Product)
  if ok and type(current)=='table'then infoCache[id]=current end
 end
 if self.dead or env.APLPreview~=self or self.purchaseEpoch~=epoch then return end
 local info=infoOf(id)
 local amount=tonumber(info.PriceInRobux)or row.price
 local quote=self:shopQuote(amount)
 local Assets=require(clientModule('Assets'))
 local nativePassIcon=row.kind=='Pass'and Assets.Id(row.def.art or'')or''
 local icon=nativePassIcon~=''and nativePassIcon or tonumber(info.IconImageAssetId)and info.IconImageAssetId>0 and'rbxassetid://'..info.IconImageAssetId or gift and Assets.Id(row.def.art or'')or''
 if icon==''then icon='rbxasset://textures/ui/GuiImagePlaceholder.png'end
 local data={productName=info.Name or row.name,resultText='You have successfully bought '..(info.Name or row.name)..'.',balance=self:shopBalance(),price=quote.price,cost=quote.cost,icon=icon,plusOffer=not quote.plus,discountLabel=quote.plus and'Saving with Plus'or nil}
 -- Package rows verified against the live Roblox prompt in this session (USD reference).
 local missing=quote.cost-data.balance
 for _,pack in ipairs({{amount=500,original=400,priceText='$4.99'},{amount=1000,original=800,priceText='$9.99'},{amount=2000,original=1700,priceText='$19.99'}})do
  if missing<=pack.amount then data.robuxPack=pack;break end
 end
 data.title='Buy item'
 data.onPlus=function()
  self:setShopPlus(true)
  self.pendingGift=gift
  self:purchase(id)
  if self.render then self.render()end
 end
 local function cancel()closePrompt();self.lastPurchaseCancelled=true;if gift then self.giftPhase='Cancelled'end end
 local function buy()
  if self:shopBalance()<data.cost then
   self.checkout.gui:SetAttribute('InsufficientBalance',true)
   return false
  end
  settings.shopBalance=math.max(0,self:shopBalance()-data.cost)
  settings.shopLog=settings.shopLog or{}
  table.insert(settings.shopLog,{product=row.key,gift=gift and gift.key,target=gift and gift.target,time=os.time()})
  if #settings.shopLog>50 then table.remove(settings.shopLog,1)end
  self.lastPurchase={id=id,key=row.key,gift=gift};save(true)
  if not gift and row.kind=='Pass'then self:setGamePass(row.key,true)end
  if not gift and row.kind=='Gem'then
   state.packs=state.packs or{}
   local key=tostring(row.id);local purchases=tonumber(state.packs[key])or 0
   local gained=row.def.gems*(purchases==0 and Defs.FirstPackBonus or 1)
   if Defs.ChristmasShop and Defs.ChristmasShop.PackAmount then
    gained=Defs.ChristmasShop.PackAmount(row.def.gems,purchases==0,purchaseProxy.FirstMultiplier(row.id),row.id,purchaseProxy.PackBonusPctNow())
   end
   state.packs[key]=purchases+1
   self:applyHUD('paidGems',(state.paidGems or 0)+gained)
   self.lastPurchase.gems=gained
  end
  if gift then self.giftPhase='Done'end
  local completed=false
  startPrompt(data,true,function()end,function()
   if completed then return end;completed=true;closePrompt()
   if gift then
    closeWindows()
    if gift.voucher then
     local voucher=Pets.VoucherOf(shopDefs.GiftByKey[gift.key]);if voucher then state[voucher.field]=(state[voucher.field]or 0)+1;save(true);refreshNative()end
     loadNative('GiftUI').Token({key=gift.key,voucher=true})
    else loadNative('GiftUI').Sent({key=gift.key,name=gift.name})end
    self.giftPhase='Sent'
   end
  end)
 end
 local prompt=startPrompt(data,false,buy,cancel)
 self.checkoutGiftTarget=gift and gift.target or nil
 prompt.quote=data
 prompt.requote=function()self.pendingGift=gift;return self:purchase(id)end
 return prompt
end
table.insert(app.restoreCallbacks,closePrompt)
app.products=products
