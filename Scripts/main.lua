-- this contains script by https://github.com/Homoarea/PBZOutfitTemplate
---@alias R<T> RemoteUnrealParam<T>

local modName = "<please replace this to your outfit mod folder's name>"
-- If you don't know, please use the code in the comment on line 179,
-- which will print the OutfitID when you switch to your outfit in the clothing preview interface.
local lowerModOutfitID = "<replace this to your outfit nanme>"
local Role = {
    lowerOutfitName = lowerModOutfitID,
    bindAssetName = "BP_Bind_C",
    bindPackageName = "/Game/Mods/" .. modName .. "/BP_Bind",
    bindClassPath = "/Game/Mods/" .. modName .. "/BP_Bind.BP_Bind_C",
    driverPath = "/Game/Mods/" .. modName .. "/Mesh/SK_Driver.SK_Driver",
    relativeTransform = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } },
}
-- ------------------------------------------------
---returns true if ref is valid
---@type fun(ref:UObject):boolean
local function valid(ref) return ref ~= nil and ref:IsValid() end

---@type fun(s1:string,s2:string):boolean
local function lowerStrEqual(s1, s2) return string.lower(s1) == string.lower(s2) end
local function printWrapper(...) print("[" .. modName .. "]", ...) end
---@type fun(msg:string):string
local function stringWrapper(msg) return string.format("[%q] %q", modName, msg) end
local function errWrapper(msg) error(stringWrapper(msg)) end

---@return UAssetRegistryHelpers
local function getRegistryHelpers()
    ---@type UAssetRegistryHelpers
    return StaticFindObject("/Script/AssetRegistry.AssetRegistryHelpers")
end

-- ------------------------------------------------
-- addon of charactor

---@param srcComp USkeletalMeshComponent
---@param dstComp USkeletalMeshComponent
local function role_attachGear(srcComp, dstComp)
    local ok, err = xpcall(function()
        assert(valid(srcComp) and valid(dstComp), "attachGear: invalid src/dst")
        for i = srcComp:GetNumChildrenComponents() - 1, 0, -1 do
            ---@type USceneComponent
            local child = srcComp:GetChildComponent(i)
            if valid(child) then
                ---@type FName
                local socket = child:GetAttachSocketName()
                local n = socket and socket:ToString():lower()

                local matched = n and (
                    n:match("^weapon_[lr]$") or n:match("^weapon_[lr]_") or
                    n:match("^pt_.+_back") or n:match("^shuangyue_db_[lr]$"))

                -- printWrapper("[attachGear] [matched]", socket:ToString())
                if matched and dstComp:DoesSocketExist(socket) then
                    -- printWrapper("[attachGear] [attached]", socket:ToString())
                    child:K2_AttachToComponent(dstComp, socket, 0, 0, 1, false)
                end
            end
        end
    end, debug.traceback)
    if not ok then errWrapper("[attachGear] " .. tostring(err)) end
end

---returns the UClass of the SkeletalMeshComponent Asset of InjectComponet
---@return UObject|nil
local function role_getCompClass()
    local res = StaticFindObject(Role.bindClassPath)
    if valid(res) then return res end

    local ok, loaded = pcall(function()
        ---@diagnostic disable-next-line: missing-fields
        getRegistryHelpers():GetAsset({
            PackageName = FName(Role.bindPackageName),
            AssetName = FName(Role.bindAssetName),
        })
    end)
    assert(ok, stringWrapper(string.format("load asset error :%q", loaded)))
    return StaticFindObject(Role.bindClassPath)
end

---create component attached owner and returns ref of component
---@param owner APBZModularCharacter
---@return USkeletalMeshComponent
local function role_attach(owner)
    local class = role_getCompClass()
    ---@type USkeletalMeshComponent|nil
    local comp = owner:AddComponentByClass(
        class, true, Role.relativeTransform, true)
    assert(comp, stringWrapper("failed to allocate inject component"))

    local ok, trace = xpcall(function()
        assert(comp:K2_AttachToComponent(owner.Mesh, FName("None"), 2, 2, 2, false),
            stringWrapper("failed to attach to component"))
        owner:FinishAddComponent(comp, true, Role.relativeTransform)
        comp:SetHiddenInGame(false, false)
        comp:SetVisibility(true, false)
        assert(comp:GetAnimInstance(), stringWrapper("inject component,anim instance invalid"))
    end, debug.traceback)
    if not ok then
        role_destroy(comp)
        error(trace)
    end
    return comp
