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
function fakeMarket:PromptGamePassPurchase(_,id)return app:purchase(id)end
function fakeMarket:PromptProductPurchase(_,id)return app:purchase(id)end
shopServices={MarketplaceService=fakeMarket,Players=setmetatable({PlayerAdded=connectTracked(P.PlayerAdded),PlayerRemoving=connectTracked(P.PlayerRemoving)},{__index=function(_,key)local value=P[key];if type(value)=='function'then return function(_,...)return value(P,...)end end;return value end})}
purchaseProxy={Prompt=function(id)return app:purchase(id)end,RealProductId=function(id)return id end}
function app:shopRows(filter)
 local list={}
 for _,row in ipairs(products)do if not filter or filter=='All'or row.kind==filter then table.insert(list,row)end end
 return list
end
function app:shopIcon(parent,row,size,position)
 local Assets=require(RS.Client.Assets)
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
 settings.shopBalance=math.floor(n);save()
 if self.checkout and self.checkout.gui.Parent and self.checkout.gui:GetAttribute('Phase')=='Confirm'then
  local dialog=self.checkout.gui.Shade.Dialog
  if dialog:FindFirstChild('Balance')then
   local formatted=tostring(settings.shopBalance)
   repeat local count;formatted,count=formatted:gsub('^(%d+)(%d%d%d)','%1,%2');if count==0 then break end until false
   dialog.Balance.Text=formatted
   if self.checkout.quote then
    local insufficient=settings.shopBalance<self.checkout.quote.cost
    dialog.Title.Text='Buy item'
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
 settings.shopPlus=on==true;save();return settings.shopPlus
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
 return loadNative('GiftUI').Open(gift)
end
function app:shopCall(action,key,target)
 local gift=shopDefs.GiftByKey[key]
 if not gift then return {ok=false,msg='Unknown gift'}end
 initShop()
 local recipient
 for _,p in ipairs(P:GetPlayers())do if p.UserId==target then recipient=p;break end end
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
   state[field]-=1;save();self.pendingGift=nil;self.giftPhase='Sent';closeWindows();loadNative('GiftUI').Sent({key=key,name=recipient.DisplayName});refreshNative()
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
 local info=infoOf(id)
 local gift=self.pendingGift and self.pendingGift.id==id and copied(self.pendingGift)or nil
 self.pendingGift=nil
 local amount=tonumber(info.PriceInRobux)or row.price
 local quote=self:shopQuote(amount)
 local Assets=require(RS.Client.Assets)
 local icon=tonumber(info.IconImageAssetId)and info.IconImageAssetId>0 and'rbxassetid://'..info.IconImageAssetId or Assets.Id(row.def.art or'')
 if icon==''then icon='rbxasset://textures/ui/GuiImagePlaceholder.png'end
 local data={productName=info.Name or row.name,resultText='You have successfully bought '..(info.Name or row.name)..'.',balance=self:shopBalance(),price=quote.price,cost=quote.cost,icon=icon,plusOffer=not quote.plus,discountLabel=quote.plus and'Saving with Plus'or nil}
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
   self.checkout.gui:SetAttribute('InsufficientBalance',true);self.checkout.gui.Shade.Dialog.Title.Text='Buy item';self.checkout.gui.Shade.Dialog.Buy.Caption.Text='Not enough Robux'
   return false
  end
  settings.shopBalance=math.max(0,self:shopBalance()-data.cost)
  settings.shopLog=settings.shopLog or{}
  table.insert(settings.shopLog,{product=row.key,gift=gift and gift.key,target=gift and gift.target,time=os.time()})
  if #settings.shopLog>50 then table.remove(settings.shopLog,1)end
  self.lastPurchase={id=id,key=row.key,gift=gift};save()
  if gift then self.giftPhase='Done'end
  local completed=false
  startPrompt(data,true,function()end,function()
   if completed then return end;completed=true;closePrompt()
   if gift then
    closeWindows()
    if gift.voucher then
     local voucher=Pets.VoucherOf(shopDefs.GiftByKey[gift.key]);if voucher then state[voucher.field]=(state[voucher.field]or 0)+1;save();refreshNative()end
     loadNative('GiftUI').Token({key=gift.key,voucher=true})
    else loadNative('GiftUI').Sent({key=gift.key,name=gift.name})end
    self.giftPhase='Sent'
   end
  end)
 end
 local prompt=startPrompt(data,false,buy,cancel)
 prompt.quote=data
 -- Query only the selected product, rather than firing requests for the full shop.
 if not infoCache[id]then task.spawn(function()
  local ok,current=pcall(market.GetProductInfo,market,id,row.kind=='Pass'and id==row.id and Enum.InfoType.GamePass or Enum.InfoType.Product)
  if ok and type(current)=='table'then
   infoCache[id]=current
   if app.checkout==prompt and prompt.gui.Parent then
    local dialog=prompt.gui.Shade.Dialog
    local full=tonumber(current.PriceInRobux)or data.price
    local updated={price=full,cost=quote.plus and math.ceil(full*.9)or full}
    data.price=updated.price;data.cost=updated.cost
    dialog.Product.Text=current.Name or row.name;dialog.Price.Text=tostring(data.cost)
    if dialog:FindFirstChild('OriginalPrice')then dialog.OriginalPrice.Text='<s>'..data.price..'</s>'end
    if dialog:FindFirstChild('SavingsAmount')then dialog.SavingsAmount.Text=tostring(data.price-data.cost)..' with Plus'end
    if dialog:FindFirstChild('DiscountSubtotalAmount',true)then
     dialog:FindFirstChild('DiscountSubtotalAmount',true).Text=tostring(data.price);dialog:FindFirstChild('DiscountSavingsAmount',true).Text=tostring(data.price-data.cost);dialog:FindFirstChild('DiscountTotalAmount',true).Text=tostring(data.cost)
    end
    dialog.Title.Text='Buy item'
    if tonumber(current.IconImageAssetId)and current.IconImageAssetId>0 then dialog.Icon.Image='rbxassetid://'..current.IconImageAssetId end
   end
  end
 end)end
 return prompt
end
table.insert(app.restoreCallbacks,closePrompt)
app.products=products
