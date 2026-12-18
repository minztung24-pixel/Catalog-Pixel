local version='1.0.1'
local path='apl-preview-client-'..version..'.lua'
local source,chunk
local function valid(value)return type(value)=='string'and value:match('^%-%- Anime Pixel Legends local catalog%. v([%d%.]+)')==version end
if type(readfile)=='function'then local ok,value=pcall(readfile,path);if ok and valid(value)then source=value;chunk=loadstring(source,'APL Preview')end end
if not chunk then
 source=game:HttpGet('https://raw.githubusercontent.com/minztung24-pixel/anime-pixel-legends-preview/7c2e94cc0c7c8c6a29ca9a2deeef02470ff59fdb/client.lua')
 assert(valid(source),'Downloaded client version mismatch')
 chunk=assert(loadstring(source,'APL Preview'))
 if type(writefile)=='function'then pcall(writefile,path,source)end
end
return chunk()
