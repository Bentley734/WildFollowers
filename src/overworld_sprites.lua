-- Borrowed, prepared artwork for other mods' stationary overworld residents.
-- The caller owns its placement; this API never publishes or moves an actor.
return function(mod,include)
  local Sprites=include('sprites')
  local Version=require('src.core.GameVersion')
  local Runtime=require('src.mods.Runtime')
  local hooks=Runtime.hooks
  local ownerEpoch=hooks and hooks.ownerEpoch and hooks:ownerEpoch(mod.id)
  local game=Version.get()
  local footY=Version.generation()==3 and 16 or 12
  local disposed,revision=false,0
  local cache={}
  local P={version=1}
  local faces={down=0,left=1,right=2,up=3}

  local function selection()
    local choice=mod.options:get('wild_sprites')
    return (choice=='ee' or choice=='companion') and choice or 'g9'
  end
  local selected=selection()
  local function alive()
    return not disposed and Runtime.hooks==hooks and Version.get()==game
      and (ownerEpoch==nil or hooks:ownerEpoch(mod.id)==ownerEpoch)
  end
  local function invalidate()
    revision=revision+1
    cache={}
  end

  -- Both documented dot calls and conventional colon calls are accepted.
  function P.prepare(first,second,third)
    local national,options=first,second
    if first==P then national,options=second,third end
    if not alive() or type(national)~='number' or national%1~=0
      or national<1 or national>1025 or (options~=nil and type(options)~='table')
      or (options and options.sourceOverrides~=nil and type(options.sourceOverrides)~='table')
      or (options and options.role~=nil and options.role~='resident') then return nil end
    local selectedSource=selection()
    if selectedSource~=selected then selected=selectedSource;invalidate() end
    local override=options and options.sourceOverrides and options.sourceOverrides[selectedSource]
    local source=(override=='g9' or override=='ee' or override=='companion') and override or selectedSource
    local choices=cache[selectedSource]
    if not choices then choices={};cache[selectedSource]=choices end
    local entries=choices[source]
    if not entries then entries={};choices[source]=entries end
    if entries[national] then return entries[national] end

    -- A resident requests the normal National-number sheet, not a party
    -- member's form, gender or shiny data. Overrides affect only this request.
    local actor={national=national,species='WILDFOLLOWERS_RESIDENT',follower=false}
    local r=Sprites:get(national,actor,source)
    if not r then return nil end
    local iw,ih=r.image:getDimensions()
    local split=math.max(0,math.min(r.h,r.anchorY-8/r.scale))
    local token=revision
    local prepared={version=1,national=national,role='resident',selectedSource=selectedSource,source=source,path=r.path,
      image=r.image,width=r.w,height=r.h,scale=r.scale,anchorX=r.anchorX,
      anchorY=r.anchorY,footY=footY,trueColor=true,splitY=split,
      quads={},oamQuads={top={},bottom={}},oamOffsetY={top=0,bottom=split},
      oamHeight={top=split,bottom=r.h-split}}
    for facing,row in pairs(faces) do
      prepared.quads[facing]=r.quads[facing][0]
      if split>0 then
        prepared.oamQuads.top[facing]=love.graphics.newQuad(0,row*r.h,r.w,split,iw,ih)
      end
      if split<r.h then
        prepared.oamQuads.bottom[facing]=love.graphics.newQuad(0,row*r.h+split,r.w,r.h-split,iw,ih)
      end
    end
    -- Cheap enough to call before drawing: no file/asset lookup, quad creation
    -- or mod-handle allocation. Removing this mod's hooks revokes old leases.
    function prepared.isValid()
      return alive() and revision==token and selection()==selectedSource
    end
    entries[national]=prepared
    return prepared
  end

  function P.dispose()
    if disposed then return end
    disposed=true
    invalidate()
    -- Images and full quads belong to the canonical sprite cache; never release
    -- borrowed resources that active followers or wilds may still be using.
  end
  mod.events:on('mod.options_changed',function(ev)
    if disposed or (ev and ev.mod~=mod.id) then return end
    if not ev or ev.key==nil or ev.key=='wild_sprites' then
      selected=selection()
      invalidate()
    end
  end)
  return P
end
