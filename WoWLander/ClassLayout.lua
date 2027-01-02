-- Automatic layouts. A class add-on describes its abilities and how reachable
-- each should be. This file turns that into action slots and key bindings.
local _,ns=...
local modules={}
WoWLander={RegisterClass=function(class,module) modules[class]=module end}
local module,state
local owner=CreateFrame("Frame")
CreateFrame("Button","WoWLanderIdle",UIParent)
local function say(text) print("|cffffc726WoWLander:|r "..text) end

-- Positions are named after the keys a hand resting on WASD finds on a QWERTY
-- board, then looked up around wherever WASD really is. A keyboard with other
-- letters there gets those letters.
local reach={
    ["1"]={1,2},["2"]={1,3},["3"]={1,4},["4"]={1,5},["5"]={1,6},
    Q={2,2},E={2,4},R={2,5},T={2,6},F={3,5},G={3,6},Z={4,2},X={4,3},C={4,4},V={4,5}
}
local kept={W=true,A=true,S=true,D=true,SPACE=true,TAB=true,B=true,ESCAPE=true,ENTER=true}
-- Easiest first. The first list changes with the stance, the second does not.
local stanceKeys={"E","Q","R","F","C","2","3","X","V","1","G","4"}
local sharedKeys={"Z","T","THUMB","5","S-E","S-Q","S-R","S-F","S-C","S-2","S-3","S-X","S-V","S-1","S-G","S-4","S-Z","S-T","S-5"}
-- Keys that open a panel, such as C for the character, keep doing so. This
-- reads the player's own binding, underneath any the add-on has set.
local notPanels={TOGGLESHEATH=true,TOGGLERUN=true,TOGGLEAUTORUN=true,TOGGLEUI=true,TOGGLEFPS=true,TOGGLEMUSIC=true,TOGGLESOUND=true,TOGGLEACTIONBARLOCK=true,TOGGLE_VOICE_PUSH_TO_TALK=true}
local function opensPanel(key)
    local command=GetBindingAction(key) or ""
    return (command:match("^TOGGLE") or command:match("^OPEN")) and not notPanels[command]
end
-- Shared keys that stand in for a stance key that opens a panel, best first.
local standIns={"T","Z","5"}
local function findKeys()
    local rows,found,used,panels=ns.left,{},{},{}
    local dr,dc
    for r=1,#rows-1 do
        for c=2,7 do
            local below=rows[r+1]
            if rows[r][c]=="W" and below[c-1]=="A" and below[c]=="S" and below[c+1]=="D" then dr,dc=r-2,c-3 end
        end
    end
    local function add(name,key)
        if ns.Usable(key) and not kept[key] and not used[key] then
            used[key]=true
            if opensPanel(key) then panels[name]=true else found[name]=key end
            if not opensPanel("SHIFT-"..key) then found["S-"..name]="SHIFT-"..key end
        end
    end
    for _,list in ipairs({stanceKeys,sharedKeys}) do
        for _,name in ipairs(list) do
            local at=reach[name]
            if at then
                local row=dr and rows[at[1]+dr]
                if dr then add(name,row and row[at[2]+dc]) else add(name,name) end
            end
        end
    end
    for _,key in ipairs(ns.thumbs) do
        if not found.THUMB then add("THUMB",key) end
    end
    for _,name in ipairs(stanceKeys) do
        if panels[name] then
            for _,other in ipairs(standIns) do
                if found[other] then
                    found[name],found[other]=found[other],nil
                    break
                end
            end
        end
    end
    return found
end

-- Every learned ability by name, at its highest rank.
local function spellName(id)
    local info=C_Spell.GetSpellInfo(id)
    return info and info.name
