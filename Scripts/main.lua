---@alias R<T> RemoteUnrealParam<T>

local modName = "YYBEraMiku"
local modOutfitName = "pbz_outfit_yyberamiku"
Role = {
    lowerOutfitName = modOutfitName,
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

function TAW()
    local pc = FindFirstOf("BP_PlayerController_C")
    ---@type APBZModularCharacter
    local pawn = pc:K2_GetPawn()
    local dstComp = pawn:GetComponentByClass(Role:getCompClass())
    Role:attachGear(pawn.Mesh, dstComp)
end

---@param srcComp USkeletalMeshComponent
---@param dstComp USkeletalMeshComponent
function Role:attachGear(srcComp, dstComp)
    local ok, err = xpcall(function()
        assert(valid(srcComp) and valid(dstComp), "attachGear: invalid src/dst")

        ---@type UClass
        local meshClass = StaticFindObject("/Script/Engine.MeshComponent")

        -- 反序遍历：K2_AttachToComponent 会把 child 从 srcComp 上摘走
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
                if matched then
                    printWrapper("[attachGear] [matched]", socket:ToString(), child:GetFullName())
                end

                if matched and dstComp:DoesSocketExist(socket) then
                    if child:IsA(meshClass) then
                        printWrapper("[attachGear] [success]", socket:ToString(), child:GetFName():ToString())
                        child:K2_AttachToComponent(dstComp, socket, 0, 0, 1, false)
                    end
                end
            end
        end
    end, debug.traceback)

    if not ok then errWrapper("[attachGear] " .. tostring(err)) end
    printWrapper("[attachGear] [finished]")
end

---returns the UClass of the SkeletalMeshComponent Asset of InjectComponet
---@return UObject|nil
function Role:getCompClass()
    local res = StaticFindObject(Role.bindClassPath)
    if valid(res) then return res end

    local ok, loaded = pcall(function()
        -- load PA_Miku
        ---@diagnostic disable-next-line: missing-fields
        getRegistryHelpers():GetAsset({
            PackageName = FName("/Game/Mods/YYBEraMiku/Physics/PA_Miku"),
            AssetName = FName("PA_Miku")
        })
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
function Role:attach(owner)
    local class = Role:getCompClass()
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
        Role:destroy(comp)
        error(trace)
    end
    return comp
end

---returns owner's injected components
---@param owner APBZModularCharacter
---@return table<number,R<USkeletalMeshComponent>>|nil
function Role:getInjectedComps(owner)
    assert(valid(owner), stringWrapper("Role:isAttached - owner is nil"))
    return owner:K2_GetComponentsByClass(Role:getCompClass())
end

---destroy the component of addon role
---@param c USkeletalMeshComponent
function Role:destroy(c)
    printWrapper("pre destroy")
    ---@type nil|APBZModularCharacter
    local owner = c:GetOwner()
    printWrapper("after get owner")
    if owner == nil or not owner:IsValid() or owner:IsActorBeingDestroyed() then return end
    c:DetachFromParent(false, false)
    c:K2_DestroyComponent(c)
    -- c:K2_DestroyComponent(c)
    printWrapper("destroyed")
end

-- ------------------------------------------------

-- register script post hook
---@type fun(path:string,Callback:fun(self: UObject, ...))
local function hookScriptPost(path, Callback)
    local ok = pcall(RegisterHook, path,
        function(...) end,
        function(self, ...) Callback(self, ...) end)
    if not ok then printWrapper("[fail to register hook] " .. path) end
end
---@type fun(ac:UPBZAppearanceComponent)
local function injectRole(ac)
    local ok, trace = xpcall(function()
        ---@type APBZModularCharacter|nil
        local owner = ac:GetOwner()
        if owner == nil or not owner:IsValid() then return end
        local comps = Role:getInjectedComps(owner)
        if comps and #comps > 0 then return end
        local comp = Role:attach(owner)
        Role:attachGear(owner.Mesh, comp)
    end, debug.traceback)
    if not ok then printWrapper(trace) end
end
---@type fun(ac:UPBZAppearanceComponent)
local function clearRoles(ac)
    local ok, trace = xpcall(function()
        ---@type APBZModularCharacter|nil
        local owner = ac:GetOwner()
        if owner == nil or not owner:IsValid() then return end
        local comps = Role:getInjectedComps(owner)
        if not comps or #comps <= 0 then return end
        printWrapper(#comps, comps)
        for i = 1, #comps do
            Role:attachGear(comps[i]:get(), owner.Mesh)
            Role:destroy(comps[i]:get())
        end
    end, debug.traceback)
    if not ok then printWrapper(trace) end
end
-- after init skin mesh
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:InitSkinColor",
    ---@param self R<UPBZAppearanceComponent>
    function(self)
        printWrapper("[InitSkinColor]", self:get():GetOwner())
        local ac = self:get()
        if not lowerStrEqual(ac.CurrentOutfit:ToString(), Role.lowerOutfitName) then
            clearRoles(ac)
            return
        end
        injectRole(ac)
    end
)
-- after changed to appearance outfit
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:EquipOutfit",
    ---@param self R<UPBZAppearanceComponent>
    ---@param OutfitID R<FName>
    ---@param bIsPreview R<boolean>
    function(self, OutfitID, bIsPreview)
        printWrapper("[EquipOutfit]",
            self:get().CurrentOutfit:ToString(),
            OutfitID:get():ToString()
        )
        if not lowerStrEqual(OutfitID:get():ToString(), Role.lowerOutfitName) then
            clearRoles(self:get())
            return
        end
        injectRole(self:get())
    end)
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:ApplyOutfitVisual",
    ---@param self R<UPBZAppearanceComponent>
    ---@param OutfitID R<FName>
    ---@param bShowHat R<boolean>
    ---@param SkinColor R<EPBZSkinColor>
    ---@param bForceApplyMeshes R<boolean>
    function(self, OutfitID, bShowHat, SkinColor, bForceApplyMeshes)
        printWrapper("[ApplyOutfitVisual]", OutfitID:get():ToString())
        if not lowerStrEqual(OutfitID:get():ToString(), Role.lowerOutfitName) then
            clearRoles(self:get())
            return
        end
    end
)


---@param name string
local function hookWeapon(name)
    RegisterHook("/Script/ProjectPBZ.PBZWeapon:" .. name,
        ---@param self R<APBZWeapon>
        function(self, ...) printWrapper("[pre] [" .. name .. "]") end,
        ---@param self R<APBZWeapon>
        function(self, ...) printWrapper("[post] [" .. name .. "]") end)
end
for _, n in ipairs({
    "Equip", "Unequip", "Sheathe", "Unsheathe", "HiddenWeapon",
    "GetWeaponType", "GetSkeletalMesh", "GetOwnerCharacter",
}) do hookWeapon(n) end
