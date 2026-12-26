local version='2.3.25'
local revision='5dc8704b3f0993a540fbd8d699bcab5163cd7db5'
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

