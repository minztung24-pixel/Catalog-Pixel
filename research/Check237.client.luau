local env=getgenv();assert(not env.CatalogPixelTesting);env.CatalogPixelTesting=true
local H=game:GetService('HttpService');local R=game.ReplicatedStorage;local P=game.Players.LocalPlayer
if env.APLPreview then env.APLPreview:close()end
local path='CatalogPixel-v2-'..P.UserId..'.json';local original=readfile(path);local second=isfile(path..'.backup')and readfile(path..'.backup')
writefile(path..'.pre237-backup',original);writefile(path..'.pre237-backup-meta',H:JSONEncode({backup=second}))
local report={checks={}};local app
local function flush()writefile('pixel237-test.json',H:JSONEncode(report))end
local function check(name,fn)local ok,value=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(value)};flush()end
local function fire(button)
 assert(button and button:IsA('GuiButton')and button.Interactable~=false,'Missing button')
 local count=0;for _,c in ipairs(getconnections(button.Activated))do if c.Function then c.Function();count+=1 end end;assert(count>0)
end
local function textButton(root,caption)
 for _,n in ipairs(root:GetDescendants())do if n:IsA('TextLabel')and(n.Text==caption or n.Text:match('^'..caption..' %('))then
  local b=n.Parent;while b and b~=root do if b:IsA('GuiButton')then return b end;b=b.Parent end
 elseif n:IsA('TextButton')and n.Text==caption then return n end end
 error('Button not found: '..caption)
end
local function sidebar(caption)
 for _,n in ipairs(P.PlayerGui:GetChildren())do if n~=app.gui and n~=app.nativeGui then local ok,b=pcall(textButton,n,caption);if ok then return b end end end
 error('Sidebar missing '..caption)
end
local function bagGear()
 fire(sidebar('BAG'));assert(app.nativeHud.Inventory.Visible)
 fire(textButton(app.nativeHud.Inventory:FindFirstChild('InvTabs',true),'GEAR'))
 assert(app.initialized.Menus and app.nativeHud.Gear.Visible and not app.nativeHud.Inventory.Visible)
end
local function heroUpgrade()
 fire(sidebar('HEROES'));assert(app.nativeHud.Team.Visible)
 fire(app.nativeHud.Team:FindFirstChild('Short_upgrade',true))
 assert(app.initialized.HubUI and app.nativeHud.Hub_upgrade.Visible)
 for _,name in ipairs({'crests','awaken','ramen'})do assert(app.nativeHud.Hub_upgrade:FindFirstChild('Tile_'..name,true))end
