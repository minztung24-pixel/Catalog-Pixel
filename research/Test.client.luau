local H=game:GetService('HttpService')
local report={started=true,checks={}}
local function flush()writefile('catalog-pixel-v2-test.json',H:JSONEncode(report))end
flush()
local ok,err=xpcall(function()
 local f,e=loadstring(readfile('catalog-pixel-v2.lua'));assert(f,e)
 local app=f();report.loaded=app.version;flush()
 local function check(name,fn)
  local passed,result=xpcall(fn,debug.traceback)
  report.checks[name]={ok=passed,result=tostring(result)};flush()
 end
 check('Gear catalog',function()app.navigate('Items','Gear');assert(#app.rows()==167);return #app.rows()end)
 check('Pet catalog',function()app.navigate('Items','Pet');assert(#app.rows()==28);assert(app.rows()[1].rarity==6);return #app.rows()end)
 check('Items catalog',function()app.navigate('Items','Item');assert(#app.rows()==45);return #app.rows()end)
 check('Unit catalog',function()app.navigate('Units');assert(#app.rows()==97);return #app.rows()end)
 local key=app.rows()[1].key
 check('Inventory copies',function()local Pets=require(game.ReplicatedStorage.Shared.Pets);local def=assert(Pets.UnitStacks[key]);local before=app.data()[def.field]or 0;app:addUnitCopies(key,3);assert(app.data()[def.field]==before+3);app.openNative('Item',def.key);return key end)
 check('Heroes copies and native window',function()local before=app.data().dupes[key]or 0;app:spawnUnit(key,3);assert(app.data().dupes[key]>=before+2);app.openNative('Units');return key end)
 check('Hero details and upgrade',function()local t=app.initNative('TeamUI');t.OpenDetail(key);local before=app.data().owned[key];t.ApplyDupe(key);assert(app.data().owned[key]==math.min(require(game.ReplicatedStorage.Shared.Defs).MaxStars,before+1));return t.ShownFighter()end)
 check('Gear rolls',function()
  local E=require(game.ReplicatedStorage.Shared.Equip)
  local n=0
  for k in pairs(E.Defs)do for _,grade in ipairs({'X','S','A','B','C','D'})do for _=1,3 do local item=app.rollGear(k,grade,10);assert(E.Grade(item).id==grade);n+=1 end end end
  return n
 end)
 check('Gear native window',function()app.navigate('Items','Gear');app.options.quality='S';app.options.gearLevel=10;local ids=app:add('Gear',app.rows()[1].key,3);app.openNative('Gear');report.gear=ids;return #ids end)
 check('Pet rolls',function()
  local Pet=require(game.ReplicatedStorage.Shared.Pets);local n=0
  for k in pairs(Pet.Defs)do for _,grade in ipairs({'S','A','B','C','D'})do local item=app.rollPet(k,grade,5,true,'Random');assert(Pet.Grade(k,item.s).id==grade);n+=1 end end
  return n
 end)
 check('Wish Dragon variants',function()
  local Pet=require(game.ReplicatedStorage.Shared.Pets)
  for form=1,4 do local item=app.rollPet('pet_dragon','S',5,true,form);assert(Pet.FormOfSh(item.k,item.sh)==form)end
  return 4
 end)
 check('Pet native window',function()app.options.quality='S';app.options.shiny=true;app.options.stars=5;local ids=app:add('Pet','pet_dragon',4);app.openNative('Pet');report.pets=ids;return #ids end)
 check('Pet equip',function()assert(app.localCall('Pet','equip',report.pets[1]).ok);assert(app.petOverride,'Pet appearance was not replaced');return app.data().petId end)
 check('Gear equip',function()assert(app.localCall('Gear','equip',key,1,report.gear[1]).ok);assert(app.data().equip[key][1]==report.gear[1]);return key end)
 check('Trade invite',function()app:spawnBot('ripcookie670',50);app:inviteBot();assert(app.native.HasRequest());return true end)
 check('Trade accept',function()app.native.Answer(app.bot.id,true);assert(app.tradeState());assert(app:offer('gear',report.gear[1]).ok);assert(app:offer('pet',report.pets[1]).ok);return #app.tradeState().you.gear end)
 check('Native trade pickers',function()for _,kind in ipairs({'gear','pet','egg'})do app.native.Pick(kind)end;return true end)
 check('Layers',function()assert(app.gui.DisplayOrder>app.nativeGui.DisplayOrder);return app.gui.DisplayOrder end)
 report.errors=app.errors
 app.navigate('Trade')
 report.finished=true
end,debug.traceback)
report.ok=ok;report.error=err;flush()
