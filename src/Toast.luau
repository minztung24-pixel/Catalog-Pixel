-- NATIVE_TOAST_ARCHIVE
if not app.nativeJoinSource and archivedToast then
 local function enum(s)
  local kind,item=s:match('^Enum%.([%w_]+)%.([%w_]+)$')
  return kind and Enum[kind][item]or nil
 end
 local function decode(v)
  if type(v)~='table'then return v end
  local a=v.v
  if v.t=='Color3'then return Color3.new(unpack(a))
  elseif v.t=='UDim'then return UDim.new(unpack(a))
  elseif v.t=='UDim2'then return UDim2.new(unpack(a))
  elseif v.t=='Vector2'then return Vector2.new(unpack(a))
  elseif v.t=='Rect'then return Rect.new(unpack(a))
  elseif v.t=='EnumItem'then return enum(a)
  elseif v.t=='Font'then return Font.new(a[1],enum(a[2]),enum(a[3]))end
 end
 local function restore(row)
  local n=Instance.new(row.class)
  for k,v in pairs(row.props)do n[k]=decode(v)end
  for _,child in ipairs(row.children)do restore(child).Parent=n end
  return n
 end
 local ok,source=pcall(function()return restore(H:JSONDecode(archivedToast))end)
 if ok then app.nativeJoinSource=source;app.archivedJoinTemplate=true else table.insert(app.errors,'Toast template: '..tostring(source))end
end
