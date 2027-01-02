SLASH_WOWLANDER1="/wowlander"
-- Shared with ClassLayout.lua. managed holds the keys a class layout owns.
local _,ns=...
ns.managed={}
ns.idle="CLICK WoWLanderIdle:Keybind"
-- Moonlander view. Each action is backed by a real action slot, including
-- macros, consumables and lower spell ranks dragged here by the player.
local ui=CreateFrame("Frame","WoWLanderFrame",UIParent)
ui:SetSize(846,362)
ui:SetMovable(true)
ui:SetClampedToScreen(true)
ui:SetFrameStrata("LOW")
ui:Hide()
local buttons,originals={},{}
local cfg
local function box(parent,layer,r,g,b,a)
    local t=parent:CreateTexture(nil,layer)
    t:SetAllPoints()
    t:SetColorTexture(r,g,b,a)
    return t
end
-- SLUG draws glyphs as vectors, which keeps small and rotated text sharp.
-- Its outline draws stray lines on rotated text, which gets a shadow instead.
local function setFont(f,size)
    if f.tilted and f:SetFont(STANDARD_TEXT_FONT,size,"SLUG") then return end
    if not f:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE, SLUG") then f:SetFont(STANDARD_TEXT_FONT,size,"OUTLINE") end
end
local function label(parent,size,point,x,y)
    local f=parent:CreateFontString(nil,"OVERLAY")
    setFont(f,size)
    f:SetPoint(point,parent,point,x,y)
    f:SetTextColor(1,.85,.55)
    return f
end
-- Shrink text until it fits its key.
local function fit(f,size,width)
    setFont(f,size)
    while size>6 and f:GetStringWidth()>width do
        size=size-1
        setFont(f,size)
    end
end
-- Oryx stores the left half first, then the right half. Positions here
-- are one-based. Only ordinary WoW key chords participate in bindings.
local aliases={
    EQUAL="=",MINUS="-",BSPC="BACKSPACE",BSLS=string.char(92),SCLN=";",
    QUOTE="'",COMMA=",",DOT=".",SLASH="/",LBRC="[",RBRC="]",GRAVE=string.char(96),PGUP="PAGEUP",PGDN="PAGEDOWN",
    LEFT_CTRL="CTRL",RIGHT_CTRL="CTRL",LEFT_SHIFT="SHIFT",RIGHT_SHIFT="SHIFT",
    LEFT_ALT="ALT",RIGHT_ALT="ALT",LEFT_GUI="Win",RIGHT_GUI="Win",
    ALL_T="Hyper",CW_TOGG="Caps",NONE="None",KC_NO="None",MACRO="Macro"
}
local function decode(code)
    local prefix,raw=code:match("^(.-)KC_(.+)$")
    if not raw then return aliases[code] or code end
    return prefix..(aliases[raw] or raw)
end
local function profile()
    local data=WoWLanderLayout
    if type(data)~="table" or type(data.keys)~="table" or #data.keys~=72 then return end
    local map={}
    for i,pair in ipairs(data.keys) do
        if type(pair)~="table" or type(pair[1])~="string" or type(pair[2])~="string" then return end
        local key=decode(pair[1]~="" and pair[1] or pair[2])
        if key=="" then return end
        map[i]=key
    end
    return map
end
local function layoutName()
    local data=WoWLanderLayout
    if not profile() then return "Built-in layout" end
    return data.source.."  /  "..data.id.."/"..data.revision.."  /  "..(data.layer or "Game")
end
local function binding(key)
    if key=="" or key=="None" or key=="Macro" or key=="Caps" or key=="Hyper" or key:match("^L%d+$") or key:find("Win") or key:find("WIN%-") then return "" end
    local command=GetBindingAction(key,true) or ""
    return command==ns.idle and "" or command
end
local function art(parent,layer,path,w,h,point,x,y)
    local t=parent:CreateTexture(nil,layer)
    t:SetTexture("Interface/"..path)
    t:SetSize(w,h)
    t:SetPoint(point,parent,point,x,y)
    return t
end
local function actionRim(parent,size)
    local t=art(parent,"OVERLAY","Buttons/UI-Quickslot2",size,size,"CENTER",0,0)
    -- Use the standalone Quickslot art. A skinned action button may
    -- refer to an atlas containing many unrelated slices.
    return t
end
-- Blizzard controls the XP strip, bags, menu, artwork and end caps.
-- The keyboard follows the native bar and has no top-level window art.
local function position()
    -- Convert native frame coordinates to this frame's scaled units.
    -- Reading its top keeps the XP strip independent of the add-on.
    ui:SetScale(cfg.scale or .72)
    ui:ClearAllPoints()
    local bottom=65
    local rail=MainStatusTrackingBarContainer
    if not rail or not rail:IsShown() then rail=MicroMenuContainer end
    if rail and rail.GetTop and rail:GetTop() then
        bottom=rail:GetTop()*rail:GetEffectiveScale()/UIParent:GetEffectiveScale()
    end
    ui:SetPoint("BOTTOM",UIParent,"BOTTOM",cfg.x or 0,cfg.y or (bottom+3)/ui:GetScale())
end
local function page()
    local bonus=GetBonusBarOffset and GetBonusBarOffset() or 0
    if bonus>0 then return bonus+6 end
    return GetActionBarPage() or 1
end
-- Modifier layers. Every key has one action per combination of Alt, Ctrl and
-- Shift. All of them are worked out ahead of time, because buttons can't be
-- changed in combat. The names follow the order WoW uses in bindings.
local layerNames={"","SHIFT-","CTRL-","ALT-","CTRL-SHIFT-","ALT-SHIFT-","ALT-CTRL-","ALT-CTRL-SHIFT-"}
local visible=""
local function withMods(layer,key)
    if layer=="" then return key end
    local has={}
    for mod in layer:gmatch("%u+") do has[mod]=true end
    while true do
        local mod,rest=key:match("^(%u+)%-(.+)$")
        if mod~="ALT" and mod~="CTRL" and mod~="SHIFT" then break end
        has[mod]=true
        key=rest
    end
    return (has.ALT and "ALT-" or "")..(has.CTRL and "CTRL-" or "")..(has.SHIFT and "SHIFT-" or "")..key
end
-- What a key does when nothing is stripped from it.
local function lookup(key)
    local entry={key=key,source=key,fixed=cfg.slots[key]}
    entry.command=entry.fixed and "" or binding(key)
    entry.index=tonumber(entry.command:match("^ACTIONBUTTON(%d+)$"))
    local bar,num=entry.command:match("^MULTIACTIONBAR(%d+)BUTTON(%d+)$")
    local base=({60,48,24,36,144,156,168})[tonumber(bar)]
    if base then entry.fixed=base+tonumber(num) end
    return entry
end
-- A combination without a binding does what it would do with fewer modifiers
-- held. The game decides which ones it ignores.
local function within(name,layer)
    for mod in name:gmatch("%u+") do
        if not layer:find(mod,1,true) then return false end
    end
    return true
end
local function inherit(entry,layers,layer)
    local actual=C_KeyBindings and C_KeyBindings.GetBindingByKey and C_KeyBindings.GetBindingByKey(entry.key)
    local from=layers[""]
    if actual then
        for _,name in ipairs(layerNames) do
            local other=layers[name]
            if name~="" and other and not other.inherited and within(name,layer) and GetBindingAction(other.key,true)==actual then from=other end
        end
    end
    return {key=entry.key,source=from.source,fixed=from.fixed,index=from.index,command=from.command,inherited=true,from=from}
end
local function setAttribute(b,name,value)
    if b.set[name]==value then return end
    b.set[name]=value
    b:SetAttribute(name,value)
end
local function slotFor(b)
    if b.fixed then return b.fixed end
    if b.index then return (page()-1)*12+b.index end
end
local function showLayer(b)
    local entry=b.layers[visible]
    b.key,b.source,b.index,b.fixed,b.command,b.inherited=entry.key,entry.source,entry.index,entry.fixed,entry.command,entry.inherited
    b.runs=(entry.from or entry).runs
    b.initialized=false
    b:SetAlpha(entry.faded and .4 or 1)