end

---returns owner's injected components
---@param owner APBZModularCharacter
---@return table<number,R<USkeletalMeshComponent>>|nil
local function role_getInjectedComps(owner)
    assert(valid(owner), stringWrapper("role_getInjectedComps - owner is nil"))
    return owner:K2_GetComponentsByClass(role_getCompClass())
end

---destroy the component of addon role
---@param c USkeletalMeshComponent
local function role_destroy(c)
    ---@type nil|APBZModularCharacter
    local owner = c:GetOwner()
    if owner == nil or not owner:IsValid() or owner:IsActorBeingDestroyed() then return end
    c:K2_DestroyComponent(c)
end

-- ------------------------------------------------

-- register script post hook
---@type fun(path:string,Callback:fun(self: UObject, ...))
local function hookScriptPost(path, Callback)
    local ok = pcall(RegisterHook, path,
        function(...) end,
        function(self, ...) Callback(self, ...) end)
    if not ok then errWrapper("[fail to register hook] " .. path) end
end
---@type fun(ac:UPBZAppearanceComponent)
local function injectRole(ac)
    local ok, trace = xpcall(function()
        ---@type APBZModularCharacter|nil
        local owner = ac:GetOwner()
        if owner == nil or not owner:IsValid() then return end
        local comps = role_getInjectedComps(owner)
        if comps and #comps > 0 then return end
        local comp = role_attach(owner)
        role_attachGear(owner.Mesh, comp)
    end, debug.traceback)
    if not ok then errWrapper(tostring(trace)) end
end
---@type fun(ac:UPBZAppearanceComponent)
local function clearRoles(ac)
    local ok, trace = xpcall(function()
        ---@type APBZModularCharacter|nil
        local owner = ac:GetOwner()
        if owner == nil or not owner:IsValid() then return end
        local comps = role_getInjectedComps(owner)
        if not comps or #comps <= 0 then return end
        for i = 1, #comps do
            role_destroy(comps[i]:get())
        end
    end, debug.traceback)
    if not ok then errWrapper(tostring(trace)) end
end
-- after init skin mesh
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:InitSkinColor",
    ---@param self R<UPBZAppearanceComponent>
    function(self)
        local ac = self:get()
        if not lowerStrEqual(ac.CurrentOutfit:ToString(), Role.lowerOutfitName) then
            clearRoles(ac)
            return
        end
        injectRole(ac)
    end
)
-- before preload preview
RegisterHook("/Script/ProjectPBZ.PBZAppearanceComponent:PreloadOutfitVisual",
    ---@param self R<UPBZAppearanceComponent>
    ---@param OutfitID R<FName>
    function(self, OutfitID)
        local ac = self:get()
        -- printWrapper("[preload]", OutfitID:get():ToString())
        if not lowerStrEqual(OutfitID:get():ToString(), Role.lowerOutfitName) then
            clearRoles(ac)
        end
    end
)
-- after changed to appearance outfit
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:EquipOutfit",
    ---@param self R<UPBZAppearanceComponent>
    ---@param OutfitID R<FName>
    ---@param bIsPreview R<boolean>
    function(self, OutfitID, bIsPreview)
        if not lowerStrEqual(OutfitID:get():ToString(), Role.lowerOutfitName) then
            clearRoles(self:get())
            return
        end
        injectRole(self:get())
    end)
--- redirect weapon's attach point
---@type fun(owner:APBZModularCharacter|nil)
local function redirectAttachGear(owner)
    if owner == nil then return end
    local comps = role_getInjectedComps(owner)
    if comps == nil or #comps <= 0 then return end
    local dstComp = comps[1]:get()
    role_attachGear(owner.Mesh, dstComp)
end
for _, v in pairs({
    "SetSlotWeapon",
    "SetCurrentWeapon",
    "SetArmed",
}) do
    hookScriptPost("/Script/SGameCombatSystem.CharacterWeaponsComponent:" .. v,
        ---@param self R<UCharacterWeaponsComponent>
        function(self, ...)
            redirectAttachGear(self:get():GetOwner())
        end)
end

hookScriptPost("/Script/SGameCombatSystem.CharacterWeaponsComponent:RefreshWeaponVisibilityForAttachPoint",
    ---@param self R<UCharacterWeaponsComponent>
    ---@param AttachPoint R<USceneComponent>
    function(self, AttachPoint)
        redirectAttachGear(AttachPoint:get():GetOwner())
    end)
