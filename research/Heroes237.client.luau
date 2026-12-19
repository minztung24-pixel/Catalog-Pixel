local env=getgenv();assert(not env.CatalogPixelTesting);env.CatalogPixelTesting=true
local H=game:GetService('HttpService');local R=game.ReplicatedStorage;local P=game.Players.LocalPlayer
local path='CatalogPixel-v2-'..P.UserId..'.json'
if env.APLPreview then env.APLPreview:close()end
local original=readfile(path);local second=isfile(path..'.backup')and readfile(path..'.backup')
writefile(path..'.pre237-backup',original)
writefile(path..'.pre237-backup-meta',H:JSONEncode({hasBackup=second~=false and second~=nil,backup=second}))
local sources=env.CatalogPixelSources or{};local teamSource=sources[R.Client.TeamUI]
local capturedOpen=require(R.Client.TeamUI).Open
local report={checks={}};local app
local function flush()writefile('pixel237-heroes-test.json',H:JSONEncode(report))end
local function check(name,fn)local ok,v=xpcall(fn,debug.traceback);report.checks[name]={ok=ok,result=tostring(v)};flush()end
local function opened()
 for _,node in ipairs(app.nativeHud:GetChildren())do if node.Name=='Team'and node.Visible then return node end end
 error('Heroes did not open')
end
local function destroyTeamWindows()
 if app.modules.TeamUI and app.initialized.TeamUI then app.modules.TeamUI.Close()end
 for _,node in ipairs(app.nativeHud:GetChildren())do if node.Name=='Team'or node.Name=='Detail'then node:Destroy()end end
end
local function heroesButton()
 for _,label in ipairs(P.PlayerGui:GetDescendants())do
  if label:IsA('TextLabel')and label.Text=='HEROES'and not label:IsDescendantOf(app.gui)and not label:IsDescendantOf(app.nativeGui)then
   local node=label.Parent
   while node and node~=P.PlayerGui do if node:IsA('GuiButton')then return node end;node=node.Parent end
  end
 end
 error('Native Heroes sidebar button missing')
end
local function tapHeroes()
 local button=heroesButton();local n=0
 for _,c in ipairs(getconnections(button.Activated))do if c.Function then c.Function();n+=1 end end
 assert(n>0,'Native Heroes has no Activated handler');opened()
end
local ok,err=xpcall(function()
 app=assert(loadstring(readfile('pixel237.lua')))();report.version=app.version;flush()
 check('Captured native Heroes callback opens the current local inventory',function()
  capturedOpen();opened();assert(app.initialized.TeamUI);app.modules.TeamUI.Close();return true
 end)
 check('Parallel cold loads share one module and wait for completed initialization',function()
  destroyTeamWindows()
  local raw=teamSource or decompile(R.Client.TeamUI)
  local wrapped,n=raw:gsub('return u1;%s*$',"local rawInit=u1.Init;u1.Init=function(...)getgenv().CatalogPixel237Probe.inits+=1;task.wait(.2);return rawInit(...)end;return u1;")
  assert(n==1,'Native module return changed')
  env.CatalogPixel237Probe={loads=0,inits=0}
  sources=env.CatalogPixelSources;sources[R.Client.TeamUI]='getgenv().CatalogPixel237Probe.loads+=1;task.wait(.2)\n'..wrapped
  app.modules.TeamUI=nil;app.initialized.TeamUI=true
  local results,errors={},{};local finished=0
  for i=1,5 do task.spawn(function()
   local good,result=pcall(app.initNative,'TeamUI');if good then results[i]=result else errors[i]=tostring(result)end;finished+=1
  end)end
  task.wait(.3);assert(not app.initialized.TeamUI,'Ready flag was set before Init finished')
  for _=1,60 do if finished==5 then break end;task.wait(.1)end
  assert(finished==5 and next(errors)==nil,H:JSONEncode(errors))
  for i=1,5 do assert(results[i]==app.modules.TeamUI,'Multiple live TeamUI instances')end
  assert(env.CatalogPixel237Probe.loads==1 and env.CatalogPixel237Probe.inits==1)
  app.modules.TeamUI.Open();opened()
  report.parallel={requests=5,loads=env.CatalogPixel237Probe.loads,inits=env.CatalogPixel237Probe.inits}
  sources[R.Client.TeamUI]=teamSource;env.CatalogPixel237Probe=nil
  return true
 end)
 check('Initialization failure clears ready state and allows a clean retry',function()
  destroyTeamWindows();local m=app.modules.TeamUI;local init=m.Init
  m.Init=function()error('simulated initialization failure')end;app.initialized.TeamUI=nil
  local good=pcall(app.initNative,'TeamUI');assert(not good and not app.initialized.TeamUI)
  m.Init=init
  env.CatalogPixel237Probe={loads=0,inits=0}
  assert(app.initNative('TeamUI')==m);m.Open();opened()
  env.CatalogPixel237Probe=nil;return true
 end)
 -- Reset all imported module references after deliberately replacing a test module.
 app:close();sources[R.Client.TeamUI]=teamSource;env.CatalogPixelSources={}
 app=assert(loadstring(readfile('pixel237.lua')))()
 check('Actual game sidebar opens Heroes after each Spawn category',function()
  app.options.quality='S'
  local cases={
   function()app:spawnUnit('soulking',1,80)end,
   function()app:add('Pet','pet_dragon',1)end,
   function()app:add('Gear',app.rows('Gear')[1].key,1)end,
   function()for key,d in pairs(app.itemDefinitions)do if d.field=='elemKeys'then app:add('Item',key,1);return end end;error('Elemental key missing')end,
   function()local key=app.rows('PetSkin')[1].key;app:addPetSkin(key,1)end,
  }
  for _,mutate in ipairs(cases)do mutate();tapHeroes();app.modules.TeamUI.Close()end
  return #cases
 end)
 check('Rapid sidebar activations and Open Heroes remain responsive',function()
  for _=1,8 do tapHeroes();app.modules.TeamUI.Close();app.openNative('Units');opened();app.modules.TeamUI.Close()end
  assert(#app.errors==0,table.concat(app.errors,'; '));return true
 end)
 check('Reload with saved spawns still opens Heroes through the game callback',function()
  local id=app:add('Pet','pet_dragon',1)[1]
  app:close();env.CatalogPixelSources={};app=assert(loadstring(readfile('pixel237.lua')))()
  assert(app.data().petBag[id]);tapHeroes();app.modules.TeamUI.Close()
  capturedOpen();opened();assert(#app.errors==0);return true
 end)
 report.errors=app.errors
end,debug.traceback)
report.ok=ok;report.error=err
if app then app:close()end
sources[R.Client.TeamUI]=teamSource;env.CatalogPixelSources=sources;env.CatalogPixel237Probe=nil
writefile(path,original);if second then writefile(path..'.backup',second)elseif isfile(path..'.backup')then delfile(path..'.backup')end
report.restoredTestSettings=readfile(path)==original
report.restoredBackup=second and readfile(path..'.backup')==second or not second and not isfile(path..'.backup')
env.CatalogPixelTesting=nil;flush()