end
local reserved={STRAFELEFT=1,STRAFERIGHT=1,MOVEFORWARD=1,MOVEBACKWARD=1,TURNLEFT=1,TURNRIGHT=1,JUMP=1,TOGGLEGAMEMENU=1,OPENCHAT=1}
local unusable={SHIFT=1,CTRL=1,ALT=1,LCTRL=1,RCTRL=1,LSHIFT=1,RSHIFT=1,LALT=1,RALT=1,Win=1,RWIN=1,Hyper=1,Caps=1,CAPSLOCK=1,Macro=1,None=1}
function ns.Usable(key)
    if not key then return false end
    for _,mod in ipairs({"ALT","CTRL","SHIFT"}) do key=key:gsub("^"..mod.."%-(.)","%1") end
    return key~="" and not unusable[key] and not key:match("^L%d+$") and not key:find("WIN%-")
end
local function canAssign(key,command)
    return ns.Usable(key) and not reserved[command]
end
local function resolve(b)
    local layers={}
    for _,name in ipairs(layerNames) do
        local entry=lookup(withMods(name,b.base))
        if name~="" and not entry.index and not entry.fixed and entry.command=="" then
            entry=inherit(entry,layers,name)
        end
        local ok=canAssign(entry.key,entry.command)
        if name=="" then entry.faded=not (entry.index or entry.fixed or ok)
        else entry.faded=entry.inherited or not (entry.index or entry.fixed or ok) end
        layers[name]=entry
    end
    b.layers=layers
