local r={ok=false,phase='compile'}
local function save()writefile('apl-test.json',game.HttpService:JSONEncode(r))end;save()
local ok,why=xpcall(function()
 local current=require(game.ReplicatedStorage.Client.UI).Data();local genuine={gems=current.gems,paidGems=current.paidGems,level=current.level}
 local app=assert(loadstring(readfile('apl-client.lua'),'APL'))();r.phase='loaded';save()
 local function click(label,parent)
  for _,node in ipairs((parent or app.gui):GetDescendants())do if node:IsA('TextButton')and node.Text==label then
   for _,c in ipairs(getconnections(node.Activated))do if c.Function then c.Function()end end;return
  end end;error('Missing button '..label)
 end
 local entries=app.rows();for _,row in ipairs(entries)do if row.key=='soulking'then assert(row.rarity==6);r.divine=true end;if row.def.born and not row.def.divine then assert(row.rarity==5);r.secret=true end end
 local defs=require(game.ReplicatedStorage.Shared.Defs);r.units=0;for _ in pairs(defs.Chars)do r.units+=1 end
 local equip=require(game.ReplicatedStorage.Shared.Equip);local gear=next(equip.Defs)
 app:add('Gear',gear,false);app:add('Pet',next(require(game.ReplicatedStorage.Shared.Pets).Defs),false)
 local state=app:openTrade('Preview Partner');app:partnerReady()
 task.wait(.2)
 local real=game.Players.LocalPlayer.PlayerGui.RollBrawl.HUD.Trade.panel
 local shown=app.nativeGui.HUD.Trade.panel
 r.tradeWidth=shown.AbsoluteSize.X;r.originalWidth=real.AbsoluteSize.X
 assert((shown.AbsoluteSize-real.AbsoluteSize).Magnitude<1,'Trade scale differs from native HUD')
 local id=next(app.data().gear);app:offer('gear',id,false)
 r.nativeTrade=app.nativeGui.HUD:FindFirstChild('Trade')~=nil;r.partnerReady=state.themReady;r.offers=#state.you.gear
 assert(r.nativeTrade and r.partnerReady and r.offers==1)
 app:add('Units','soulking',true);app.drawBag();r.bag=true
 r.hud={};for key,value in pairs({level=297,gems=34978733,paidGems=5634325,wave=1,best=179,xp=33,unitLevel=80})do
  local passed,count=pcall(app.applyHUD,app,key,value);r.hud[key]={ok=passed,result=tostring(count)};save();assert(passed,count)
 end;app:resetHUD()
 click('Items');click('Gear');r.gear=#app.rows();click('Pet');r.pets=#app.rows();click('Item');r.items=#app.rows()
 local item=app.rows()[1];app:add('Item',item.key,false);app.drawBag()
 click('Shop');assert(#app.gui.Window.Page:GetChildren()==0);r.shopEmpty=true
 click('Trade');click('Thu nhỏ');assert(app.mini and not app.gui.Window.Visible);click('Mở rộng',app.mini);assert(app.gui.Window.Visible);r.miniTrade=true
 assert(current.gems==genuine.gems and current.paidGems==genuine.paidGems and current.level==genuine.level);r.genuineDataPreserved=true
 app:openTrade('Preview Partner')
 r.version=app.version;r.phase='complete'
end,debug.traceback)
r.ok=ok;r.error=not ok and tostring(why)or nil;save()