end
local function readSpells()
    local known,order={},{}
    for line=1,C_SpellBook.GetNumSpellBookSkillLines() do
        local info=C_SpellBook.GetSpellBookSkillLineInfo(line)
        if info and not info.offSpecID then
            for index=info.itemIndexOffset+1,info.itemIndexOffset+info.numSpellBookItems do
                local item=C_SpellBook.GetSpellBookItemInfo(index,Enum.SpellBookSpellBank.Player)
                if item and item.itemType==Enum.SpellBookItemType.Spell and item.spellID and not item.isOffSpec then
                    local rank=tonumber((item.subName or ""):match("%d+")) or 0
                    local old=known[item.name]
                    if not old then order[#order+1]=item.name end
                    if not old or rank>=old.rank then
                        known[item.name]={id=item.spellID,index=index,rank=rank,name=item.name,passive=item.isPassive,class=line>1}
                    end
                end
            end
        end
    end
    return known,order
end
-- Abilities are listed in English with a spell ID for other game languages.
local function lookup(known,name)
    return known[name] or (module.ids[name] and known[spellName(module.ids[name]) or ""])
end
-- Talents the player has committed points to, by spell ID. Talents don't
-- appear in the spellbook, and points still being previewed don't count.
local function readTalents()
    local learned={}
    local config=C_ClassTalents and C_ClassTalents.GetActiveConfigID()
    local info=config and C_Traits.GetConfigInfo(config)
    for _,tree in ipairs(info and info.treeIDs or {}) do
        for _,id in ipairs(C_Traits.GetTreeNodes(tree)) do
            local node=C_Traits.GetNodeInfo(config,id)
            for _,entryID in ipairs(node and node.entryIDsWithCommittedRanks or {}) do
                local entry=C_Traits.GetEntryInfo(config,entryID)
                local talent=entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                if talent and talent.spellID then learned[talent.spellID]=true end
            end
        end
    end
    return learned
end

local function plan(known,order)
    local talents=readTalents()
    local function hasTalent(name)
        local id=module.ids[name]
        return talents[id] or C_SpellBook.IsSpellKnown(id)
    end
    local keys=findKeys()
    local want,binds,where,listed={},{},{},{}
    local function fill(entries,names,put)
        -- Preferred keys go first, so a fallback never takes one.
        local taken,left={},{}
        local function try(spell,spots,first)
            for i=first,#spots do
                local spot=spots[i]
                if keys[spot] and not taken[spot] then
                    taken[spot]=true
                    put(spot,spell)
                    return true
                end
            end
        end
        for _,entry in ipairs(entries) do
            local spell=lookup(known,entry[1])
            if spell then listed[spell.name]=true end
            if spell and not spell.passive and (not entry.talent or hasTalent(entry.talent)) then
                if not try(spell,entry,2) then left[#left+1]=spell end
            end
        end
        for _,spell in ipairs(left) do try(spell,names,1) end
    end
    local indexOf={}
    for i,name in ipairs(stanceKeys) do indexOf[name]=i end
    local bases,bound={},{}
    for _,stance in ipairs(module.stances) do
        local form=lookup(known,stance.name)
        if form then
            listed[form.name]=true
            bases[#bases+1]=stance.page*12-12
            fill(stance.abilities,stanceKeys,function(spot,spell)
                want[stance.page*12-12+indexOf[spot]]=spell
                bound[spot]=true
                where[spell.name]=where[spell.name] or keys[spot]
            end)
        end
    end
    if #bases==0 then return end
    for spot in pairs(bound) do
        binds[keys[spot]]="ACTIONBUTTON"..indexOf[spot]
        -- Nothing of the old layout may show through in the other stances.
        for _,base in ipairs(bases) do
            if want[base+indexOf[spot]]==nil then want[base+indexOf[spot]]=false end
        end
    end
    local shared,overflow={},{}
    for _,entry in ipairs(module.shared) do shared[#shared+1]=entry end
    -- Learned abilities the class add-on doesn't know about still get a key.
    for _,name in ipairs(module.ignore) do
        local spell=lookup(known,name)
        if spell then listed[spell.name]=true end
    end
    for _,stance in ipairs(module.stances) do
        for _,entry in ipairs(stance.abilities) do
            local spell=lookup(known,entry[1])
            if spell then
                listed[spell.name]=true
                if not where[spell.name] then overflow[spell.name]=true end
            end
        end
    end
    for _,entry in ipairs(shared) do
        local spell=lookup(known,entry[1])
        if spell then listed[spell.name]=true end
    end
    -- So do stance abilities that found no room in any stance.
    for _,name in ipairs(order) do
        if known[name].class and not known[name].passive and (not listed[name] or overflow[name]) then shared[#shared+1]={name} end
    end
    local sharedIndex={}
    for i,name in ipairs(sharedKeys) do sharedIndex[name]=i end
    fill(shared,sharedKeys,function(spot,spell)
        local i=sharedIndex[spot]
        local bar=i<=12 and 1 or 2
        want[(bar==1 and 60 or 36)+i]=spell
        binds[keys[spot]]="MULTIACTIONBAR"..bar.."BUTTON"..(bar==1 and i or i-12)
        where[spell.name]=keys[spot]
    end)
    return {want=want,binds=binds,where=where}
end

-- Action slots. Whatever was there is saved the first time a slot is used.
local placed={}
local function readSlot(slot)
    local kind,id=GetActionInfo(slot)
    if not kind then return {} end
    if kind=="macro" then return {kind="macro",id=GetActionText(slot)} end
    return {kind=kind,id=id}
end
local function setSlot(slot,pick)
    if HasAction(slot) then
        PickupAction(slot)
        ClearCursor()
    end
    if not pick then return true end
    pick()
    if not GetCursorInfo() then return false end
    PlaceAction(slot)
    ClearCursor()
    return HasAction(slot)
end
local function restoreSlot(slot)
    local old=state.saved[slot]
    setSlot(slot,old.kind and function()
        if old.kind=="spell" then
            local index,bank=C_SpellBook.FindSpellBookSlotForSpell(old.id)
            if index then C_SpellBook.PickupSpellBookItem(index,bank) else C_Spell.PickupSpell(old.id) end
        elseif old.kind=="item" then C_Item.PickupItem(old.id)
        else PickupMacro(old.id) end
    end)
    state.saved[slot]=nil
    placed[slot]=nil
end
local canRestore={spell=true,item=true,macro=true}
local function applySlots(want)
    for slot in pairs(CopyTable(state.saved)) do
        if want[slot]==nil then restoreSlot(slot) end
    end
    local failed
    for slot,spell in pairs(want) do
        local now=readSlot(slot)
        -- Mounts and the like can't be picked up again by ID, so they aren't saved.
        if not state.saved[slot] then state.saved[slot]=canRestore[now.kind] and now or {} end
        if not spell then
            if now.kind then setSlot(slot) end
            placed[slot]=nil
        elseif not (now.kind=="spell" and (now.id==spell.id or (placed[slot]==spell.id and spellName(now.id)==spell.name))) then
            if setSlot(slot,function() C_SpellBook.PickupSpellBookItem(spell.index,Enum.SpellBookSpellBank.Player) end) then
                placed[slot]=spell.id
            else failed=true end
        end
    end
    return not failed
end

-- Stance changes on the mouse wheel: up is more aggressive, down more defensive.
local wheel={}
for _,name in ipairs({"Up","Down"}) do
    local b=CreateFrame("Button","WoWLanderStance"..name,UIParent,"SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp","AnyDown")
    b:SetAttribute("type","macro")
    wheel[name]=b
end
local function wheelMacros(known)
    local forms=0
    for _,stance in ipairs(module.stances) do
        if lookup(known,stance.name) then forms=forms+1 end
    end
    for name,b in pairs(wheel) do
        local parts={}
        for _,step in ipairs(module.wheel and module.wheel[name] or {}) do
            local to=lookup(known,step[2])
            if to then parts[#parts+1]="[stance:"..step[1].."] "..to.name end
        end
        b:SetAttribute("macrotext",#parts>0 and "/cast "..table.concat(parts,"; ") or "")
    end
    return module.wheel~=nil and forms>1
end

local current,warned
function ns.BindClass()
    if InCombatLockdown() then return end
    ClearOverrideBindings(owner)
    if not current then return end
    for key,command in pairs(current.binds) do SetOverrideBinding(owner,true,key,command) end
    SetOverrideBinding(owner,true,"A","STRAFELEFT")
    SetOverrideBinding(owner,true,"D","STRAFERIGHT")
    if current.wheel then
        SetOverrideBinding(owner,true,"MOUSEWHEELUP","CLICK WoWLanderStanceUp:Keybind")
        SetOverrideBinding(owner,true,"MOUSEWHEELDOWN","CLICK WoWLanderStanceDown:Keybind")
        SetOverrideBinding(owner,true,"SHIFT-MOUSEWHEELUP","CAMERAZOOMIN")
        SetOverrideBinding(owner,true,"SHIFT-MOUSEWHEELDOWN","CAMERAZOOMOUT")
    end
    -- Other keys would repeat the slots used above, so those go quiet.
    for _,b in ipairs(ns.buttons) do
        if ns.Usable(b.base) and not current.binds[b.base] and not ns.cfg.slots[b.base] then
            local command=GetBindingAction(b.base) or ""
            if command:match("^ACTIONBUTTON%d") or command:match("^MULTIACTIONBAR[12]BUTTON") then
                SetOverrideBinding(owner,true,b.base,ns.idle)
            end
        end
    end
end
local function show()
    wipe(ns.managed)
    for key in pairs(current and current.binds or {}) do ns.managed[key]=true end
    ns.BindCustom()
    ns.ui:UpdateMode()
end
local function release()
    if not state.saved then return end
    for slot in pairs(CopyTable(state.saved)) do restoreSlot(slot) end
    for key,slot in pairs(state.slots or {}) do ns.cfg.slots[key]=slot end
    state.saved,state.slots=nil,nil
    current=nil
    wipe(placed)
    show()
    say("your previous layout is back.")
end
local function apply()
    local known,order=readSpells()
    local next=plan(known,order)
    if not next then return end -- spellbook not loaded yet
    local fresh=not state.saved
    if fresh then
        state.saved={}
        state.slots=ns.cfg.slots
        ns.cfg.slots={}
    end
    for key in pairs(next.binds) do ns.cfg.slots[key]=nil end
    local ok=applySlots(next.want)
    next.wheel=wheelMacros(known)
    local before=current
    current=next
    show()
    if fresh then say(module.title.." layout for level "..UnitLevel("player").." is ready.")
    elseif before then
        for name,key in pairs(next.where) do
            if not before.where[name] then say(name.." is on "..key:gsub("SHIFT%-","Shift+")..".") end
        end
    end
    if not ok and not warned then
        warned=true
        say("some action slots could not be updated.")
    end
end

local queued
function ns.UpdateClass()
    if not state or queued then return end
    queued=true
    C_Timer.After(.3,function()
        queued=nil
        -- Leaving combat calls this again.
        if InCombatLockdown() or not ns.cfg or not ns.left then return end
        if GetCursorInfo() then return C_Timer.After(1,ns.UpdateClass) end
        if state.auto and ns.cfg.enabled then apply() else release() end
    end)
end
local events=CreateFrame("Frame")
for _,event in ipairs({"SPELLS_CHANGED","LEARNED_SPELL_IN_SKILL_LINE","PLAYER_LEVEL_CHANGED","PLAYER_TALENT_UPDATE","TRAIT_CONFIG_UPDATED"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",function()
    if state and state.auto then ns.UpdateClass() end
end)

function ns.ClassOptions(parent)
    local _,class=UnitClass("player")
    module=modules[class]
    if not module then
        -- The class add-on was turned off, so give the old layout back.
        if ns.cfg.class and ns.cfg.class.saved then
            state=ns.cfg.class
            state.auto=false
        end
        return
    end
    ns.cfg.class=ns.cfg.class or {}
    state=ns.cfg.class
    local category=Settings.RegisterVerticalLayoutSubcategory(parent,"WoWLander: "..module.title)
    local setting
    setting=Settings.RegisterProxySetting(category,"WOWLANDER_AUTO_LAYOUT",Settings.VarType.Boolean,"Auto manage layout",false,
        function() return state.auto==true end,
        function(value)
            if value and not state.auto then
                StaticPopup_Show("WOWLANDER_AUTO_LAYOUT")
            elseif not value and state.auto then
                state.auto=false
                ns.UpdateClass()
            end
        end)
    Settings.CreateCheckbox(category,setting,"Place your abilities on comfortable keys and keep them up to date as you learn new ones.")
    StaticPopupDialogs.WOWLANDER_AUTO_LAYOUT={
        text="WoWLander will manage your key bindings and replace your current layout. "..module.warning.."\n\nTurn this off at any time to get your current layout back, except for mounts, pets and equipment sets.",
        button1=ENABLE,button2=CANCEL,
        OnAccept=function()
            state.auto=true
            ns.UpdateClass()
        end,
        -- Puts the checkbox back if the answer was no.
        OnHide=function() C_Timer.After(0,function() setting:NotifyUpdate() end) end,
        timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3
    }
end