end
-- Clicking a key without an action runs its binding. Secure clicks and macros
-- come first because they also work in combat.
local clicks={TOGGLECHARACTER0="CharacterMicroButton",TOGGLESPELLBOOK="SpellbookMicroButton",TOGGLETALENTS="TalentMicroButton",TOGGLEPROFESSIONBOOK="ProfessionMicroButton",TOGGLELEGACYSYSTEM="LegacyMicroButton",TOGGLEQUESTLOG="QuestLogMicroButton",TOGGLEGUILDTAB="GuildMicroButton",TOGGLEGROUPFINDER="LFDMicroButton",TOGGLECOLLECTIONS="CollectionsMicroButton",TOGGLEGAMEMENU="MainMenuMicroButton"}
local macros={TARGETNEARESTENEMY="/targetenemy",TARGETNEARESTFRIEND="/targetfriend",TARGETLASTTARGET="/targetlasttarget",ASSISTTARGET="/assist",ATTACKTARGET="/startattack",TARGETSELF="/target player"}
local keyboardOnly={TOGGLEAUTORUN=1,TOGGLERUN=1,TOGGLE_VOICE_PUSH_TO_TALK=1}
local function runnable(command)
    if keyboardOnly[command] then return false end
    for _,prefix in ipairs({"TOGGLE","OPEN","REPLY","CHAT","SCREENSHOT","PAWN_"}) do
        if command:sub(1,#prefix)==prefix then return true end
    end
    return false
end
local function setLayerAction(b,name,entry)
    -- Modified attributes look like "shift-type*". Without one, the secure
    -- template falls back to the plain attribute, like the key itself does.
    local prefix,suffix=name:lower(),name=="" and "" or "*"
    local kind,action,frame,macro
    if not (entry.inherited and entry.from==b.layers[""]) then
        if entry.index or entry.fixed then
            kind,action="action",entry.fixed or (page()-1)*12+entry.index
        else
            frame=clicks[entry.command] and _G[clicks[entry.command]]
            if entry.command=="TOGGLEWORLDMAP" then frame=MinimapCluster and MinimapCluster.ZoneTextButton end
            macro=macros[entry.command]
            -- An empty type stops a layer from using the plain key's action.
            kind=frame and "click" or macro and "macro" or name~="" and "" or nil
            entry.runs=not frame and not macro and entry.command~=""
        end
    end
    setAttribute(b,prefix.."type"..suffix,kind)
    setAttribute(b,prefix.."clickbutton"..suffix,frame)
    setAttribute(b,prefix.."macrotext"..suffix,macro)
    if not entry.index then setAttribute(b,prefix.."action"..suffix,action) return end
    -- The stance driver changes these too, so they are always written.
    b:SetAttribute(prefix.."action"..suffix,action)
    b.set[prefix.."action"..suffix]=nil
    return "self:SetAttribute('"..prefix.."action"..suffix.."',p+"..entry.index..")"
end
local function setAction(b)
    local paged={}
    for _,name in ipairs(layerNames) do
        paged[#paged+1]=setLayerAction(b,name,b.layers[name])
    end
    if #paged>0 then
        setAttribute(b,"_onstate-page","local p=(tonumber(newstate)-1)*12 "..table.concat(paged," "))
        if not b.driver then
            RegisterStateDriver(b,"page","[bonusbar:1] 7; [bonusbar:2] 8; [bonusbar:3] 9; [bonusbar:4] 10; [bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; 1")
            b.driver=true
        end
    elseif b.driver then
        UnregisterStateDriver(b,"page")
        b.driver=nil
    end
end
-- Turns a key's click off for the length of one edit.
local function blockAction(b)
    for _,name in ipairs(layerNames) do
        setAttribute(b,name=="" and "type" or name:lower().."type*",name~="" and "" or nil)
    end
end
local function runCommand(b)
    if not b.runs then return end
    if runnable(b.command) then
        if not InCombatLockdown() then RunBinding(b.command) end
    else
        UIErrorsFrame:AddMessage("WoW only allows that from the keyboard.",1,.1,.1)
    end
end
local movement={STRAFELEFT="Left",STRAFERIGHT="Right",MOVEFORWARD="Fwd",MOVEBACKWARD="Back",JUMP="Jump",TARGETNEARESTENEMY="Target"}
-- Square icons for keys that open a panel. Panels with a button on the game's
-- menu use that button's art instead, when it is there.
local panelIcons={
    {"^TOGGLECHARACTER%d","INV_Chest_Chain"},
    {"^TOGGLESPELLBOOK$","INV_Misc_Book_09"},
    {"^TOGGLETALENTS$","Ability_Marksmanship"},
    {"^TOGGLEPROFESSIONBOOK$","Trade_BlackSmithing"},
    {"^TOGGLELEGACYSYSTEM$","INV_Shield_06"},
    {"^TOGGLEQUESTLOG$","INV_Misc_Note_01"},
    {"^TOGGLEGUILDTAB$","INV_Shirt_GuildTabard_01"},
    {"^TOGGLESOCIAL$","INV_Letter_15"},
    {"^TOGGLEGROUPFINDER$","INV_Misc_GroupLooking"},
    {"^TOGGLECOLLECTIONS","Ability_Mount_RidingHorse"},
    {"^TOGGLEGAMEMENU$","INV_Misc_Gear_01"},
    {"^TOGGLEWORLDMAP$","INV_Misc_Map_01"},
    {"^TOGGLEBACKPACK$","INV_Misc_Bag_08"},
    {"^TOGGLEBAG%d$","INV_Misc_Bag_08"},
    {"^OPENALLBAGS$","INV_Misc_Bag_08"},
    {"^TOGGLEKEYRING$","INV_Misc_Key_04"}
}
local function panelIcon(command)
    for _,entry in ipairs(panelIcons) do
        if command:match(entry[1]) then return "Interface/Icons/"..entry[2] end
    end
end
-- Menu art is 32x41 with the picture at most 28 tall, so this fills a key.
local menuScale=1.2
local function menuTexture(b,name,w,h,y)
    local t=b[name]
    if not t then
        t=b:CreateTexture(nil,"ARTWORK",nil,name=="emblem" and 2 or 1)
        t:SetSize(w*menuScale,h*menuScale)
        t:SetPoint("CENTER",0,y*menuScale)
        b[name]=t
    end
    t:Show()
    return t
end
-- Returns false if the menu has no art for this panel.
local function showMenuArt(b,command)
    for _,name in ipairs({"menu","portrait","emblem"}) do
        if b[name] then b[name]:Hide() end
    end
    if not command then return false end
    if command:match("^TOGGLECHARACTER%d") then
        -- Cropped and rounded like the menu's portrait, which can't be turned.
        if b.angle then return false end
        local fresh=not b.portrait
        local t=menuTexture(b,"portrait",18,26,0)
        if fresh then
            t:SetTexCoord(.2,.8,.0666,.9)
            local mask=b:CreateMaskTexture()
            mask:SetAtlas("UI-HUD-MicroMenu-Portrait-Mask")
            mask:SetSize(35*menuScale,65*menuScale)
            mask:SetPoint("CENTER")
            t:AddMaskTexture(mask)
        end
        SetPortraitTexture(t,"player")
        return true
    end
    if command:match("^TOGGLECOLLECTIONS") then command="TOGGLECOLLECTIONS" end
    local native=clicks[command] and _G[clicks[command]]
    local atlas=native and native.textureName and "UI-HUD-MicroMenu-"..native.textureName.."-Up"
    if not atlas or not C_Texture.GetAtlasInfo(atlas) then return false end
    local t=menuTexture(b,"menu",32,41,0)
    t:SetAtlas(atlas)
    if b.angle then t:SetRotation(b.angle) end
    -- A guild's banner has its own color and emblem.
    local r,g,blue=native:GetNormalTexture():GetVertexColor()
    t:SetVertexColor(r,g,blue)
    if command=="TOGGLEGUILDTAB" and not b.angle and native.Emblem and native.Emblem:IsShown() then
        SetSmallGuildTabardTextures("player",menuTexture(b,"emblem",12,14,2))
    end
    return true
end
-- The glow on abilities the game marks as ready is Blizzard's own. It can't be
-- turned, so tilted keys get a pulsing border.
local function setAlert(b,on)
    if on==(b.alerting or false) then return end
    b.alerting=on
    if not b.alert then
        if b.angle then
            b.alert=CreateFrame("Frame",nil,b)
            b.alert:SetAllPoints()
            local border=art(b.alert,"OVERLAY","Buttons/UI-ActionButton-Border",76,76,"CENTER",0,0)
            border:SetBlendMode("ADD")
            border:SetVertexColor(1,.95,.4)
            border:SetRotation(b.angle)
            b.alert.ProcStartAnim=b.alert:CreateAnimationGroup()
            b.alert.ProcStartAnim:SetLooping("BOUNCE")
            local fade=b.alert.ProcStartAnim:CreateAnimation("Alpha")
            fade:SetFromAlpha(1)
            fade:SetToAlpha(.25)
            fade:SetDuration(.45)
        else
            b.alert=CreateFrame("Frame",nil,b,"ActionButtonSpellAlertTemplate")
            b.alert:SetSize(56,56)
            b.alert:SetPoint("CENTER")
        end
    end
    b.alert:SetShown(on)
    if on then b.alert.ProcStartAnim:Play() else b.alert.ProcStartAnim:Stop() end
end
-- Cast progress, interrupts and ground targeting, also Blizzard's.
local function effects(b)
    if b.angle then return end
    if not b.fx then
        -- Made for 45 pixel buttons.
        local holder=CreateFrame("Frame",nil,b)
        holder:SetSize(45,45)
        holder:SetPoint("CENTER")
        holder:SetScale(40/45)
        -- The finishing burst calls this on its button.
        holder.StopSpellCastAnim=function() end
        b.fx={}
        for name,template in pairs({cast="ActionButtonCastingAnimFrameTemplate",reticle="ActionButtonTargetReticleFrameTemplate",interrupt="ActionButtonInterruptTemplate"}) do
            b.fx[name]=CreateFrame("Frame",nil,holder,template)
            b.fx[name]:Hide()
        end
        b.fx.interrupt:SetAllPoints()
        -- The template's own handler expects one of Blizzard's buttons.
        b.fx.cast:SetScript("OnHide",function() b.cool:SetSwipeColor(0,0,0,.64) end)
    end
    return b.fx
end
local function stopEffects(b)
    b.castType=nil
    if b.fx then for _,f in pairs(b.fx) do f:Hide() end end
end
local function isSecret(v) return issecretvalue and issecretvalue(v) end
local function startCast(b,kind)
    local _,_,_,start=(kind=="Cast" and UnitCastingInfo or UnitChannelInfo)("player")
    local fx=start and not isSecret(start) and effects(b)
    if not fx then return end
    stopEffects(b)
    b.cool:SetSwipeColor(0,0,0,0)
    fx.cast:Setup(kind=="Cast" and 1 or 2)
    b.castType=kind
end
local function endCast(b,kind,finished)
    if b.fx then b.fx.reticle:Hide() end
    if b.castType~=kind then return end
    b.castType=nil
    if not finished then b.fx.cast:Hide()
    elseif b.fx.cast.Fill.CastingAnim:IsPlaying() then b.fx.cast:FinishAnimAndPlayBurst() end
end
local castEvents={
    UNIT_SPELLCAST_START=function(b) startCast(b,"Cast") end,
    UNIT_SPELLCAST_CHANNEL_START=function(b) startCast(b,"Channel") end,
    UNIT_SPELLCAST_STOP=function(b) endCast(b,"Cast",false) end,
    UNIT_SPELLCAST_SUCCEEDED=function(b) endCast(b,"Cast",true) end,
    UNIT_SPELLCAST_CHANNEL_STOP=function(b) endCast(b,"Channel",true) end,
    UNIT_SPELLCAST_INTERRUPTED=function(b)
        local fx=effects(b)
        if not fx then return end
        stopEffects(b)
        fx.interrupt:Show()
    end,
    UNIT_SPELLCAST_RETICLE_TARGET=function(b)
        local fx=effects(b)
        if fx then fx.interrupt:Hide() fx.reticle:Setup() end
    end,
    UNIT_SPELLCAST_RETICLE_CLEAR=function(b) if b.fx then b.fx.reticle:Hide() end end
}
local function castEvent(event,unit,_,spell)
    if unit~="player" or not spell or isSecret(spell) then return end
    for _,b in ipairs(buttons) do
        local slot=slotFor(b)
        local kind,id=nil,nil
        if slot then kind,id=GetActionInfo(slot) end
        if kind=="item" then id=C_ActionBar.GetSpell(slot) end
        if kind and id==spell then castEvents[event](b) end
    end
end
local function setCooldown(frame,active,duration)
    if active then frame:SetCooldownFromDurationObject(duration) else frame:Clear() end
end
local function refreshButton(b)
    if not b.index and not b.fixed and b.initialized then return end
    b.initialized=true
    local slot=slotFor(b)

    local icon=slot and GetActionTexture(slot)
    if slot~=b.shownSlot then
        b.shownSlot=slot
        if slot then showMenuArt(b) end
        stopEffects(b)
    end
    b.icon:SetTexture(icon)
    b.icon:SetShown(icon~=nil)
    b.caption:SetText("")
    b.count:SetText("")
    if icon then
        local usable,power=C_ActionBar.IsUsableAction(slot)
        if usable then b.icon:SetVertexColor(1,1,1)
        elseif power then b.icon:SetVertexColor(.5,.5,1)
        else b.icon:SetVertexColor(.4,.4,.4) end
        local current,auto=C_ActionBar.IsCurrentAction(slot),C_ActionBar.IsAutoRepeatAction(slot)
        b.glow:SetShown((current or auto) and not C_ActionBar.IsAutoCastPetAction(slot))
        b.attacking=auto or (current and C_ActionBar.IsAttackAction(slot))
        b.equipped:SetShown(C_ActionBar.IsEquippedAction(slot))
        if C_ActionBar.UsesActionText(slot) then
            b.caption:SetText(C_ActionBar.GetActionText(slot) or "")
            fit(b.caption,10,34)
        end
        local kind,id,sub=GetActionInfo(slot)
        local spell=(kind=="spell" or kind=="macro" and sub=="spell") and id
        setAlert(b,spell and C_SpellActivationOverlay.IsSpellOverlayed(spell) or false)
        -- Times and counts are secret in combat. They can be passed on to the
        -- widgets, but comparing them is an error.
        b.count:SetText(C_ActionBar.GetActionDisplayCount(slot))
        local lost=C_ActionBar.GetActionLossOfControlCooldownInfo(slot)
        local normal=not lost.shouldReplaceNormalCooldown
        setCooldown(b.lost,lost.isActive,C_ActionBar.GetActionLossOfControlCooldownDuration(slot))
        setCooldown(b.charge,normal and C_ActionBar.GetActionCharges(slot).isActive,C_ActionBar.GetActionChargeDuration(slot))
        setCooldown(b.cool,normal and C_ActionBar.GetActionCooldown(slot).isActive,C_ActionBar.GetActionCooldownDuration(slot))
    else
        for _,f in ipairs({b.cool,b.charge,b.lost}) do f:Clear() end
        b.glow:Hide()
        b.equipped:Hide()
        b.attacking=false
        setAlert(b,false)
        if not slot then
            local panel=panelIcon(b.command)
            if showMenuArt(b,panel and b.command) then panel=nil end
            b.icon:SetTexture(panel)
            b.icon:SetVertexColor(1,1,1)
            b.icon:SetShown(panel~=nil)
            b.caption:SetText(movement[b.command] or "")
            fit(b.caption,10,36)
        end
    end
end
local function refresh()
    if not ui:IsShown() then return end
    for _,b in ipairs(buttons) do refreshButton(b) end
end
-- Panel keys show what the game's own button for that panel shows. Its hover
-- code only works under the mouse, so the text is put together again here.
local function updateMenuTip(b)
    -- Counting add-on memory is slow, so once a second like the game does.
    if GetTime()<b.nextTip then return end
    b.nextTip=GetTime()+1
    MainMenuBarPerformanceBarFrame_OnEnter(b)
end
local function panelTip(b)
    local command=b.command
    local native=clicks[command] and _G[clicks[command]]
    local red=RED_FONT_COLOR
    b.UpdateTooltip=nil
    if command=="TOGGLEGAMEMENU" and native and MainMenuBarPerformanceBarFrame_OnEnter then
        b.tooltipText,b.newbieText=native.tooltipText,native.newbieText
        b.nextTip=0
        b.UpdateTooltip=updateMenuTip
        return updateMenuTip(b)
    end
    local zone=command=="TOGGLEWORLDMAP" and MinimapCluster and MinimapCluster.ZoneTextButton
    if zone and Minimap_SetTooltip then
        -- This one only fills a tooltip that belongs to the zone button.
        GameTooltip:SetOwner(zone,"ANCHOR_LEFT")
        local kind,_,faction=C_PvP.GetZonePVPInfo()
        Minimap_SetTooltip(kind,faction)
        GameTooltip:AddLine(zone.tooltipText)
        GameTooltip:Show()
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("BOTTOMLEFT",b,"TOPRIGHT")
        return
    end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    if command=="TOGGLEBACKPACK" or command=="OPENALLBAGS" then
        GameTooltip_SetTitle(GameTooltip,MicroButtonTooltipText(BACKPACK_TOOLTIP,command))
        GameTooltip:AddLine(NUM_FREE_SLOTS:format(MainMenuBarBackpackButton and MainMenuBarBackpackButton.freeSlots or 0))
        return GameTooltip:Show()
    end
    -- Bag bindings count from the far end of the bag bar.
    local bag=tonumber(command:match("^TOGGLEBAG(%d)$"))
    local holder=bag and _G["CharacterBag"..(4-bag).."Slot"]
    if holder then
        if GameTooltip:SetInventoryItem("player",holder:GetID()) then
            local key=GetBindingKey(command)
            if key then GameTooltip:AppendText(NORMAL_FONT_COLOR:WrapTextInColorCode(" ("..GetBindingText(key)..")")) end
        else
            GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
            GameTooltip_SetTitle(GameTooltip,EQUIP_CONTAINER)
        end
        return GameTooltip:Show()
    end
    GameTooltip_SetTitle(GameTooltip,native and native.tooltipText or MicroButtonTooltipText(GetBindingName(command),command))
    if native and not native:IsEnabled() and not MICRO_BUTTONS_DISABLED then
        local reason=native.disabledTooltip
        if type(reason)=="function" then reason=reason(native) end
        if native.minLevel then reason=FEATURE_BECOMES_AVAILABLE_AT_LEVEL:format(native.minLevel) end
        if reason then GameTooltip:AddLine(reason,red.r,red.g,red.b,true) end
    end
    GameTooltip:Show()
end
local function tip(b)
    local slot=slotFor(b)
    if not slot and panelIcon(b.command) then return panelTip(b) end
    if not slot or not HasAction(slot) then return GameTooltip:Hide() end
    if GetCVar("UberTooltips")=="1" then GameTooltip_SetDefaultAnchor(GameTooltip,b) else GameTooltip:SetOwner(b,"ANCHOR_RIGHT") end
    b.UpdateTooltip=GameTooltip:SetAction(slot) and b.ShowTip or nil
    GameTooltip:Show()
end
-- The layer follows the held modifiers, except while typing.
local function updateLayer()
    local typing=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local held=typing and "" or (IsAltKeyDown() and "ALT-" or "")..(IsControlKeyDown() and "CTRL-" or "")..(IsShiftKeyDown() and "SHIFT-" or "")
    if held==visible then return end
    visible=held
    for _,b in ipairs(buttons) do
        showLayer(b)
        refreshButton(b)
        if b:IsMouseMotionFocus() then tip(b) end
    end
end
-- Mouse editing. Dragging picks an action up, left click or release places or
-- swaps it, right click discards it. All of it applies to the visible layer.
local function changed(b)
    refresh()
    if b:IsMouseOver() then tip(b) end
end
-- Keys without an action slot borrow an unused one when something is dropped
-- on them. The key is bound to it until the action is picked up again.
local customKeys=CreateFrame("Frame")
local function bindCustom()
    if InCombatLockdown() then return end
    ClearOverrideBindings(customKeys)
    if cfg.enabled then
        local done={}
        for _,b in ipairs(buttons) do
            for name,entry in pairs(b.layers) do
                local slot=cfg.slots[entry.key]
                if slot and not done[entry.key] then
                    done[entry.key]=true
                    -- A click name per layer, so the action stays the same if
                    -- a modifier is let go before the key.
                    local click=name=="" and "Keybind" or name:gsub("%-","")
                    setAttribute(b,"*type-"..click,"action")
                    setAttribute(b,"*action-"..click,slot)
                    SetOverrideBinding(customKeys,true,entry.key,"CLICK "..b:GetName()..":"..click)
                end
            end
        end
    end
    ns.BindClass()
end
ns.BindCustom=bindCustom
local function managed(key)
    if not ns.managed[key] then return false end
    UIErrorsFrame:AddMessage("Auto layout manages this key.",1,.1,.1)
    return true
end
local function pickUp(b)
    local slot=slotFor(b)
    if InCombatLockdown() or GetCursorInfo() or not slot or not HasAction(slot) or managed(b.source) then return end
    PickupAction(slot)
    if cfg.slots[b.source]==slot then
        cfg.slots[b.source]=nil
        ui:UpdateMode()
        bindCustom()
    end
    changed(b)
end
local function assign(b)
    if not canAssign(b.key,b.command) then
        UIErrorsFrame:AddMessage("That key is reserved and can't hold an action.",1,.1,.1)
        return
    end
    local used={}
    for _,other in ipairs(buttons) do
        for _,entry in pairs(other.layers) do
            if entry.fixed then used[entry.fixed]=true end
            if entry.index then used[(page()-1)*12+entry.index]=true end
        end
    end
    for _,slot in pairs(cfg.slots) do used[slot]=true end
    for _,range in ipairs({{145,180},{25,48},{13,24}}) do
        for slot=range[1],range[2] do
            if not used[slot] and not HasAction(slot) then
                pcall(PlaceAction,slot)
                if HasAction(slot) then
                    cfg.slots[b.key]=slot
                    ui:UpdateMode()
                    bindCustom()
                    return
                end
                if not GetCursorInfo() then return end
            end
        end
    end
    UIErrorsFrame:AddMessage("No free action slot for that key.",1,.1,.1)
end
local placedAt
local function justPlaced() return placedAt and GetTime()-placedAt<.1 end
local function place(b)
    if InCombatLockdown() or not GetCursorInfo() then return end
    -- A release can raise both a click and a drop. The second would undo a swap.
    if justPlaced() or managed(b.key) then return end
    placedAt=GetTime()
    -- An action shown from another layer stays where it is.
    local slot=not b.inherited and slotFor(b)
    if slot then PlaceAction(slot) else assign(b) end
    changed(b)
end
-- Editing clicks must not also cast, so the secure action is removed for the
-- length of one click. Combat clicks are left entirely to the secure template.
local function preClick(b,mouse,down)
    -- Key presses arrive as "Keybind" and always just use the action.
    if InCombatLockdown() or (mouse~="LeftButton" and mouse~="RightButton") then return end
    updateLayer()
    if down then
        b.dragged=nil
        b.carrying=nil
    end
    if GetCursorInfo() then b.carrying=true end
    if b.carrying or b.dragged then
        b.editing=true
        blockAction(b)
    end
end
local function postClick(b,mouse,down)
    if not b.editing then
        if mouse=="LeftButton" and not down then runCommand(b) end
        return
    end
    b.editing=nil
    if InCombatLockdown() then return end
    setAction(b)
    if down then return end
    if GetCursorInfo() then
        if mouse=="RightButton" then ClearCursor() changed(b)
        elseif mouse=="LeftButton" then place(b) end
    end
end
local short={None="",CTRL="Ctrl",ALT="Alt",TAB="Tab",UP="Up",END="End",HOME="Home",PAGEUP="PgUp",PAGEDOWN="PgDn",RCTRL="RCtl",RSHIFT="RSh",RWIN="Win",LCTRL="Ctl",RALT="Alt",ESCAPE="Esc",CAPSLOCK="Caps",BACKSPACE="Bksp",DELETE="Del",ENTER="Ent",SHIFT="Sh",SPACE="Spc",RIGHT="Rt",LEFT="Lt",DOWN="Dn"}
local function setLabel(b,key)
    local mods,base="",key
    while base:match("^%u+%-.") do
        mods=mods..base:sub(1,1).."+"
        base=base:gsub("^%u+%-","",1)
    end
    b.keyText:SetText(mods..(short[base] or base))
    fit(b.keyText,11,34)
end
local function makeKey(key,x,y)
    local b=CreateFrame("Button","WoWLanderKey"..(#buttons+1),ui,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
    b:SetSize(40,40)
    b:SetPoint("TOPLEFT",x,-y)
    b.key,b.base,b.set=key,key,{}
    local inside=box(b,"BORDER",.045,.039,.033,.79)
    b.inside=inside
    inside:ClearAllPoints()
    inside:SetPoint("TOPLEFT",1,-1)
    inside:SetPoint("BOTTOMRIGHT",-1,1)
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("TOPLEFT",2,-2)
    b.icon:SetPoint("BOTTOMRIGHT",-2,2)
    b.icon:SetTexCoord(0,1,0,1)
    b.rim=actionRim(b,66)
    b.glow=art(b,"OVERLAY","Buttons/UI-ActionButton-Border",68,68,"CENTER",0,0)
    b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(1,.78,.22)
    b.equipped=art(b,"OVERLAY","Buttons/UI-ActionButton-Border",68,68,"CENTER",0,0)
    b.equipped:SetBlendMode("ADD")
    b.equipped:SetVertexColor(0,1,0,.5)
    b.equipped:Hide()
    b.flash=b:CreateTexture(nil,"ARTWORK",nil,1)
    b.flash:SetTexture("Interface/Buttons/UI-QuickslotRed")
    b.flash:SetAllPoints(b.icon)
    b.flash:Hide()
    local function cooldown(red)
        local f=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate")
        f:SetAllPoints(b.icon)
        f:SetDrawBling(false)
        f:SetSwipeColor(red,0,0,.64)
        return f
    end
    b.cool,b.lost,b.charge=cooldown(0),cooldown(.17),cooldown(0)
    b.cool:SetDrawEdge(false)
    b.lost:SetEdgeTexture("Interface\\Cooldown\\UI-HUD-ActionBar-LoC")
    b.lost:SetHideCountdownNumbers(true)
    b.charge:SetDrawSwipe(false)
    b.charge:SetHideCountdownNumbers(true)
    local legend=CreateFrame("Frame",nil,b)
    legend:SetAllPoints()
    legend:SetFrameLevel(b.cool:GetFrameLevel()+2)
    local keyText=label(legend,11,"TOPRIGHT",-3,-2)
    keyText:SetTextColor(.95,.95,.95)
    keyText:SetShadowOffset(1,-1)
    b.keyText=keyText
    setLabel(b,key)
    -- Kept out of the button's own alpha so faded keys light up fully.
    b.press=CreateFrame("Frame",nil,b)
    b.press:SetFrameLevel(b.cool:GetFrameLevel()+1)
    b.press:SetIgnoreParentAlpha(true)
    b.press:SetAllPoints()
    b.press:Hide()
    b.press.art={}
    for i=1,2 do
        local t=b.press:CreateTexture(nil,"OVERLAY")
        t:SetTexture("Interface/Buttons/ButtonHilight-Square")
        t:SetAllPoints()
        t:SetBlendMode("ADD")
        t:SetDesaturated(true)
        t:SetVertexColor(1,.76,.15)
        b.press.art[i]=t
    end
    b.count=label(legend,11,"BOTTOMRIGHT",-2,2)
    b.caption=label(legend,10,"BOTTOM",0,4)
    b.caption:SetTextColor(.76,.73,.65)
    b:SetPushedTexture("Interface/Buttons/UI-Quickslot-Depress")
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    b.ShowTip=tip
    b:SetScript("OnEnter",tip)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b:RegisterForClicks("AnyUp","AnyDown")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",function(self)
        updateLayer()
        self.dragged=true
        pickUp(self)
    end)
    b:SetScript("OnReceiveDrag",function(self)
        updateLayer()
        place(self)
    end)
    b:SetScript("PreClick",preClick)
    b:SetScript("PostClick",postClick)
    table.insert(buttons,b)
end
-- Thumb keys are regular keys, turned as a whole around their center.
local function tilt(b,angle)
    local a=math.rad(angle)
    b.angle=a
    for _,t in ipairs({b.inside,b.icon,b.rim,b.glow,b.equipped,b.flash,b.press.art[1],b.press.art[2],b:GetPushedTexture(),b:GetHighlightTexture()}) do t:SetRotation(a) end
    local function turn(text,size,x,y)
        text.tilted=true
        setFont(text,size)
        text:SetShadowColor(0,0,0,1)
        text:SetShadowOffset(1,-1)
        text:ClearAllPoints()
        text:SetPoint("CENTER",b,"CENTER",x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a))
        if text.SetRotation then text:SetRotation(a) end
    end
    -- Measured after the font is set, so the label ends at the right edge.
    b.keyText.tilted=true
    setLabel(b,b.base)
    local size=select(2,b.keyText:GetFont()) or 11
    turn(b.keyText,size,17-b.keyText:GetStringWidth()/2,12)
    turn(b.caption,10,0,-11)
    turn(b.count,11,11,-11)
    -- A cooldown sweep can't be turned, but a round one looks right at any angle.
    for f,red in pairs({[b.cool]=0,[b.lost]=.17,[b.charge]=0}) do
        f:SetSwipeTexture("Interface/CharacterFrame/TempPortraitAlphaMask",red,0,0,.64)
        f:SetUseCircularEdge(true)
    end
end
-- Placed by distance along and above the left cluster's tilted row, measured
-- from its middle key. The right cluster is a mirror image.
local function thumb(key,right,along,above)
    local a=math.rad(30)
    local x=302+along*math.cos(a)+above*math.sin(a)
    local y=290+along*math.sin(a)-above*math.cos(a)
    makeKey(key,(right and 846-x or x)-20,y-20)
    tilt(buttons[#buttons],right and 30 or -30)
end
local function build()
    local physical=profile()
    local left={
        {"=","1","2","3","4","5"},
        {"TAB","Q","W","E","R","T","None"},
        {"BACKSPACE","A","S","D","F","G","None"},
        {"SHIFT","Z","X","C","V","B"},
        {"CTRL","CAPSLOCK","LCTRL","LEFT","RIGHT"}
    }
    local right={
        {"None","6","7","8","9","0","-"},
        {false,"Y","U","I","O","P","\\"},
        {"ALT","H","J","K","L",";","RWIN"},
        {false,"N","M",",",".","RCTRL","RSHIFT"},
        {false,false,"UP","DOWN","[","]","END"}
    }
    if physical then
        -- Oryx rows per half: 7,7,7,6,5 plus upper thumb and 3 long thumbs.
        for half,rows in ipairs({left,right}) do
            local offset=(half-1)*36
            for r,count in ipairs({7,7,7,6,5}) do
                local first=(half==2 and r==4 and 2) or (half==2 and r==5 and 3) or 1
                for c=first,first+count-1 do
                    rows[r][c]=physical[offset+c-first+1]
                end
                offset=offset+count
            end
        end
    end
    local stagger={13,9,5,0,5,9,13}
    for half,rows in ipairs({left,right}) do
        for row,letters in ipairs(rows) do
            for col,key in ipairs(letters) do
                if key then
                    local x=(half==1 and 6 or 545)+(col-1)*43
                    local y=27+(row-1)*44+stagger[half==1 and col or 8-col]
                    makeKey(key,x,y)
                end
            end
        end
    end
    local layout=physical or {[33]="None",[34]="SPACE",[35]="BACKSPACE",[36]="ALT",[69]="ESCAPE",[70]="ALT",[71]="TAB",[72]="ENTER"}
    thumb(layout[34],false,-43,0)
    thumb(layout[35],false,0,0)
    thumb(layout[36],false,43,0)
    thumb(layout[70],true,43,0)
    thumb(layout[71],true,0,0)
    thumb(layout[72],true,-43,0)
    thumb(layout[33],false,-21.5,44)
    thumb(layout[69],true,-21.5,44)
    ns.left=left
    ns.thumbs={layout[34],layout[35],layout[36]}
end
-- Press highlighting reads key state every frame instead of listening for key
-- events, so it never gets between the keyboard and its bindings.
local physicalMods={LEFT_CTRL="LCTRL",RIGHT_CTRL="RCTRL",LEFT_SHIFT="LSHIFT",RIGHT_SHIFT="RSHIFT",LEFT_ALT="LALT",RIGHT_ALT="RALT"}
local eitherSide={CTRL={"LCTRL","RCTRL"},SHIFT={"LSHIFT","RSHIFT"},ALT={"LALT","RALT"}}
local modDown={CTRL=IsControlKeyDown,SHIFT=IsShiftKeyDown,ALT=IsAltKeyDown}
local hyperKey
-- Turn a key name or Oryx code into something IsKeyDown understands. Windows,
-- layer and macro keys return nil because WoW never sees them.
local function readCode(code)
    local mods={}
    while code:match("^%u+%-.") do
        local mod=code:match("^%u+")
        if not modDown[mod] then return end
        mods[#mods+1]=mod
        code=code:gsub("^%u+%-","",1)
    end
    local raw=code:gsub("^KC_","")
    local name=physicalMods[raw] or aliases[raw] or raw
    if name=="Hyper" then return {hyper=true} end
    if name=="" or name=="Win" or name=="RWIN" or name=="Caps" or name=="Macro" or name=="None" or name:match("^L%d+$") then return end
    local names=eitherSide[name] or {name}
    for _,n in ipairs(names) do
        if not pcall(IsKeyDown,n) then return end
    end
    return {names=names,mods=mods}
end
local function watchKeys()
    local data=profile() and WoWLanderLayout.keys
    local used,held={},{}
    hyperKey=false
    for i,b in ipairs(buttons) do
        -- Buttons are built row by row, then thumbs. Oryx counts per half.
        local pos=i
        if i>32 and i<=64 then pos=i+4 elseif i>64 then pos=({34,35,36,70,71,72,33,69})[i-64] end
        local pair=data and pos and data[pos]
        local code=pair and (pair[1]~="" and pair[1] or pair[2]) or b.key
        local watch=readCode(code)
        b.watch={watch}
        if watch and watch.hyper then hyperKey=true end
        if watch and watch.names then
            for _,n in ipairs(watch.names) do used[n]=true end
        end
        if pair and pair[1]~="" and pair[2]~="" then held[#held+1]={b,pair[2]} end
    end
    -- A key's hold action also lights it, unless a dedicated key sends the
    -- same thing. WoW can't tell those two apart.
    for _,entry in ipairs(held) do
        local watch=readCode(entry[2])
        if watch and watch.names and not used[watch.names[1]] then table.insert(entry[1].watch,watch) end
    end
end
local hyperMods={LCTRL=true,LSHIFT=true,LALT=true}
local function isPressed(watch,hyper)
    if watch.hyper then return hyper end
    for _,mod in ipairs(watch.mods) do
        if not modDown[mod]() then return false end
    end
    for _,name in ipairs(watch.names) do
        if IsKeyDown(name) and not (hyper and hyperMods[name]) then return true end
    end
    return false
end
-- Checked every frame, since a modifier released outside the game sends no event.
local sinceRange,sinceFlash,flashOn=0,0,false
CreateFrame("Frame",nil,ui):SetScript("OnUpdate",function(_,elapsed)
    updateLayer()
    sinceRange,sinceFlash=sinceRange+elapsed,sinceFlash+elapsed
    if sinceFlash>=.4 then
        sinceFlash=0
        flashOn=not flashOn
        for _,b in ipairs(buttons) do b.flash:SetShown(flashOn and b.attacking or false) end
    end
    if sinceRange<.1 then return end
    sinceRange=0
    for _,b in ipairs(buttons) do
        -- Nil means there is no target or the action has no range.
        local slot=slotFor(b)
        local far=slot~=nil and HasAction(slot) and C_ActionBar.IsActionInRange(slot)==false
        if far~=(b.far or false) then
            b.far=far
            if far then b.keyText:SetTextColor(1,.125,.125) else b.keyText:SetTextColor(.95,.95,.95) end
        end
    end
end)
local watcher=CreateFrame("Frame",nil,ui)
watcher:Hide()
watcher:SetScript("OnUpdate",function()
    local typing=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    -- Hyper arrives as these three together.
    local hyper=hyperKey and not typing and IsKeyDown("LCTRL") and IsKeyDown("LSHIFT") and IsKeyDown("LALT")
    for _,b in ipairs(buttons) do
        local on=b:GetButtonState()=="PUSHED"
        if not on and not typing then
            for _,watch in ipairs(b.watch) do
                if isPressed(watch,hyper) then on=true break end
            end
        end
        if on~=b.lit then
            b.lit=on
            b.press:SetShown(on)
        end
    end
end)
watcher:SetScript("OnHide",function()
    for _,b in ipairs(buttons) do
        b.lit=false
        b.press:Hide()
    end
end)
local function registerOptions()
    if not Settings or not Settings.RegisterVerticalLayoutCategory then return end
    local category=Settings.RegisterVerticalLayoutCategory("WoWLander")
    local setting=Settings.RegisterProxySetting(category,"WOWLANDER_HIGHLIGHT",Settings.VarType.Boolean,"Highlight pressed keys",true,
        function() return cfg.highlight~=false end,
        function(value)
            cfg.highlight=value
            watcher:SetShown(value)
        end)
    Settings.CreateCheckbox(category,setting,"Show a gold border on each key while it is pressed.")
    ns.ClassOptions(category)
    Settings.RegisterAddOnCategory(category)
end
local function stock(show)
    local function fade(frame,alpha)
        if not frame then return end
        local o=originals[frame]
        if show then
            if not o then return end
            if alpha then frame:SetAlpha(o.alpha) end
            frame:EnableMouse(o.mouse)
            originals[frame]=nil
        else
            originals[frame]=o or {alpha=frame:GetAlpha(),mouse=frame:IsMouseEnabled()}
            if alpha then frame:SetAlpha(0) end
            frame:EnableMouse(false)
        end
    end
    for _,prefix in ipairs({"ActionButton","MultiBarBottomLeftButton","MultiBarBottomRightButton"}) do
        for i=1,12 do fade(_G[prefix..i],true) end
    end
    -- Hidden bars must let the mouse through: Blizzard raises them above the
    -- keyboard while something is on the cursor, and they would catch the drop.
    fade(MainActionBar)
    fade(MultiBarBottomLeft)
    fade(MultiBarBottomRight)
    local pages=MainActionBar and MainActionBar.ActionBarPageNumber
    if pages then
        fade(pages.UpButton)
        fade(pages.DownButton)
    end
end
-- The bottom bar is three Blizzard frames in a row: action slots, menu and
-- bags. With the slots gone, the rest is centred and the left gryphon and XP
-- bar follow. Only widget positions change, so Blizzard's own code stays
-- untainted and can lay the bar out again at any time.
local editing=false
local moved={}
local function samePoint(a,b)
    return a[1]==b[1] and a[2]==b[2] and a[3]==b[3] and math.abs(a[4]-b[4])<.01 and math.abs(a[5]-b[5])<.01
end
local function setPoint(frame,p)
    local clear,set=frame.ClearAllPointsBase or frame.ClearAllPoints,frame.SetPointBase or frame.SetPoint
    clear(frame)
    set(frame,p[1],p[2],p[3],p[4],p[5])
end
-- Blizzard's own anchor, even while ours is in place.
local function homePoint(frame)
    local now={frame:GetPoint(1)}
    if not now[5] then return end
    local m=moved[frame]
    if m and samePoint(now,m.set) then return m.home end
    return now
end
local function move(frame,...)
    local home=homePoint(frame)
    if not home then return end
    setPoint(frame,{...})
    moved[frame]={home=home,set={frame:GetPoint(1)}}
end
local function goHome(frame)
    local home=moved[frame] and homePoint(frame)
    if home then setPoint(frame,home) end
    moved[frame]=nil
end
local function locked(frame) return InCombatLockdown() and frame:IsProtected() end
local xpWidth={}
local function sizeXP(bar,width)
    local old=bar:GetWidth()
    if math.abs(old-width)<.01 then return end
    bar:SetWidth(width)
    if bar.BarFrameTexture then bar.BarFrameTexture:SetWidth(bar.BarFrameTexture:GetWidth()+width-old) end
    for _,inner in pairs(bar.bars or {}) do
        inner:SetWidth(width-3)
        if inner.StatusBar then inner.StatusBar:SetWidth(width-3) end
    end
    if bar.HorizontalDividersPool then
        for divider in bar.HorizontalDividersPool:EnumerateActive() do
            local point,rel,relPoint,x,y=divider:GetPoint(1)
            if x then divider:SetPoint(point,rel,relPoint,x*width/old,y) end
        end
    end
end
local function gamepad() return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() end
local function expandBar()
    for _,bar in ipairs({MainStatusTrackingBarContainer or false,SecondaryStatusTrackingBarContainer or false}) do
        if bar and xpWidth[bar] and not locked(bar) then
            if not gamepad() then sizeXP(bar,xpWidth[bar]) end
            xpWidth[bar]=nil
            goHome(bar)
        end
    end
    if InCombatLockdown() or not MainActionBar then return end
    goHome(MicroMenuContainer)
    goHome(MainActionBar.EndCaps.LeftEndCap)
    MainActionBar:SetAlpha(1)
end
local function compactBar()
    if not cfg or not MainActionBar or not MicroMenuContainer or not BagsBar then return end
    if not cfg.enabled or editing or gamepad() then return end
    local menu,bags=MicroMenuContainer,BagsBar
    local ms,bs=menu:GetScale(),bags:GetScale()
    local menuWidth,bagsWidth=menu:GetWidth()*ms,bags:GetWidth()*bs
    local home,bagPoint=homePoint(menu),{bags:GetPoint(1)}
    if not home or not bagPoint[5] or menuWidth<50 or bagsWidth<50 then return end
    -- Leave pieces alone if they were moved somewhere else in Edit Mode.
    local together=home[1]=="BOTTOM" and home[2]==UIParent and bagPoint[2]==menu
    local total=menuWidth+bagPoint[4]*bs+bagsWidth
    if not InCombatLockdown() then
        MainActionBar.EndCaps:SetIgnoreParentAlpha(true)
        MainActionBar:SetAlpha(0)
        if together then move(menu,"BOTTOM",UIParent,"BOTTOM",(menuWidth-total)/2/ms,home[5]) end
        local cap=MainActionBar.EndCaps.LeftEndCap
        local capHome=homePoint(cap)
        if capHome and capHome[2]==MainActionBar then
            -- Level with the right gryphon, which hangs off the bags.
            local cs=cap:GetEffectiveScale()/UIParent:GetEffectiveScale()
            local y=(bagPoint[5]+bags:GetHeight()/2)*bs/cs+capHome[5]
            move(cap,"RIGHT",menu,"BOTTOMLEFT",capHome[4]-2,y)
        end
    end
    if not together then return end
    for _,bar in ipairs({MainStatusTrackingBarContainer or false,SecondaryStatusTrackingBarContainer or false}) do
        local p=bar and not locked(bar) and homePoint(bar)
        if p and p[2]==UIParent and p[3]=="BOTTOM" and bar:IsInDefaultPosition() then
            xpWidth[bar]=xpWidth[bar] or bar:GetWidth()
            sizeXP(bar,(total+12)/bar:GetScale())
            move(bar,"BOTTOM",UIParent,"BOTTOM",0,p[5])
        end
    end
end
if EditModeManagerFrame and EditModeManagerFrame.UpdateBottomActionBarPositions then
    hooksecurefunc(EditModeManagerFrame,"UpdateBottomActionBarPositions",compactBar)
end
if MicroMenu and MicroMenu.ResetMicroMenuPosition then hooksecurefunc(MicroMenu,"ResetMicroMenuPosition",compactBar) end
function ui:UpdateMode()
    if not cfg or InCombatLockdown() then return end
    if not cfg.enabled then
        ui:Hide()
        stock(true)
        expandBar()
        return
    end
    if #buttons==0 then
        build()
        watchKeys()
    end
    watcher:SetShown(cfg.highlight~=false)
    if editing then expandBar() else compactBar() end
    position()
    for _,b in ipairs(buttons) do
        resolve(b)
        setAction(b)
        showLayer(b)
        b.cool:SetHideCountdownNumbers(not GetCVarBool("countdownForCooldowns"))
    end
    ui:Show()
    refresh()
    stock(false)
    if C_Timer and C_Timer.After then
        C_Timer.After(.5,function()
            if ui:IsShown() and not InCombatLockdown() then compactBar() position() end
        end)
    end
end
-- Edit Mode: drag the highlighted keyboard to move it, click it for settings.
local selection,dialog
local function create(kind,parent,...)
    for _,template in ipairs({...}) do
        local ok,f=pcall(CreateFrame,kind,nil,parent,template)
        if ok and f then return f,template end
    end
    return CreateFrame(kind,nil,parent)
end
local function setScale(scale)
    if InCombatLockdown() then return end
    scale=math.max(.5,math.min(1.5,math.floor(scale*100+.5)/100))
    local old=cfg.scale or .72
    if scale==old then return end
    -- Offsets are stored in scaled units, so convert them to stay in place.
    if cfg.x then cfg.x=cfg.x*old/scale end
    if cfg.y then cfg.y=cfg.y*old/scale end
    cfg.scale=scale
    ui:UpdateMode()
end
local function showDialog()
    if not dialog then
        dialog=CreateFrame("Frame",nil,UIParent)
        dialog:SetSize(300,150)
        dialog:SetPoint("CENTER",0,120)
        dialog:SetFrameStrata("DIALOG")
        dialog:SetClampedToScreen(true)
        dialog:EnableMouse(true)
        dialog:SetMovable(true)
        dialog:RegisterForDrag("LeftButton")
        dialog:SetScript("OnDragStart",dialog.StartMoving)
        dialog:SetScript("OnDragStop",dialog.StopMovingOrSizing)
        local border,template=create("Frame",dialog,"DialogBorderTranslucentTemplate")
        border:SetAllPoints()
        if not template then box(border,"BACKGROUND",.03,.03,.03,.9) end
        local title=dialog:CreateFontString(nil,"ARTWORK","GameFontHighlightLarge")
        title:SetPoint("TOP",0,-15)
        title:SetText("WoWLander")
        local close=create("Button",dialog,"UIPanelCloseButton")
        close:SetPoint("TOPRIGHT")
        close:SetScript("OnClick",function() dialog:Hide() selection:Mark(false) end)
        dialog.text=dialog:CreateFontString(nil,"ARTWORK","GameFontHighlight")
        dialog.text:SetPoint("TOP",0,-48)
        local slider,kind=create("Slider",dialog,"UISliderTemplate","OptionsSliderTemplate")
        dialog.slider=slider
        slider:SetOrientation("HORIZONTAL")
        slider:SetSize(240,17)
        slider:SetPoint("TOP",0,-68)
        if not kind then
            box(slider,"BACKGROUND",.2,.2,.2,.9)
            slider:SetThumbTexture("Interface/Buttons/UI-SliderBar-Button-Horizontal")
        end
        slider:SetMinMaxValues(50,150)
        slider:SetValueStep(1)
        slider:SetObeyStepOnDrag(true)
        slider:SetScript("OnValueChanged",function(_,value)
            setScale(value/100)
            dialog:Sync()
        end)
        local reset=create("Button",dialog,"UIPanelButtonTemplate")
        reset:SetSize(180,24)
        reset:SetPoint("BOTTOM",0,18)
        reset:SetText("Reset To Default Position")
        reset:SetScript("OnClick",function()
            if InCombatLockdown() then return end
            cfg.x,cfg.y=nil,nil
            ui:UpdateMode()
        end)
        function dialog:Sync()
            local percent=math.floor((cfg.scale or .72)*100+.5)
            self.text:SetText("Scale: "..percent.."%")
            if math.floor(self.slider:GetValue()+.5)~=percent then self.slider:SetValue(percent) end
        end
    end
    dialog:Sync()
    dialog:Show()
end
local function buildSelection()
    selection=CreateFrame("Frame",nil,ui)
    selection:SetAllPoints()
    selection:SetFrameStrata("HIGH")
    selection:EnableMouse(true)
    selection:EnableMouseWheel(true)
    selection:RegisterForDrag("LeftButton")
    local fill=box(selection,"BACKGROUND",.1,.45,.9,.25)
    local lines={}
    for i,side in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
        local t=selection:CreateTexture(nil,"BORDER")
        t:SetPoint(i==2 and "BOTTOMLEFT" or i==4 and "TOPRIGHT" or "TOPLEFT")
        t:SetPoint(i==1 and "TOPRIGHT" or i==3 and "BOTTOMLEFT" or "BOTTOMRIGHT")
        if i<3 then t:SetHeight(2) else t:SetWidth(2) end
        lines[i]=t
    end
    local name=selection:CreateFontString(nil,"OVERLAY","GameFontHighlightLarge")
    name:SetPoint("CENTER")
    name:SetText("WoWLander")
    -- Blue while available, gold while selected, like Blizzard's own frames.
    function selection:Mark(selected)
        local r,g,b=.25,.65,1
        if selected then r,g,b=1,.82,.1 end
        fill:SetColorTexture(r,g,b,.22)
        for _,t in ipairs(lines) do t:SetColorTexture(r,g,b,.9) end
    end
    local function select()
        if EditModeManagerFrame and EditModeManagerFrame.ClearSelectedSystem then
            pcall(EditModeManagerFrame.ClearSelectedSystem,EditModeManagerFrame)
        end
        selection:Mark(true)
        showDialog()
    end
    selection:SetScript("OnMouseDown",select)
    selection:SetScript("OnMouseWheel",function(_,delta)
        setScale((cfg.scale or .72)+delta*.02)
        if dialog and dialog:IsShown() then dialog:Sync() end
    end)
    selection:SetScript("OnDragStart",function()
        if not InCombatLockdown() then ui:StartMoving() selection.moving=true end
    end)
    selection:SetScript("OnDragStop",function()
        if not selection.moving or InCombatLockdown() then return end
        selection.moving=nil
        ui:StopMovingOrSizing()
        cfg.x=ui:GetCenter()-UIParent:GetWidth()/(2*ui:GetScale())
        cfg.y=ui:GetBottom()
        position()
    end)
    if EditModeManagerFrame and EditModeManagerFrame.SelectSystem then
        hooksecurefunc(EditModeManagerFrame,"SelectSystem",function()
            selection:Mark(false)
            if dialog then dialog:Hide() end
        end)
    end
end
local function editMode(on)
    editing=on
    if not cfg or InCombatLockdown() then return end
    local active=on and cfg.enabled
    if active and not selection then buildSelection() end
    -- Let Blizzard's own bar be selected through the bottom row.
    for _,b in ipairs(buttons) do b:EnableMouse(not active) end
    if selection then
        selection:Mark(false)
        selection:SetShown(active)
    end
    if dialog then dialog:Hide() end
    ui:UpdateMode()
end
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter",function() editMode(true) end,ui)
    EventRegistry:RegisterCallback("EditMode.Exit",function() editMode(false) end,ui)
elseif EditModeManagerFrame then
    EditModeManagerFrame:HookScript("OnShow",function() editMode(true) end)
    EditModeManagerFrame:HookScript("OnHide",function() editMode(false) end)
end
SlashCmdList.WOWLANDER=function(cmd)
    if InCombatLockdown() then return print("WoWLander: leave combat first.") end
    if cmd=="layout" then return print("WoWLander: "..layoutName()) end
    if cmd=="off" then cfg.enabled=false
    elseif cmd=="on" then cfg.enabled=true
    elseif cmd=="reset" then cfg.x=nil cfg.y=nil cfg.scale=nil
    else
        return print("WoWLander: /wowlander on, off, reset or layout. Move and scale it in Edit Mode.")
    end
    ui:UpdateMode()
    bindCustom()
    ns.UpdateClass()
    if editing then editMode(true) end
end
local queued
local events=CreateFrame("Frame")
for _,ev in ipairs({"EDIT_MODE_LAYOUTS_UPDATED","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","ACTIONBAR_SLOT_CHANGED","ACTIONBAR_PAGE_CHANGED","UPDATE_BONUS_ACTIONBAR","UPDATE_SHAPESHIFT_FORM","ACTIONBAR_UPDATE_COOLDOWN","ACTIONBAR_UPDATE_USABLE","ACTION_USABLE_CHANGED","SPELL_ACTIVATION_OVERLAY_GLOW_SHOW","SPELL_ACTIVATION_OVERLAY_GLOW_HIDE","SPELL_UPDATE_CHARGES","SPELL_UPDATE_ICON","PLAYER_TARGET_CHANGED","LOSS_OF_CONTROL_ADDED","LOSS_OF_CONTROL_UPDATE","PLAYER_ENTER_COMBAT","PLAYER_LEAVE_COMBAT","START_AUTOREPEAT_SPELL","STOP_AUTOREPEAT_SPELL","PLAYER_EQUIPMENT_CHANGED","UPDATE_MACROS","CVAR_UPDATE","ACTIONBAR_UPDATE_STATE","UPDATE_BINDINGS","BAG_UPDATE_DELAYED","PLAYER_GUILD_UPDATE","PORTRAITS_UPDATED"}) do
    events:RegisterEvent(ev)
end
events:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE","player")
for event in pairs(castEvents) do events:RegisterUnitEvent(event,"player") end
events:SetScript("OnEvent",function(self,event,...)
    if castEvents[event] then
        if ui:IsShown() then castEvent(event,...) end
        return
    end
    if event=="CVAR_UPDATE" and ...~="countdownForCooldowns" then return end
    if event=="PLAYER_GUILD_UPDATE" or event=="PORTRAITS_UPDATED" or event=="UNIT_PORTRAIT_UPDATE" then
        -- After the game has updated its own buttons.
        C_Timer.After(0,function()
            for _,b in ipairs(buttons) do b.initialized=false end
            refresh()
        end)
        return
    end
    if event=="PLAYER_ENTERING_WORLD" then
        WoWLanderDB=WoWLanderDB or {enabled=true}
        local first=not cfg
        cfg=WoWLanderDB
        cfg.slots=cfg.slots or {}
        ns.cfg=cfg
        ns.ui=ui
        ns.buttons=buttons
        if first then registerOptions() end
        ui:UpdateMode()
        bindCustom()
        ns.UpdateClass()
    elseif event=="PLAYER_REGEN_ENABLED" then
        if cfg then
            ui:UpdateMode()
            bindCustom()
            ns.UpdateClass()
            if editing then editMode(true) elseif selection and selection:IsShown() then editMode(false) end
        end
    elseif event=="PLAYER_REGEN_DISABLED" then
        -- This event arrives just before the combat lockdown begins.
        if selection and selection:IsShown() then
            if selection.moving then selection:GetScript("OnDragStop")(selection) end
            local was=editing
            editMode(false)
            editing=was
        end
    end
    if (event=="UPDATE_BINDINGS" or event=="CVAR_UPDATE" or event=="UI_SCALE_CHANGED" or event=="EDIT_MODE_LAYOUTS_UPDATED" or event=="DISPLAY_SIZE_CHANGED") and cfg and not queued then
        -- Binding changes come in bursts.
        queued=true
        C_Timer.After(0,function()
            queued=false
            ui:UpdateMode()
        end)
    end
    if ui:IsShown() then
        refresh()
    end
end)