end
local ok,err=xpcall(function()
 app=assert(loadstring(readfile('pixel237.lua')))();report.version=app.version
 check('Cold Bag shortcut initializes Gear destination without first opening Heroes',function()bagGear();return true end)
 check('Heroes Upgrade initializes its native hub with all three upgrade tiles',function()heroUpgrade();return true end)
 check('Repeated Bag Gear Heroes Upgrade navigation has one visible destination',function()
  for _=1,8 do bagGear();heroUpgrade()end
  assert(#app.errors==0,table.concat(app.errors,'; '));return true
 end)
 check('Upgrade Awakening tile routes to the initialized local menu',function()
  heroUpgrade();fire(app.nativeHud.Hub_upgrade:FindFirstChild('Tile_awaken',true))
  local found=false;for _,n in ipairs(app.nativeHud:GetChildren())do if n.Name:lower():find('awaken')and n.Visible then found=true end end;assert(found);return true
 end)
 local refs;for _,v in pairs(debug.getupvalues(require(R.Client.UI).SetHUD))do if type(v)=='table'and v.wave and v.best then refs=v;break end end;assert(refs)
 check('More accepts formatted combat power, pins only display and resets',function()
  app.navigate('More');local field=assert(app.gui.Window.Page.HUD_power)
  local stats=app.statsForHero(app.data(),app.data().team[1]);field.Text='987,654';fire(app.gui.Window.Page.ApplyHUD_power)
  assert(refs.power.Text=='987,654'and app.settings.hud.power==987654)
  refs.power.Text='123';task.wait(.05);assert(refs.power.Text=='987,654')
  local after=app.statsForHero(app.data(),app.data().team[1]);assert(after.hp==stats.hp and after.atk==stats.atk)
  local restored=app.hudValues[refs.power];app:resetHUD();assert(refs.power.Text==restored and not app.settings.hud.power)
  assert(not pcall(app.applyHUD,app,'power',math.huge));return true
 end)
 check('Combat power survives script reload and both panel layouts expose the input',function()
  app:applyHUD('power',456789);app:close();app=assert(loadstring(readfile('pixel237.lua')))()
  assert(app.settings.hud.power==456789 and refs.power.Text=='456,789')
  for _,mode in ipairs({'Mini','Full'})do app:setLayout(mode);app.navigate('More');assert(app.gui.Window.Page.HUD_power and app.gui.Window.Page.ApplyHUD_power)end
  return true
 end)
 check('Bot join uses active native Friends colors and emits the native boost toast',function()
  local originalChip=assert(refs.power:FindFirstAncestor('HUD'):FindFirstChild('FriendBoostChip',true))
  local value=assert(originalChip:FindFirstChild('ChipValue',true));local old=value.Text;local visible=originalChip.Visible
  originalChip.Visible=true;value.Text='+0%'
  app:spawnBot('tapzl12');assert(app.friendPercent==5 and app.lastFriendBoostToast=='FRIEND BOOST +5% GEMS')
  assert(app.friendChip.ChipValue.Text=='+5%'and app.friendChip.ChipValue.TextColor3==require(R.Client.UIKit).C.green)
  assert(app.friendChip.ChipName.TextColor3==require(R.Client.UIKit).C.white)
  assert(app.friendChip.Position==originalChip.Position and app.friendChip.ZIndex==originalChip.ZIndex)
  local notice=app.joinNotice:FindFirstChild('ToastTitle',true);assert(notice.Text=='@tapzl12 joined you')
  value.Text='+5%';app:spawnBot('tapzl12');assert(app.friendPercent==10 and app.lastFriendBoostToast=='FRIEND BOOST +10% GEMS')
  app:removeBot();assert(value.Text=='+5%'and not app.friendChip)
  value.Text=old;originalChip.Visible=visible;return true
 end)
 check('Direct Buy icons stay fixed for Paid Gems Bundles and Skins through cold and warm opens',function()
  app:applyShopBalance(100000);app:setShopPlus(false)
  local total=0;local infos=env.CatalogPixelShopInfo
  for _,row in ipairs(app:shopRows())do if row.kind~='Pass'then
   infos[row.id]=nil
   local p=app:purchase(row.id);local icon=p.gui.Shade.Dialog.Icon;local first=icon.Image;local changes=0
   local c=icon:GetPropertyChangedSignal('Image'):Connect(function()changes+=1 end)
   task.wait(.12);assert(changes==0 and icon.Image==first and first~='','Late icon change: '..row.key)
   c:Disconnect();p:cancel();local warm=app:purchase(row.id);assert(warm.gui.Shade.Dialog.Icon.Image==first);warm:cancel();total+=1
  end end
  assert(total>4);report.stableBuyIcons=total;return total
 end)
 check('Insufficient wallet opens Buy Robux and item with the native reference package layout',function()
  app:applyShopBalance(51);app:setShopPlus(false);local row=app:shopRows('Gem')[1]
  local p=app:purchase(row.id);local d=p.gui.Shade.Dialog
  assert(p.gui:GetAttribute('RobuxUpsell')and d.Title.Text=='Buy Robux and item')
  assert(d.Size==UDim2.fromOffset(456,386)and d.RobuxPackage and d.PackageAmount.Text=='500'and d.PackagePrice.Text=='$4.99')
  assert(d.RobuxPackage.Position.Y.Offset==148 and d.PackageStrike)
  assert(d.Buy.Position.Y.Offset==257 and d.UpsellPlus.Position.Y.Offset==305 and not d:FindFirstChild('PlusOffer'))
  local gems=app.data().paidGems;local balance=app:shopBalance();p:step(3);assert(not p:activate())
  assert(app:shopBalance()==balance and app.data().paidGems==gems and d.Buy.Caption.Text=='Buy')
  p:cancel();assert(not app.checkout);return true
 end)
 check('Larger shortfalls select the live 1000 and 2000 Robux package references',function()
  app:applyShopBalance(51)
  local n=0
  for _,row in ipairs(app:shopRows())do if row.price==999 or row.price==1999 then
   local p=app:purchase(row.id);local d=p.gui.Shade.Dialog
   assert(d.PackageAmount.Text==(row.price==999 and'1,000'or'2,000'))
   assert(d.PackagePrice.Text==(row.price==999 and'$9.99'or'$19.99'));p:cancel();n+=1
  end end
  assert(n>=2);return n
 end)
 check('Wallet Apply switches between ordinary Buy and upsell without stale artwork',function()
  local row=app:shopRows('Gem')[1];app:applyShopBalance(0);local p=app:purchase(row.id);local image=p.gui.Shade.Dialog.Icon.Image
  app:applyShopBalance(100000);assert(app.checkout~=p and app.checkout.gui.Shade.Dialog.Title.Text=='Buy item')
  assert(app.checkout.gui.Shade.Dialog.Icon.Image==image and not app.checkout.gui:GetAttribute('RobuxUpsell'))
  app:applyShopBalance(0);assert(app.checkout.gui:GetAttribute('RobuxUpsell')and app.checkout.gui.Shade.Dialog.Icon.Image==image)
  app.checkout:cancel();return true
 end)
 check('Saved spawns still open Bag Gear and Upgrade after a fresh load',function()
  local id=app:add('Gear','eq_sb_cannon',1)[1];app:close();app=assert(loadstring(readfile('pixel237.lua')))()
  assert(app.data().gear[id]);bagGear();heroUpgrade();assert(#app.errors==0,table.concat(app.errors,'; '));return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err;for _,v in pairs(report.checks)do if not v.ok then report.ok=false end end
if app then app:close()end
writefile(path,original);if second then writefile(path..'.backup',second)elseif isfile(path..'.backup')then delfile(path..'.backup')end
report.restoredTestSettings=readfile(path)==original;report.restoredBackup=second and readfile(path..'.backup')==second or not second and not isfile(path..'.backup')
env.CatalogPixelTesting=nil;flush()
