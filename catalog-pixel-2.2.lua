local version='2.2.0'
local path='catalog-pixel-client-'..version..'.lua'
local source,chunk
local function valid(value)return type(value)=='string'and value:match('^%-%- Anime Pixel Legends local catalog%. v([%d%.]+)')==version end
if type(readfile)=='function'then local ok,value=pcall(readfile,path);if ok and valid(value)then source=value;chunk=loadstring(source,'Catalog Pixel')end end
if not chunk then
 source=game:HttpGet('https://raw.githubusercontent.com/minztung24-pixel/anime-pixel-legends-preview/8217b06aa0bd3e82ff050429aea3be1ce2486a06/client.lua')
 assert(valid(source),'Downloaded client version mismatch')
 chunk=assert(loadstring(source,'Catalog Pixel'))
 if type(writefile)=='function'then pcall(writefile,path,source)end
end
return chunk()
