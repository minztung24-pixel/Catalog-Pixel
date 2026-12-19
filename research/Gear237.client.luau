local env=getgenv();assert(not env.CatalogPixelTesting);env.CatalogPixelTesting=true
local H=game:GetService('HttpService');local R=game.ReplicatedStorage
local path='CatalogPixel-v2-'..game.Players.LocalPlayer.UserId..'.json'
if env.APLPreview then env.APLPreview:close()end
local backup=readfile(path);local second=isfile(path..'.backup')and readfile(path..'.backup')
local report={checks={}};local app
local function flush()writefile('pixel237-gear-test.json',H:JSONEncode(report))end
local function check(name,fn)local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v)};flush()end
local function cell(hero,slot)for _,root in ipairs(app.gearCardRows())do local n=root:FindFirstChild('Slot'..slot);if n and n:GetAttribute('Hero')==hero then return n end end;error('Missing hero gear cell')end
local ok,err=xpcall(function()
 app=assert(loadstring(readfile('pixel237.lua')))();report.version=app.version
 app:setGearCards(true)
 -- Test the four heroes represented by current battle cards, rather than a saved local team from a prior wave.
 local visibleTeam={}
 for _,root in ipairs(app.gearCardRows())do local cell=root:FindFirstChild('Slot1')or root:FindFirstChild('Slot2');assert(cell);table.insert(visibleTeam,cell:GetAttribute('Hero'))end
 assert(#visibleTeam==4);app.data().team=visibleTeam;app.save(true)
 app:setTeamGearPreset(true);app:spawnBot(app.settings.partner~=''and app.settings.partner or'tapzl12')
 local original=app.friendChip.Parent:FindFirstChild('FriendBoostChip');local position=original.Position
 check('Gear uses native layers above Friends without moving the Friends bar',function()
  app:updateGearCards();task.wait(.25)
  assert(app.friendChip.ZIndex==original.ZIndex)
  assert(app.friendChip.Position==position and original.Position==position)
  local roots=app.gearCardRows();assert(#roots==4)
  for _,root in ipairs(roots)do
   assert(root:FindFirstAncestorOfClass('ScreenGui').ZIndexBehavior==Enum.ZIndexBehavior.Sibling)
   assert(root.Parent.Parent.ZIndex>app.friendChip.ZIndex,'Friends obscures hero gear')
   assert(root.Position==root.Parent.GearRow.Position)
  end
  return true
 end)
 check('Manual equipment replacement overrides the team pin and shows the exact new piece',function()
  local hero=app.data().team[1];local other={}
  for i=2,4 do local key=app.data().team[i];other[key]=app.data().equip[key][1]end
  local id=app:add('Gear','eq_sb_cannon',1)[1]
  assert(app.localCall('Gear','equip',hero,1,id).ok)
  app.syncData();app:updateGearCards()
  assert(not app.settings.teamGearPreset)
  assert(cell(hero,1):GetAttribute('GearId')==id and cell(hero,1):GetAttribute('GearType')=='eq_sb_cannon')
  for key,prior in pairs(other)do assert(app.data().equip[key][1]==prior and cell(key,1):GetAttribute('GearId')==prior)end
  return true
 end)
 check('Changing configured team slots displays both replacements for every current hero',function()
  app:setTeamGearPreset(true);app:setTeamGearType(1,'eq_sb_cannon');app:setTeamGearType(2,'eq_wb_carapace');app:setTeamGearPresetGrade('S')
  app:updateGearCards()
  for _,hero in ipairs(app.data().team)do for slot,key in ipairs({'eq_sb_cannon','eq_wb_carapace'})do
   local id=app.data().equip[hero][slot]
   assert(cell(hero,slot):GetAttribute('GearId')==id and cell(hero,slot):GetAttribute('GearType')==key)
   assert(require(R.Shared.Equip).Grade(app.data().gear[id]).id=='S')
  end end
  return true
 end)
 check('Card rebuild and OFF preserve native Friends position and restore native rows',function()
  require(R.Client.UI).RebuildCards();app:updateGearCards();task.wait(.25)
  assert(#app.gearCardRows()==4 and app.friendChip.Position==position and original.Position==position)
  local cards={};for _,root in ipairs(app.gearCardRows())do table.insert(cards,root.Parent)end
  app:setGearCards(false)
  assert(#app.gearCardRows()==0 and app.friendChip.Position==position and original.Position==position)
  for _,card in ipairs(cards)do assert(card.GearRow.Visible)end
  app:removeBot();assert(original.Position==position)
  return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;for _,check in pairs(report.checks)do if not check.ok then report.ok=false end end
report.error=err;if app then app:close()end
writefile(path,backup);if second then writefile(path..'.backup',second)elseif isfile(path..'.backup')then delfile(path..'.backup')end
report.restoredTestSettings=true;env.CatalogPixelTesting=nil;flush()
