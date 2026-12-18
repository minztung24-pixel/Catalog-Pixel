local version='1.0.0'
local path='apl-preview-client-'..version..'.lua'
local source,chunk
if type(readfile)=='function'then local ok,value=pcall(readfile,path);if ok then source=value;chunk=loadstring(source,'APL Preview')end end
if not chunk then
 source=game:HttpGet('https://raw.githubusercontent.com/minztung24-pixel/anime-pixel-legends-preview/main/client.lua?v='..version)
 chunk=assert(loadstring(source,'APL Preview'))
 if type(writefile)=='function'then pcall(writefile,path,source)end
end
return chunk()
