local RobloxPrompt=(function()
-- Presentation only. Reference components/theme versions are recorded in docs/DIAG.md.
local Input=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Gui=game:GetService("GuiService")
local iconFont=Font.new("rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json",Enum.FontWeight.Regular)
local RobloxPrompt={}
local function bezier(x,x1,y1,x2,y2)
    if x<=0 or x>=1 then return x end
    local function point(t,a,b)return 3*(1-t)*(1-t)*t*a+3*(1-t)*t*t*b+t*t*t end
    local low,high=0,1
    for _=1,18 do
        local t=(low+high)/2
        if point(t,x1,x2)<x then low=t else high=t end
    end
    return point((low+high)/2,y1,y2)
end
local function number(value)
    local formatted=string.format("%.0f",value)
    repeat
        local count
        formatted,count=formatted:gsub("^(%d+)(%d%d%d)","%1,%2")
        if count==0 then return formatted end
    until false
end
function RobloxPrompt.open(playerGui,data,completed,onBuy,onCancel)
    assert(type(data.productName)=="string" and type(data.resultText)=="string","Invalid prompt text")
    assert(type(onBuy)=="function" and type(onCancel)=="function","Missing prompt callbacks")
    for _,key in ipairs({"balance","price","cost"})do
        local n=data[key]
        assert(type(n)=="number" and n>=0 and n<=9007199254740991 and n%1==0,"Invalid prompt amount")
    end
    local q=data
    local self={}
    local age,closingAge,closingOffset,closingAlpha=0,nil,0,0
    local submitted,destroyed=false,false
    local connections={}
    local closeHeartbeat
    local discountParts={}
    local expanded=false
    local reducedMotion=Gui.ReducedMotionEnabled
    local previousSelection=Gui.SelectedObject
    local insufficient=not completed and q.balance<q.cost
    local height=completed and 236 or (insufficient and 386 or (q.plusOffer and 286 or (q.discountLabel and 286 or 264)))
    local gui=Instance.new("ScreenGui")
    gui.Name="CatalogPixelCheckout";gui.ResetOnSpawn=false
    gui:SetAttribute("Simulation",true)
    gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
    gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets
    local order=0
    for _,child in ipairs(playerGui:GetChildren())do
        if child:IsA("ScreenGui")then order=math.max(order,child.DisplayOrder)end
    end
    gui.DisplayOrder=order+1
    local shade=Instance.new("TextButton",gui)
    shade.Name="Shade";shade.Size=UDim2.fromScale(1,1);shade.BackgroundColor3=Color3.fromRGB(10,10,14)
    shade.BackgroundTransparency=1;shade.Text="";shade.AutoButtonColor=false;shade.Modal=true
    local panel=Instance.new("CanvasGroup",shade)
    panel.Name="Dialog";panel.AnchorPoint=Vector2.new(.5,.5);panel.Position=UDim2.fromScale(.5,.5)
    panel.Size=UDim2.fromOffset(456,height);panel.BackgroundColor3=Color3.fromRGB(25,26,31)
    panel.BorderSizePixel=0;panel.ZIndex=2;panel.Active=true
    local corner=Instance.new("UICorner",panel);corner.CornerRadius=UDim.new(0,16)
    local stroke=Instance.new("UIStroke",panel)
    stroke.Color=Color3.fromRGB(48,50,62);stroke.Transparency=0;stroke.Thickness=1
    local scale=Instance.new("UIScale",panel)
    local function fit()
        local camera=workspace.CurrentCamera
        local viewport=camera and camera.ViewportSize or Vector2.new(800,600)
        scale.Scale=math.min(1,math.max(1,viewport.X-24)/456,math.max(1,viewport.Y-100)/height)
    end
    fit()
    local camera=workspace.CurrentCamera
    if camera then table.insert(connections,camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit))end
    local function label(name,text,x,y,w,h,size)
        local node=Instance.new("TextLabel",panel)
        node.Name=name;node.Text=text;node.Position=UDim2.fromOffset(x,y);node.Size=UDim2.fromOffset(w,h)
        node.BackgroundTransparency=1;node.TextColor3=Color3.fromRGB(213,215,221)
        node.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json");node.TextSize=size or 18
        node.TextXAlignment=Enum.TextXAlignment.Left;node.TextWrapped=true;node.ZIndex=3
        return node
    end
    local function button(name,text,x,y,w,h,callback)
        local node=Instance.new("TextButton",panel)
        node.Name=name;node.Text=text;node.Position=UDim2.fromOffset(x,y);node.Size=UDim2.fromOffset(w,h)
        node.BackgroundColor3=Color3.fromRGB(51,95,255);node.TextColor3=Color3.fromRGB(247,247,248)
        node.TextSize=18;node.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.Medium)
        node.BorderSizePixel=0;node.ZIndex=4
        Instance.new("UICorner",node).CornerRadius=UDim.new(0,8)
        table.insert(connections,node.Activated:Connect(callback))
        return node
    end
    local function bold(node)
        node.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.Bold)
        node.TextColor3=Color3.fromRGB(247,247,248)
        return node
    end
    local function symbol(name,glyph,x,y,size)
        local icon=label(name,glyph,x,y,size,size,size)
        icon.FontFace=iconFont;icon.TextWrapped=false;icon.AutoLocalize=false
        icon.TextXAlignment=Enum.TextXAlignment.Center
        return icon
    end
    local function robux(name,x,y,size)return symbol(name,"robux",x,y,size)end
    local title=bold(label("Title",completed and "Purchase completed" or (insufficient and "Buy Robux and item" or q.title or "Buy item"),20,insufficient and 14 or 16,300,28,24))
    title.TextColor3=Color3.fromRGB(213,215,221)
    local close=button("Close","",404,8,40,40,function()self:cancel()end)
    close.BackgroundTransparency=1;close.AutoButtonColor=false
    close.MouseEnter:Connect(function()close.BackgroundColor3=Color3.fromRGB(39,41,48);close.BackgroundTransparency=0 end)
    close.MouseLeave:Connect(function()close.BackgroundTransparency=1 end)
    local closeIcon=symbol("Icon","x",8,8,24)
    closeIcon.Parent=close;closeIcon.ZIndex=5
    if completed then
        symbol("Check","circle-check",204,64,48)
        local result=label("Result",q.resultText,20,124,416,32,18)
        result.TextXAlignment=Enum.TextXAlignment.Center
    else
        robux("BalanceIcon",308,16,28)
        local balance=bold(label("Balance",number(q.balance),304,14,94,28,18))
        balance.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",Enum.FontWeight.Medium)
        balance.TextXAlignment=Enum.TextXAlignment.Right
        local function alignBalance()
            panel.BalanceIcon.Position=UDim2.fromOffset(398-balance.TextBounds.X-24,14);panel.BalanceIcon.Size=UDim2.fromOffset(18,28);panel.BalanceIcon.TextSize=18
        end
        table.insert(connections,balance:GetPropertyChangedSignal("TextBounds"):Connect(alignBalance))
        alignBalance()
        local icon=Instance.new("ImageLabel",panel)
        icon.Name="Icon";icon.Image=q.icon;icon.BackgroundTransparency=1
        icon.Position=UDim2.fromOffset(20,58);icon.Size=UDim2.fromOffset(72,72);icon.ZIndex=3
        if q.iconRectOffset then icon.ImageRectOffset=Vector2.new(table.unpack(q.iconRectOffset))end
        if q.iconRectSize then icon.ImageRectSize=Vector2.new(table.unpack(q.iconRectSize))end
        bold(label("Product",q.productName,100,63,336,32,18))
        robux("PriceIcon",100,92,28);panel.PriceIcon.Size=UDim2.fromOffset(18,28);panel.PriceIcon.TextSize=18
        local amount=bold(label("Price",number(q.cost),123,92,160,28,18))
        if q.cost~=q.price then
            local old=label("OriginalPrice","<s>"..number(q.price).."</s>",123,92,140,28,15)
            local originalIcon=robux("OriginalPriceIcon",0,99,14);originalIcon.TextColor3=Color3.fromRGB(150,152,163)
            local function alignPrice()local x=123+amount.TextBounds.X+8;originalIcon.Position=UDim2.fromOffset(x,99);old.Position=UDim2.fromOffset(x+18,92)end
            table.insert(connections,amount:GetPropertyChangedSignal("TextBounds"):Connect(alignPrice))
            alignPrice()
            old.RichText=true;old.TextColor3=Color3.fromRGB(150,152,163)
        end
        if insufficient then
            local pack=q.robuxPack or {amount=500,original=400,priceText="$4.99"}
            local row=button("RobuxPackage","",24,148,408,58,function()end)
            row.BackgroundColor3=Color3.fromRGB(32,34,39);row.AutoButtonColor=false
            local border=Instance.new("UIStroke",row);border.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;border.Color=Color3.fromRGB(247,247,248);border.Thickness=1.5
            local currency=robux("PackageIcon",42,168,18);currency.ZIndex=5
            local count=bold(label("PackageAmount",number(pack.amount),66,148,120,58,20));count.ZIndex=5
            local old=bold(label("PackageOriginal",number(pack.original),0,148,100,58,18));old.TextColor3=Color3.fromRGB(188,190,200);old.ZIndex=5
            local oldIcon=robux("PackageOriginalIcon",0,168,18);oldIcon.TextColor3=old.TextColor3;oldIcon.ZIndex=5
            local strike=Instance.new("Frame",panel);strike.Name="PackageStrike";strike.BackgroundColor3=old.TextColor3;strike.BorderSizePixel=0;strike.ZIndex=6
            local function alignPackage()local x=66+count.TextBounds.X+10;oldIcon.Position=UDim2.fromOffset(x,168);old.Position=UDim2.fromOffset(x+20,148);strike.Position=UDim2.fromOffset(x,177);strike.Size=UDim2.fromOffset(20+old.TextBounds.X,1)end
            table.insert(connections,count:GetPropertyChangedSignal("TextBounds"):Connect(alignPackage));alignPackage()
            table.insert(connections,old:GetPropertyChangedSignal("TextBounds"):Connect(alignPackage))
            local money=bold(label("PackagePrice",pack.priceText,302,148,112,58,20));money.TextXAlignment=Enum.TextXAlignment.Right;money.ZIndex=5
        elseif q.discountLabel then
            local row=button("DiscountToggle","",20,146,416,46,function()self:toggleDiscount()end)
            row.BackgroundTransparency=1
            local outline=Instance.new("UIStroke",row);outline.Color=Color3.fromRGB(66,68,82);outline.Transparency=.35;outline.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
            symbol("DiscountIcon","roblox-plus",32,160,18)
            local saving=bold(label("Discount","Saving",62,146,48,46,15))
            robux("SavingsIcon",114,161,16)
            bold(label("SavingsAmount",number(q.price-q.cost).." with Plus",136,146,230,46,15))
            local arrow=symbol("DiscountArrow","chevron-small-down",384,157,24)
            for _,name in ipairs({"DiscountIcon","Discount","SavingsIcon","SavingsAmount","DiscountArrow"})do panel[name].ZIndex=5 end
            local function detail(name,text,value,y,strong)
                local node=label(name,text,36,y,200,26,15)
                if strong then bold(node)end
                node.Visible=false;table.insert(discountParts,node)
                local row=Instance.new("Frame",panel)
                row.Name=name.."Values";row.BackgroundTransparency=1;row.Position=UDim2.fromOffset(236,y);row.Size=UDim2.fromOffset(184,26);row.ZIndex=5
                row.Visible=false;table.insert(discountParts,row)
                local flow=Instance.new("UIListLayout",row)
                flow.FillDirection=Enum.FillDirection.Horizontal;flow.HorizontalAlignment=Enum.HorizontalAlignment.Right;flow.VerticalAlignment=Enum.VerticalAlignment.Center;flow.SortOrder=Enum.SortOrder.LayoutOrder;flow.Padding=UDim.new(0,4)
                local negative=value:sub(1,1)=="-"
                if negative then
                    local sign=label(name.."Sign","-",0,0,10,26,15);sign.Parent=row;sign.LayoutOrder=1
                    value=value:gsub("^%-%s*","")
                end
                local currency=Instance.new("ImageLabel",row)
                currency.Name=name.."Robux";currency.Image="rbxasset://textures/ui/common/robux@3x.png";currency.BackgroundTransparency=1;currency.Size=UDim2.fromOffset(16,16);currency.LayoutOrder=2;currency.ZIndex=6
                local amount=label(name.."Amount",value,0,0,0,26,15)
                amount.FontFace=Font.new("rbxasset://fonts/families/BuilderSans.json",strong and Enum.FontWeight.Bold or Enum.FontWeight.Medium)
                amount.Parent=row;amount.AutomaticSize=Enum.AutomaticSize.X;amount.TextWrapped=false;amount.TextYAlignment=Enum.TextYAlignment.Center;amount.LayoutOrder=3;amount.ZIndex=6
            end
            detail("DiscountSubtotal","Subtotal",number(q.price),198)
            detail("DiscountSavings","Roblox Plus","- "..number(q.price-q.cost),232)
            detail("DiscountTotal","Total",number(q.cost),270,true)
        end
    end
    local primary=button(completed and "OK" or "Buy",completed and "Done" or "Buy",20,height-(completed and 60 or insufficient and 129 or q.discountLabel and 60 or q.plusOffer and 118 or 86),416,40,function()
        self:activate()
    end)
    if not completed then
        local caption=Instance.new("TextLabel",primary)
        caption.Name="Caption";caption.Text=primary.Text;primary.Text=""
        caption.Size=UDim2.fromScale(1,1);caption.BackgroundTransparency=1
        caption.FontFace=primary.FontFace;caption.TextSize=primary.TextSize
        caption.TextColor3=primary.TextColor3;caption.ZIndex=primary.ZIndex+1
        local delay=Instance.new("UIGradient",primary);delay.Name="InputDelay"
        delay.Transparency=NumberSequence.new(.5)
        gui:SetAttribute("BuyReady",false);gui:SetAttribute("BuyProgress",0)
    end
    primary.Interactable=false;primary.AutoButtonColor=false;primary.Selectable=false
    local function hover(node,enter,leave)
        node.AutoButtonColor=false
        table.insert(connections,node.MouseEnter:Connect(enter))
        table.insert(connections,node.MouseLeave:Connect(leave))
    end
    hover(primary,function()if primary.Interactable then primary.BackgroundColor3=Color3.fromRGB(66,108,255)end end,function()primary.BackgroundColor3=Color3.fromRGB(51,95,255)end)
    if panel:FindFirstChild("DiscountToggle")then
        local row=panel.DiscountToggle
        hover(row,function()row.BackgroundTransparency=0;row.BackgroundColor3=Color3.fromRGB(39,41,48)end,function()row.BackgroundTransparency=1 end)
    end
    local terms
    if not completed and(insufficient or not q.plusOffer and not q.discountLabel)then
        terms=label("Terms","Your payment method will be charged. Roblox <u>Terms of Use</u> apply.",20,height-39,416,24,13)
        terms.RichText=true;terms.TextColor3=Color3.fromRGB(188,190,200)
        terms.TextXAlignment=Enum.TextXAlignment.Center
    end
    if insufficient then
        local plus=button("UpsellPlus","",20,height-81,416,40,function()if q.onPlus then q.onPlus()end end)
        plus.BackgroundColor3=Color3.fromRGB(48,49,58);plus.AutoButtonColor=false
        local mark=symbol("UpsellPlusIcon","roblox-plus",174,height-69,18);mark.ZIndex=5
        local caption=label("UpsellPlusText","Get 10% off",200,height-81,150,40,18);caption.ZIndex=5
        hover(plus,function()plus.BackgroundColor3=Color3.fromRGB(61,62,72)end,function()plus.BackgroundColor3=Color3.fromRGB(48,49,58)end)
    elseif q.plusOffer and not completed then
        local plus=button("PlusOffer","",20,height-66,416,46,function()if q.onPlus then q.onPlus()end end)
        plus.BackgroundColor3=Color3.fromRGB(32,34,39);plus.BackgroundTransparency=1;plus.AutoButtonColor=false
        local outline=Instance.new("UIStroke",plus);outline.Color=Color3.fromRGB(66,68,82);outline.Transparency=.35;outline.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
        plus.MouseEnter:Connect(function()plus.BackgroundTransparency=0;plus.BackgroundColor3=Color3.fromRGB(39,41,48)end)
        plus.MouseLeave:Connect(function()plus.BackgroundTransparency=1 end)
        symbol("PlusIcon","roblox-plus",32,height-52,18)
        label("PlusText","Get 10% off with Roblox Plus",61,height-66,280,46,15)
        local subscribe=label("Subscribe","<u>Subscribe</u>",338,height-66,84,46,15);subscribe.RichText=true
        for _,name in ipairs({"PlusIcon","PlusText","Subscribe"})do panel[name].ZIndex=plus.ZIndex+1 end
    end
    table.insert(connections,Input.InputBegan:Connect(function(input)
        if input.KeyCode==Enum.KeyCode.Escape or input.KeyCode==Enum.KeyCode.ButtonB then self:cancel()end
    end))

    gui:SetAttribute("Phase",completed and "Completed" or "Confirm")
    gui:SetAttribute("Renderer","LocalRobloxPrompt")
    gui:SetAttribute("InsufficientBalance",insufficient)
    gui:SetAttribute("RobuxUpsell",insufficient)
    gui:SetAttribute("ReducedMotion",reducedMotion)
    self.gui=gui
    gui:SetAttribute("DiscountExpanded",false)
    function self:toggleDiscount()
        if completed or insufficient or not q.discountLabel or submitted or destroyed or closingAge~=nil then return false end
        expanded=not expanded;gui:SetAttribute("DiscountExpanded",expanded)
        height=expanded and 408 or 286
        panel.Size=UDim2.fromOffset(456,height)
        primary.Position=UDim2.fromOffset(20,height-60)
        panel.DiscountToggle.Size=UDim2.fromOffset(416,expanded and 168 or 46)
        panel.DiscountArrow.Text=expanded and "chevron-small-up"or "chevron-small-down"
        for _,node in ipairs(discountParts)do node.Visible=expanded end
        fit()
        return true
    end
    local function destroy(external)
        if destroyed then return end
        destroyed=true
        if closeHeartbeat then closeHeartbeat:Disconnect();closeHeartbeat=nil end
        for _,connection in ipairs(connections)do connection:Disconnect()end
        table.clear(connections)
        if Gui.SelectedObject and Gui.SelectedObject:IsDescendantOf(gui)then
            Gui.SelectedObject=previousSelection and previousSelection.Parent and previousSelection or nil
        end
        if not external then gui:Destroy()end
    end
    table.insert(connections,gui.Destroying:Connect(function()destroy(true)end))
    function self:ready()
        return not destroyed and closingAge==nil
            and age+1e-8>=(completed and .3 or 2.8)
    end
    function self:activate()
        if submitted or not self:ready()then return false end
        submitted=true
        primary.Interactable=false
        if completed then onCancel()else
            local accepted=onBuy()
            if accepted==false then submitted=false;primary.Interactable=true;return false end
        end
        return true
    end
    function self:cancel()
        if destroyed or closingAge~=nil or submitted then return false end
        submitted=true;onCancel();return true
    end
    function self:step(dt)
        if destroyed or type(dt)~="number" or dt<0 or dt~=dt or dt==math.huge then return end
        if closingAge~=nil then
            closingAge+=dt
            local p=bezier(math.clamp(closingAge/.1,0,1),.8,0,.4,1)
            local offset=closingOffset+(32-closingOffset)*p
            panel.Position=UDim2.new(.5,0,.5,offset)
            panel.GroupTransparency=closingAlpha+(1-closingAlpha)*p
            shade.BackgroundTransparency=.25+.75*math.clamp(closingAge/.1,0,1)
            if closingAge>=.1 then destroy()end
            return
        end
        local previousAge=age
        age=math.min(age+dt,completed and .3 or 2.8)
        if age==previousAge and age>0 then return end
        local p=reducedMotion and 1 or bezier(math.clamp(age/.3,0,1),.2,0,0,1)
        panel.Position=UDim2.new(.5,0,.5,32*(1-p))
        panel.GroupTransparency=1-p
        shade.BackgroundTransparency=reducedMotion and .25 or 1-.75*math.clamp(age/.1,0,1)
        local ready=self:ready()and not submitted
        primary.Interactable=ready;primary.AutoButtonColor=false;primary.Selectable=ready
        if not completed then
            local fraction=math.clamp((age-.3)/2.5,0,1)
            local progress=ready and 1 or fraction*fraction
            gui:SetAttribute("BuyProgress",progress);gui:SetAttribute("BuyReady",ready)
            primary.InputDelay.Transparency=progress>=1 and NumberSequence.new(0)or NumberSequence.new({
                NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(math.max(0,progress-.0001),0),
                NumberSequenceKeypoint.new(math.min(1,progress+.0001),.5),NumberSequenceKeypoint.new(1,.5)})
        end
        if ready and Input.PreferredInput==Enum.PreferredInput.Gamepad and Gui.SelectedObject==nil then
            Gui.SelectedObject=primary
        end
    end
    function self:close(animated)
        if destroyed then return end
        if not animated or reducedMotion then destroy();return end
        if closingAge~=nil then return end
        gui.Name=gui.Name.."Closing";gui:SetAttribute("Phase","Closing")
        closingAge=0;closingOffset=panel.Position.Y.Offset;closingAlpha=panel.GroupTransparency
        primary.Interactable=false;close.Interactable=false
        if Run:IsRunning() and Run:IsClient()then closeHeartbeat=Run.Heartbeat:Connect(function(dt)self:step(dt)end)end
    end
    -- The modal backdrop blocks input; only X, Escape/B and the explicit buttons act.
    self:step(0)
    gui.Parent=playerGui
    return self
end
return RobloxPrompt

end)()
