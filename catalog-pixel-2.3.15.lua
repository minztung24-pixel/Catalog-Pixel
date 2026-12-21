local version='2.3.15'
local revision='ef6179be811863da944038478761617b892cf014'
local path='catalog-pixel-client-'..version..'-'..revision:sub(1,12)..'.lua'
local source,chunk
local function valid(value)return type(value)=='string'and value:match('^%-%- Catalog Pixel local catalog%. v([%d%.]+)')==version end
if type(readfile)=='function'then local ok,value=pcall(readfile,path);if ok and valid(value)then source=value;chunk=loadstring(source,'Catalog Pixel')end end
if not chunk then
 source=game:HttpGet('https://raw.githubusercontent.com/minztung24-pixel/Catalog-Pixel/'..revision..'/client.lua')
 assert(valid(source),'Downloaded client version mismatch')
 chunk=assert(loadstring(source,'Catalog Pixel'))
 if type(writefile)=='function'then pcall(writefile,path,source)end
end
return chunk()
