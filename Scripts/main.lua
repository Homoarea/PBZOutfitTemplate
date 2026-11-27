---@alias R<T> RemoteUnrealParam<T>

local addon = {
    modName = "YYBEraMiku",
    lowerOutfitName = "pbz_outfit_yyberamiku",
    driverPath = "/Game/Mods/YYBEraMiku/Mesh/SK_Driver.SK_Driver",
    bindClassPath = "/Game/Mods/YYBEraMiku/BlueprintWrapper/BP_Bind.BP_Bind_C",
    relativeTransform = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } },
}
-- ------------------------------------------------
-- basic functions

-- get field
local function field(ref, key) return ref[key] end
local function getMethod(ref, name)
    local ok, v = pcall(field, ref, name)
    return ok and type(v) == "function" and v or nil
end
-- as object from reference
---@generic T
---@type fun(ref:R<T>):T|nil
local function asObject(ref)
    local kind = type(ref)
    if kind ~= "table" and kind ~= "userdata" then return end
    if not ref:IsValid() then return end
    return ref:get()
end
local function valid(ref) return ref ~= nil and asObject(ref) ~= nil end
local function same(a, b)
    a, b = asObject(a), asObject(b)
    return a ~= nil and b ~= nil and a:GetAddress() == b:GetAddress()
end
local function printWrapper(...) print("[" .. addon.modName .. "]", ...) end
-- ------------------------------------------------
-- addon of charactor
local cache = {
    ---@type ABP_PlayerController_C | APlayerController| nil
    pc = nil,
    ---@type ABP_Renewal_Hun_C | nil
    pawn = nil
}


---@return UClass|nil
function addon:getAssetClass()
    local res = asObject(LoadAsset(addon.bindClassPath)) or asObject(StaticFindObject(addon.bindClassPath))
    assert(valid(res), "could not load bind actor component")
    return res
end

---create component attached owner and returns ref of component
---@param owner ABP_Renewal_Hun_C|ABP_Seq_Hun_C|ABP_PreviewAppearance_Hun_C
---@return USkeletalMeshComponent
function addon:createRole(owner)
    local skinClass = addon:getAssetClass()
    ---@type USkeletalMeshComponent
    local injectComp = owner:AddComponentByClass(
        skinClass, true, addon.relativeTransform, true)
    assert(valid(injectComp), "failed to allocate inject component")

    local ok, trace = xpcall(function()
        assert(injectComp:K2_AttachToComponent(
                owner.Mesh, FName("None"), 2, 2, 2, false),
            "failed to attach to component")
        injectComp:AddTickPrerequisiteComponent(owner.Mesh)
        owner:FinishAddComponent(injectComp, true, addon.relativeTransform)
        injectComp:SetHiddenInGame(false, false)
        injectComp:SetVisibility(true, false)
        assert(valid(injectComp:GetAnimInstance()),
            "inject component,anim instance invalid")
    end, debug.traceback)
    if not ok then
        addon:destroy(injectComp)
        error(trace)
    end
    return injectComp
end

---destroy the component of addon role
---@param c USkeletalMeshComponent
function addon:destroyRole(c)
    if not c or c == nil or not valid(c) then return end
    ---@type nil|APBZModularCharacter
    local owner = c:GetOwner()
    if not valid(owner) or owner == nil or owner:IsActorBeingDestroyed() then return end
    c:K2_DestroyComponent(c)
end

-- ------------------------------------------------
-- register script post hook


---@type fun(path:string,Callback:fun(self: UObject, ...))
local function hookScriptPost(path, Callback)
    local ok = pcall(RegisterHook, path,
        function(self, ...) end,
        function(self, ...) Callback(self, ...) end)
    if not ok then printWrapper("[fail to register hook] " .. path) end
end

-- after init skin mesh
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:InitSkinColor",
    ---@param self R<UPBZAppearanceComponent>
    function(self)
        printWrapper("[PBZAppearanceComponent.InitSkinColor]", self:get().CurrentOutfit:ToString())
    end)
-- after switch to appearance at preview
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:ApplyOutfitVisual",
    ---@param self R<UPBZAppearanceComponent>
    ---@param OutfitID R<FName>
    ---@param bShowHat R<boolean>
    ---@param SkinColor R<EPBZSkinColor>
    ---@param bForceApplyMeshes R<boolean>
    function(self, OutfitID, bShowHat, SkinColor, bForceApplyMeshes)
        printWrapper("[ApplyOutfitVisual]",
            OutfitID:get():ToString(),
            bShowHat:get(),
            bForceApplyMeshes:get())
    end)
-- after changed to appearance outfit
hookScriptPost("/Script/ProjectPBZ.PBZAppearanceComponent:EquipOutfit",
    ---@param self R<UPBZAppearanceComponent>
    ---@param OutfitID R<FName>
    ---@param bIsPreview R<boolean>
    function(self, OutfitID, bIsPreview)
        printWrapper("[EquipOutfit]",
            self:get().CurrentOutfit:ToString(),
            OutfitID:get():ToString(),
            bIsPreview:get()
        )
    end)
