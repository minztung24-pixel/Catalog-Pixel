-- Adapt native roster entries; native rows render fighter faces and every VIP badge.
;(function()
 local roster=require(clientModule('PlayersUI'))
 local secrets={}
 for key,def in pairs(Defs.Chars)do if(def.born and not def.divine)or def.rarity==5 then table.insert(secrets,key)end end
 table.sort(secrets);assert(#secrets>0,'Secret roster portraits unavailable')
 local function profileKey(name)
  return tostring(name or''):match('^%s*(.-)%s*$'):gsub('^@+',''):lower()
 end
 local function cleanProfile(profile)
  if type(profile)~='table'or not table.find(secrets,profile.fav)then return end
  local result={fav=profile.fav}
  for _,field in ipairs({'level','power','vipLevel'})do
   local value=profile[field]
   if type(value)~='number'or value~=value or math.abs(value)==math.huge then return end
   result[field]=math.floor(value)
  end
  if result.level<1 or result.level>9999 or result.power<0 or result.power>1e12 or result.vipLevel<0 or result.vipLevel>4 then return end
  return result
 end
 -- Save only validated profile fields, never player objects or runtime UI state.
 local savedProfiles={}
 for name,entry in pairs(type(settings.botProfiles)=='table'and settings.botProfiles or{})do
  local key=profileKey(name)
  local profile=type(entry)=='table'and cleanProfile(entry.profile)
  if key~=''and profile then savedProfiles[key]={name=key,profile=profile}end
 end
 settings.botProfiles=savedProfiles
 function app:rememberBotProfile(bot)
  local key=profileKey(bot.name);local profile=cleanProfile(bot.profile)
  assert(key~=''and profile,'Invalid bot profile')
  bot.profileForgotten=nil;settings.botProfiles[key]={name=key,profile=profile}
  if self:isBotActive(bot)then self:saveJoinedBots()else save(true)end
 end
 function app:savedBotProfiles()
  local list={}
  for _,entry in pairs(settings.botProfiles)do table.insert(list,copied(entry))end
  table.sort(list,function(a,b)return a.name<b.name end)
  return list
 end
 function app:forgetBotProfile(name)
  local key=profileKey(name)
  if not settings.botProfiles[key]then return false end
  settings.botProfiles[key]=nil
  for _,bot in ipairs(self:activeBots())do if profileKey(bot.name)==key then bot.profileForgotten=true end end
  self:saveJoinedBots();save(true);return true
 end
 if carriedBot and cleanProfile(carriedBot.profile)then
  if not settings.botProfiles[profileKey(carriedBot.name)]then app:rememberBotProfile(carriedBot)end
  if settings.joinedBots==nil then settings.joinedBots={{name=carriedBot.name,profile=carriedBot.profile}}end
 end
 carriedBot=nil
 function app:restoreJoinedBots()
  local entries=copied(type(settings.joinedBots)=='table'and settings.joinedBots or{});local selected=settings.partner
  for _,entry in ipairs(entries)do
   if type(entry)=='string'then entry={name=entry}end
   if type(entry)=='table'and type(entry.name)=='string'and profileKey(entry.name)~=''then
    local profile=cleanProfile(entry.profile);self:spawnBot(entry.name,true,profile and{profile=profile,forgotten=entry.forgotten}or nil)
   end
  end
  local bot=self:findBot(selected);if bot then self:selectBot(bot)end
 end
 function app:randomBotProfile()
  local level=math.random(90,170)
  local t=math.clamp((level-90)/80+(math.random()-.5)*.16,0,1)
  local vipRoll=math.random(1,40)
  return {fav=secrets[math.random(1,#secrets)],level=level,power=math.floor((110100+190100*t)/100+.5)*100,vipLevel=vipRoll<=12 and 0 or math.ceil((vipRoll-12)/7)}
 end
 function app:buildBotProfile(bot,edit)
  local saved=settings.botProfiles[profileKey(bot.name)]
  if saved and not edit then bot.profile=copied(saved.profile);return bot.profile end
  if settings.botRandomProfile then bot.profile=self:randomBotProfile()
  else bot.profile={fav=bot.profile and bot.profile.fav or secrets[math.random(1,#secrets)],level=settings.botManualLevel or 120,power=settings.botManualPower or 180000,vipLevel=bot.profile and bot.profile.vipLevel or 0}end
  self:rememberBotProfile(bot)
  return bot.profile
 end
 function app:setBotRoster(on)
  if not on and self.collapseBotRoster then self:collapseBotRoster()end
  settings.botRosterEnabled=on==true;save(true);self:refreshPlayersRoster();return settings.botRosterEnabled
 end
 function app:setBotRandom(on)
  settings.botRandomProfile=on==true
  save(true);self:refreshPlayersRoster();return settings.botRandomProfile
 end
 function app:setBotManual(level,power)
  local raw=tostring(power):lower():gsub('[,%s]','');local scale=raw:match('k$')and 1000 or raw:match('m$')and 1000000 or 1
  local value=tonumber((raw:gsub('[km]$','')))
  level=tonumber(level);assert(level and value and level==level and value==value,'Enter a valid Level and Power')
  settings.botManualLevel=math.clamp(math.floor(level),1,9999);settings.botManualPower=math.clamp(math.floor(value*scale+.5),0,1e12)
  if self.bot and not settings.botRandomProfile then self:buildBotProfile(self.bot,true)end
  save(true);self:refreshPlayersRoster()
 end
 function app:rosterEntries(entries)
  self.metrics.rosterCalls=(self.metrics.rosterCalls or 0)+1
  local list={}
  for _,entry in ipairs(entries)do
   local row=table.clone(entry)
   if row.id==player.UserId then
    row.vip=Defs.HasPass(state,'vip');row.vipLevel=Defs.VipLevel(state)
    if settings.syncRosterPower and type(settings.hud.power)=='number'then row.power=settings.hud.power end
   end
   table.insert(list,row)
  end
  for _,bot in ipairs(self:activeBots())do
  if settings.botRosterEnabled then
   local profile=bot.profile or self:buildBotProfile(bot)
   local vip=math.clamp(math.floor(profile.vipLevel or 0),0,4)
   table.insert(list,{p=bot.player,id=bot.id,name=bot.name,fav=profile.fav,favEvo=false,level=profile.level,power=profile.power,vip=vip>0,vipLevel=vip,me=false,duel=false,sovereign=false})
  end
  end
  self.metrics.rosterCount=#list
  return list
 end
 local seen={}
 local function findList(fn,depth)
  if type(fn)~='function'or seen[fn]or depth>4 then return end;seen[fn]=true
  if debug.info(fn,'n')=='ListPlayers'then return fn end
  for _,value in pairs(debug.getupvalues(fn))do local result=findList(value,depth+1);if result then return result end end
 end
 local target=findList(roster.Refresh,0);assert(target,'Native Players roster adapter unavailable')
 local previous
 previous=hookfunction(target,function()
  local list=previous()
  return app.dead and list or app:rosterEntries(list)
 end)
 local function callRoster(fn)
  local identity=type(getthreadidentity)=='function'and getthreadidentity()
  local scoped=identity and type(setthreadidentity)=='function'
  if scoped then setthreadidentity(2)end
  local ok,result=pcall(fn)
  if scoped then setthreadidentity(identity)end
  if not ok then error(result,0)end
  return result
 end
 -- Input events otherwise inherit the executor identity which created the native
 -- screen. Vide rebuilds rows synchronously here and its lazy VipBadge require
 -- must run with the same identity as a normal game UI event.
 local rosterInputs={}
 local function restoreInput(fn,record)
  hookfunction(fn,record.original);rosterInputs[fn]=nil
 end
 local function bindRosterInputs()
  for fn,record in pairs(rosterInputs)do if not record.button:IsDescendantOf(player.PlayerGui)then restoreInput(fn,record)end end
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  if not drop then return end
  for _,button in ipairs(drop:GetDescendants())do
   if button:IsA('GuiButton')then
    for _,connection in ipairs(getconnections(button.Activated))do
     local fn=connection.Function
     if fn and not rosterInputs[fn]and tostring(debug.info(fn,'s')):find('PlayersUI',1,true)then
      local original
      original=hookfunction(fn,function(...)
       local args=table.pack(...)
       return callRoster(function()return original(table.unpack(args,1,args.n))end)
      end)
      rosterInputs[fn]={button=button,original=original}
     end
    end
   end
  end
 end
 function app:refreshPlayersRoster()if not self.dead then callRoster(roster.Refresh);bindRosterInputs()end end
 function app:openPlayersRoster()
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  if drop and drop.Visible then callRoster(roster.Refresh)else callRoster(roster.Toggle)end
  bindRosterInputs()
 end
 function app:collapseBotRoster(force)
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  local row=self.bot and drop and drop:FindFirstChild('Player_'..self.bot.id,true)
  if drop and drop.Visible and(force or row and row:FindFirstChild('Actions',true))then
   callRoster(roster.Close);callRoster(roster.Toggle)
  end
 end
 function app:setRosterPowerSync(on)
  settings.syncRosterPower=on==true;save(true);self:refreshPlayersRoster();return settings.syncRosterPower
 end
 local actions=nativeConstant(clientModule('PlayersUI'),function(t)return type(rawget(t,'trade'))=='function'and type(rawget(t,'challenge'))=='function'end)
 assert(actions,'Native roster actions unavailable')
 local function route(original,handler)
  local prior
  prior=hookfunction(original,function(id,...)
   if not app.dead and type(id)=='number'and id<0 then local bot=app:botById(id);if bot then app:selectBot(bot);return handler(bot,...)end;return end
   return prior(id,...)
  end)
  table.insert(app.restoreCallbacks,function()hookfunction(original,prior)end)
 end
 function app:requestBotTrade()
  local bot=assert(self.bot,'Join the local bot first')
  if self.tradeState()then tell('A trade is already open');return false end
  if self.pendingBotTradeRequest and self.pendingBotTradeRequest.bot==bot then return false end
  local ticket={bot=bot,at=os.clock()+3};self.pendingBotTradeRequest=ticket
  self.lastBotTradeToast='ASKED '..string.upper(bot.name)..' TO TRADE - WAITING FOR AN ANSWER'
  require(clientModule('UI')).Toast(self.lastBotTradeToast,Kit.C.cyan)
  task.delay(3,function()
   if self.dead or not self:isBotActive(bot)or self.pendingBotTradeRequest~=ticket then return end
   self.pendingBotTradeRequest=nil
   if not self.tradeState()then self:openTrade(bot.name)end
  end)
  return true
 end
 route(actions.trade,function()return app:requestBotTrade()end)
 local function profileInfo(bot)
  local p=bot.profile
  tell('@'..bot.name..' · LV '..p.level..' · POWER '..Kit.short(p.power)..((p.vipLevel or 0)>0 and' · VIP '..p.vipLevel or''))
 end
 route(actions.challenge,function(bot)profileInfo(bot)end)
 if type(roster.Inspect)=='function'then route(roster.Inspect,profileInfo)end
 local elapsed=0
 local inputQueued=false
 table.insert(app.connections,ctx.hud.DescendantAdded:Connect(function(n)
  if inputQueued or not n:IsA('GuiButton')then return end
  local drop=ctx.hud:FindFirstChild('PlayersDrop',true)
  if not drop or not n:IsDescendantOf(drop)then return end
  inputQueued=true;task.defer(function()inputQueued=false;if not app.dead then bindRosterInputs()end end)
 end))
 table.insert(app.connections,game:GetService('RunService').Heartbeat:Connect(function(dt)
  elapsed+=dt;if elapsed<.5 then return end;elapsed=0;app:refreshPlayersRoster()
 end))
 table.insert(app.restoreCallbacks,function()
  for fn,record in pairs(rosterInputs)do restoreInput(fn,record)end
  hookfunction(target,previous);callRoster(roster.Refresh)
 end)
 app:refreshPlayersRoster()
end)()
