-- Public resident-art leases use the real canonical resolver and supplied PNGs.
local root,game=arg[1],arg[2]
load=loadstring or load -- same string-loader compatibility as the mod sandbox
local Version=require('src.core.GameVersion');Version.set(game)
local Runtime=require('src.mods.Runtime')
local Hooks=require('src.mods.Hooks')
local checks,reads,images,quads,releases=0,0,0,0,0
local function check(value,message) checks=checks+1;assert(value,game..': '..message) end
local function eq(a,b,message) check(a==b,message..' ['..tostring(a)..' vs '..tostring(b)..']') end
local function read(path)
  reads=reads+1;local f=assert(io.open(path,'rb'));local bytes=f:read('*a');f:close();return bytes
end
local function u32(bytes,i)
  local a,b,c,d=bytes:byte(i,i+3);return ((a*256+b)*256+c)*256+d
end
love={graphics={}}
function love.graphics.newQuad(x,y,w,h,iw,ih)
  check(w>0 and h>0 and x>=0 and y>=0 and x+w<=iw and y+h<=ih,'quad stays inside complete source sheet')
  quads=quads+1
  return {getViewport=function()return x,y,w,h end,release=function()releases=releases+1 end}
end
local function fixture(main)
  Runtime.hooks=Hooks.new()
  local handlers,settings,modules={},{wild_sprites='g9',follower_sprites='companion',enabled=true},{}
  local calls={}
  local mod={id='wildfollowers',exports={},game={},options={},assets={},events={},hooks={},log={}}
  function mod.options:get(key)return settings[key]end
  function mod.options:define()calls.define=(calls.define or 0)+1 end
  function mod.events:on(name,callback)
    handlers[name]=handlers[name]or{};handlers[name][#handlers[name]+1]=callback
  end
  local function emit(name,ev)for _,callback in ipairs(handlers[name]or{})do callback(ev)end end
  function mod.hooks:wrap()calls.wrap=(calls.wrap or 0)+1 end
  function mod.log:info()end
  function mod.assets:image(path)
    images=images+1
    if calls.missing then return nil end
    local bytes=read(root..'/'..path)
    eq(bytes:sub(1,8),'\137PNG\13\10\26\10','actual sprite asset is PNG')
    local w,h=u32(bytes,17),u32(bytes,21)
    return {path=path,getDimensions=function()return w,h end,setFilter=function()end,
      release=function()releases=releases+1 end}
  end
  local stubs={
    controller="return function()return {status=function()return 'old-status' end,clear=function() __residentCalls.clear=(__residentCalls.clear or 0)+1 end,dispose=function() __residentCalls.controllerDisposed=(__residentCalls.controllerDisposed or 0)+1 end}end",
    game_music="return function()return {install=function()end,dispose=function() __residentCalls.musicDisposed=(__residentCalls.musicDisposed or 0)+1 end}end",
    menu="return function()return {install=function()end}end",
    voxel="return function()return {install=function()end}end",
  }
  function mod:read(path)
    local name=path:match('^src/(.-)%.lua$')
    if main and stubs[name]then return stubs[name]end
    return read(root..'/'..path)
  end
  local function include(name)
    if not modules[name]then modules[name]=assert(load(mod:read('src/'..name..'.lua')))()(mod,include)end
    return modules[name]
  end
  return mod,settings,emit,include,calls
end

local mod,settings,emit,include=fixture()
local provider=include('overworld_sprites')
eq(provider.version,1,'versioned public resident API')
local sprites=include('sprites')
local faces={down=0,left=1,right=2,up=3}
local expected={
  g9={path='assets/g9rpsprites/113-normal.png',w=64,h=64,scale=.5,ax=32,ay=64,split=48},
  ee={path='assets/ee/CHANSEY.png',w=32,h=32,scale=1,ax=16,ay=32,split=24},
  companion={path='assets/companion/chansey.png',w=24,h=23,scale=1,ax=12,ay=19,split=11},
}
local previous
for _,source in ipairs({'g9','ee','companion'})do
  settings.wild_sprites=source
  emit('mod.options_changed',{mod=mod.id,key='wild_sprites',value=source})
  if previous then check(not previous:isValid(),'changed selected art revokes the previous lease')end
  local p=assert(provider.prepare(113,{role='resident'}));local e=expected[source]
  check(p:isValid(),'prepared current selection is valid')
  eq(p,provider:prepare(113,{role='resident'}),'dot and colon calls return the same cached descriptor')
  eq(p.path,e.path,'actual selected Chansey art')
  eq(p.selectedSource,source,'selected style is recorded before any resident override')
  eq(p.source,source,'separate wild-art selection')
  eq(p.width,e.w,'native frame width');eq(p.height,e.h,'native frame height')
  eq(p.scale,e.scale,'canonical scale');eq(p.anchorX,e.ax,'canonical horizontal anchor')
  eq(p.anchorY,e.ay,'canonical vertical anchor');eq(p.splitY,e.split,'native split position')
  eq(p.footY,Version.generation()==3 and 16 or 12,'native generation foot anchor')
  eq(p.trueColor,true,'prepared sheet is RGB artwork')
  local native=sprites:get(113,{national=113,species='WILDFOLLOWERS_RESIDENT',follower=false})
  eq(p.image,native.image,'borrow the canonical pooled image')
  for facing,row in pairs(faces)do
    eq(p.quads[facing],native.quads[facing][0],'borrow the canonical full standing quad')
    local x,y,w,h=p.quads[facing]:getViewport()
    eq(x,0,'standing column');eq(y,row*e.h,'actual facing row');eq(w,e.w,'full frame width');eq(h,e.h,'full frame height')
    x,y,w,h=p.oamQuads.top[facing]:getViewport()
    eq(x,0,'top column');eq(y,row*e.h,'top row');eq(w,e.w,'top keeps full width');eq(h,e.split,'top height')
    x,y,w,h=p.oamQuads.bottom[facing]:getViewport()
    eq(x,0,'bottom column');eq(y,row*e.h+e.split,'bottom starts immediately after top')
    eq(w,e.w,'bottom keeps full width');eq(h,e.h-e.split,'bottom completes frame')
    eq(p.oamOffsetY.top,0,'top retains origin');eq(p.oamOffsetY.bottom,e.split,'bottom draw offset')
  end
  local r0,i0,q0=reads,images,quads
  for _=1,1000 do
    check(p.isValid(),'warm validity has no resource lookup')
    eq(provider.prepare(113,{role='resident'}),p,'warm preparation returns cached descriptor')
  end
  eq(reads,r0,'warm checks read no files');eq(images,i0,'warm checks load no images');eq(quads,q0,'warm checks allocate no quads')
  settings.enabled=false
  emit('mod.options_changed',{mod=mod.id,key='enabled',value=false})
  check(p:isValid(),'art remains available with simulation disabled')
  settings.follower_sprites=source=='g9'and'ee'or'g9'
  emit('mod.options_changed',{mod=mod.id,key='follower_sprites',value=settings.follower_sprites})
  check(p:isValid(),'follower-art choices do not change resident art')
  emit('mod.options_changed',{mod='another_mod',key='wild_sprites'})
  check(p:isValid(),'another mod cannot invalidate this provider selection')
  previous=p
end
-- A compact clinic resident can request EE only while Companion is selected.
-- Another resident and all ordinary wilds/followers keep the chosen artwork.
local ordinary=assert(provider.prepare(113,{role='resident'}))
local compactOptions={role='resident',sourceOverrides={companion='ee'}}
local compact=assert(provider.prepare(113,compactOptions))
eq(compact.selectedSource,'companion','resident override retains the raw selected style')
eq(compact.source,'ee','resident override selects the requested compact source')
eq(compact.path,expected.ee.path,'clinic resident uses actual EE Chansey artwork')
eq(compact.width,32,'EE override retains native width');eq(compact.height,32,'EE override retains native height')
eq(compact.scale,1,'EE override retains native pixels');eq(compact.anchorX,16,'EE override anchor X')
eq(compact.anchorY,32,'EE override anchor Y');eq(compact.splitY,24,'EE override OAM split')
check(compact~=ordinary,'different actual source gets a different cached descriptor')
check(compact:isValid()and ordinary:isValid(),'default and overridden residents can coexist')
eq(provider.prepare(113,{sourceOverrides={companion='ee',g9='ee'}}),compact,'cache keys use selected and actual source values, not options-table identity')
eq(provider.prepare(113,{sourceOverrides={companion='unknown'}}),ordinary,'unknown override values retain the selected source')
eq(sprites:get(113,{species='WILDFOLLOWERS_RESIDENT',follower=false}).path,expected.companion.path,'resident override does not change ordinary Companion wilds')
eq(sprites:get(113,{species='WILDFOLLOWERS_RESIDENT',follower=true}).path,expected.g9.path,'resident override does not change ordinary follower choices')
eq(provider.prepare(113),ordinary,'default resident cache is not overwritten by a compact resident')
for facing,row in pairs(faces)do
  local x,y,w,h=compact.quads[facing]:getViewport()
  eq(x,0,'compact standing column');eq(y,row*32,'compact facing row');eq(w,32,'compact full width');eq(h,32,'compact full height')
  x,y,w,h=compact.oamQuads.top[facing]:getViewport()
  eq(y,row*32,'compact top facing');eq(h,24,'compact top height')
  x,y,w,h=compact.oamQuads.bottom[facing]:getViewport()
  eq(y,row*32+24,'compact bottom follows top');eq(h,8,'compact bottom height')
end
local rr,ii,qq=reads,images,quads
for _=1,1000 do
  check(compact:isValid()and ordinary:isValid(),'coexisting resident leases stay warm and valid')
  eq(provider.prepare(113,compactOptions),compact,'compact preparation is cached')
end
eq(reads,rr,'compact warm path performs no file IO');eq(images,ii,'compact warm path loads no image');eq(quads,qq,'compact warm path constructs no quad')
settings.wild_sprites='ee'
check(not compact:isValid(),'raw selection change invalidates a lease even when its EE artwork is unchanged')
check(not ordinary:isValid(),'raw selection change also invalidates the default resident')
for _,raw in ipairs({'g9','ee'})do
  settings.wild_sprites=raw
  emit('mod.options_changed',{mod=mod.id,key='wild_sprites',value=raw})
  local unchanged=assert(provider.prepare(113))
  eq(provider.prepare(113,compactOptions),unchanged,'Companion-only policy leaves other styles unchanged')
  eq(unchanged.selectedSource,raw,'other selected styles remain accurately recorded')
  eq(unchanged.source,raw,'other sources are not overridden')
end
settings.wild_sprites='companion'
emit('mod.options_changed',{mod=mod.id,key='wild_sprites',value='companion'})
previous=assert(provider.prepare(113))
settings.wild_sprites='g9'
check(not previous:isValid(),'direct setting changes are detected even without an event')
local prepared=assert(provider.prepare(113,{role='resident'}))
check(prepared:isValid(),'preparing direct setting changes refreshes the generation')
local r0,i0,q0=reads,images,quads
for _,bad in ipairs({0,-1,1026,1.25,'113',math.huge})do eq(provider.prepare(bad,{role='resident'}),nil,'invalid National identity rejected')end
eq(provider.prepare(nil),nil,'missing National identity rejected')
eq(provider.prepare(113,{role='follower'}),nil,'resident-only contract rejects another actor role')
eq(provider.prepare(113,'resident'),nil,'invalid options type rejected')
eq(provider.prepare(113,{sourceOverrides='ee'}),nil,'invalid override table rejected without IO')
eq(reads,r0,'invalid requests do no IO');eq(images,i0,'invalid requests load no images');eq(quads,q0,'invalid requests create no quads')
Runtime.hooks:removeOwner(mod.id)
check(not prepared:isValid(),'loader owner rollback revokes old borrowed artwork')
eq(provider.prepare(113),nil,'rolled-back provider cannot issue another lease')

mod,settings,emit,include=fixture()
provider=include('overworld_sprites');prepared=assert(provider.prepare(113))
Runtime.hooks=Hooks.new()
check(not prepared:isValid(),'replacing the loader bus invalidates old references')
eq(provider.prepare(113),nil,'an old provider cannot attach to a new loader')

mod,settings,emit,include=fixture()
provider=include('overworld_sprites');prepared=assert(provider.prepare(113))
local release0=releases
provider.dispose();provider:dispose()
check(not prepared:isValid(),'explicit disposal revokes old descriptors')
eq(provider.prepare(113),nil,'disposed provider declines requests')
eq(releases,release0,'disposal does not release shared follower/wild images or quads')

local calls
mod,settings,emit,include,calls=fixture();calls.missing=true
provider=include('overworld_sprites')
eq(provider.prepare(113),nil,'unavailable native artwork allows consumer fallback')

mod,settings,emit,include,calls=fixture(true)
_G.__residentCalls=calls
assert(load(read(root..'/main.lua')))()(mod)
eq(mod.exports.version,'3.4.8','entry point and manifest version advance together')
eq(mod.exports.overworldSprites.version,1,'actual entry point publishes prepared resident API')
eq(mod.exports.status(),'old-status','existing public status semantics retained')
mod.exports.clearAll();eq(calls.clear,1,'existing public clearAll retained')
prepared=assert(mod.exports.overworldSprites.prepare(113,{role='resident'}))
mod.exports.dispose()
check(not prepared:isValid(),'existing public disposal also revokes resident leases')
eq(calls.controllerDisposed,1,'controller disposal retained');eq(calls.musicDisposed,1,'music disposal retained')
_G.__residentCalls=nil
print('PASS prepared overworld sprite API '..game..': '..checks..' checks')
return checks
