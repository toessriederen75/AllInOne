-- AllInOne: your own portrait framed like an elite or rare mob – the gold
-- dragon, the silver rare frame or the silver dragon of a rare elite.
--
-- Older frames (one big frame picture): our picture lies exactly over
-- Blizzard's, mirrored for the player side. Newer frames: the boss frame
-- around the portrait, mirrored, with an offset you can fine-tune.
-- Blizzard's own textures are not changed.
--
-- Cost: one texture, set when the option changes.

local ADDON, ns = ...
if ns.env then setfenv(1, ns.env) end
local AIO, L = ns.AIO, ns.L

if GetLocale() == "deDE" then
    L["Elite portrait"]        = "Elite-Porträt"
    L["Your portrait framed like an elite or rare mob."] = "Dein Porträt umrandet wie bei einem Elite- oder Rar-Gegner."
    L["Frames your own portrait like an elite or rare mob: gold dragon, silver rare frame or silver dragon."] =
        "Umrandet dein eigenes Porträt wie bei einem Elite- oder Rar-Gegner: goldener Drache, silberner Rahmen oder silberner Drache."
    L["Style"]                 = "Stil"
    L["Elite (gold dragon)"]   = "Elite (goldener Drache)"
    L["Rare (silver)"]         = "Rar (silbern)"
    L["Rare elite (silver dragon)"] = "Rar-Elite (silberner Drache)"
    L["Shift sideways"]        = "Seitlich verschieben"
    L["Shift up / down"]       = "Nach oben / unten verschieben"
end

local STYLES = {
    -- classic frame picture, newer boss atlas
    elite     = { "Interface\\TargetingFrame\\UI-TargetingFrame-Elite", "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged", "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold" },
    rare      = { "Interface\\TargetingFrame\\UI-TargetingFrame-Rare", "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver" },
    rareelite = { "Interface\\TargetingFrame\\UI-TargetingFrame-Rare-Elite", "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver" },
}

local M = AIO:NewModule("playerborder", {
    title    = L["Elite portrait"],
    short    = L["Your portrait framed like an elite or rare mob."],
    desc     = L["Frames your own portrait like an elite or rare mob: gold dragon, silver rare frame or silver dragon."],
    category = "display",
    default  = false,
    defaults = { style = "elite", x = 0, y = 0 },
    options  = {
        { type = "select", key = "style", label = L["Style"], width = 200, values = {
            { value = "elite", label = L["Elite (gold dragon)"] },
            { value = "rare", label = L["Rare (silver)"] },
            { value = "rareelite", label = L["Rare elite (silver dragon)"] } } },
        { type = "slider", key = "x", label = L["Shift sideways"], min = -40, max = 40, step = 1 },
        { type = "slider", key = "y", label = L["Shift up / down"], min = -40, max = 40, step = 1 },
    },
})

local tex

local function AtlasExists(name)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    return ok and info ~= nil, info
end

function M:Apply()
    local frame = _G.PlayerFrame
    if not frame then return end
    if not self.enabled then if tex then tex:Hide() end return end
    local style = STYLES[self.db.style] or STYLES.elite
    if not tex then
        tex = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    end
    tex:ClearAllPoints()
    local x, y = self.db.x or 0, self.db.y or 0
    local classic = _G.PlayerFrameTexture
    if classic then
        -- One frame picture: ours lies on Blizzard's, mirrored like it.
        tex:SetTexture(style[1])
        tex:SetTexCoord(1, 0.09375, 0, 0.78125)
        tex:SetPoint("TOPLEFT", classic, "TOPLEFT", x, y)
        tex:SetPoint("BOTTOMRIGHT", classic, "BOTTOMRIGHT", x, y)
    else
        -- Newer frame: the boss frame around the portrait, mirrored.
        local atlas, info
        for i = 2, #style do
            local ok, inf = AtlasExists(style[i])
            if ok then atlas, info = style[i], inf break end
        end
        local container = frame.PlayerFrameContainer or frame
        local portrait = _G.PlayerPortrait or container.PlayerPortrait
        if atlas then
            tex:SetAtlas(atlas, true)
            if info and info.leftTexCoord then
                tex:SetTexCoord(info.rightTexCoord, info.leftTexCoord, info.topTexCoord, info.bottomTexCoord)
            end
        else
            -- No boss atlas on this client: the classic picture's dragon part.
            tex:SetTexture(style[1])
            tex:SetTexCoord(1, 0.6, 0, 0.78125)
            tex:SetSize(90, 90)
        end
        if portrait then
            tex:SetPoint("CENTER", portrait, "CENTER", -6 + x, 4 + y)
        else
            tex:SetPoint("TOPLEFT", container, "TOPLEFT", -8 + x, 7 + y)
        end
    end
    tex:Show()
end

function M:OnEnable() self:Apply() end
function M:OnDisable() self:Apply() end
function M:OnSettingChanged() self:Apply() end
M:On("PLAYER_ENTERING_WORLD", function() M:Apply() end)
