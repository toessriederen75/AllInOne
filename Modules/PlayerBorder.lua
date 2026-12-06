-- AllInOne: your own portrait framed like an elite or rare mob (classic dragon).
--
-- Newer player frame (WoW Forever): the classic dragon of the older target
-- frame, cut to its dragon part, mirrored and set around the portrait.
-- Older player frame (one big frame picture, TBC): the classic elite or rare
-- frame picture lies exactly over Blizzard's, mirrored.
-- Blizzard's own textures are not changed. Thanks to Leatrix Plus for the
-- positions on the newer frame.
--
-- Cost: one texture, set when the option changes.

local ADDON, ns = ...
if ns.env then setfenv(1, ns.env) end
local AIO, L = ns.AIO, ns.L

if GetLocale() == "deDE" then
    L["Elite portrait"]        = "Elite-Porträt"
    L["Your portrait framed like an elite or rare mob."] = "Dein Porträt umrandet wie bei einem Elite- oder Rar-Gegner."
    L["Frames your own portrait like an elite or rare mob."] =
        "Umrandet dein eigenes Porträt wie bei einem Elite- oder Rar-Gegner."
    L["Style"]                 = "Stil"
    L["Classic elite (gold dragon)"] = "Klassisch Elite (goldener Drache)"
    L["Classic rare (silver dragon)"] = "Klassisch Rar (silberner Drache)"
    L["Shift sideways"]        = "Seitlich verschieben"
    L["Shift up / down"]       = "Nach oben / unten verschieben"
end

-- Classic frame pictures (the dragon part on the newer frame).
local CLASSIC = {
    classicelite = "Interface\\TargetingFrame\\UI-TargetingFrame-Elite",
    classicrare  = "Interface\\TargetingFrame\\UI-TargetingFrame-Rare",
    rareelite    = "Interface\\TargetingFrame\\UI-TargetingFrame-Rare",   -- older setting
}
-- On the older player frame every style becomes its classic picture.
local OLDFRAME = {
    elite = CLASSIC.classicelite, boss = CLASSIC.classicelite, classicelite = CLASSIC.classicelite,
    rare = CLASSIC.classicrare, classicrare = CLASSIC.classicrare, rareelite = CLASSIC.classicrare,
}

local M = AIO:NewModule("playerborder", {
    title    = L["Elite portrait"],
    short    = L["Your portrait framed like an elite or rare mob."],
    desc     = L["Frames your own portrait like an elite or rare mob."],
    category = "display",
    default  = false,
    defaults = { style = "classicelite", x = 0, y = 0 },
    options  = {
        { type = "select", key = "style", label = L["Style"], width = 220, values = {
            { value = "classicelite", label = L["Classic elite (gold dragon)"] },
            { value = "classicrare", label = L["Classic rare (silver dragon)"] } } },
        { type = "slider", key = "x", label = L["Shift sideways"], min = -30, max = 30, step = 1 },
        { type = "slider", key = "y", label = L["Shift up / down"], min = -30, max = 30, step = 1 },
    },
})

local tex

function M:Apply()
    local frame = _G.PlayerFrame
    if not frame then return end
    if not self.enabled then if tex then tex:Hide() end return end
    -- Older settings (modern styles) become the classic one of their colour.
    local style = self.db.style
    if style ~= "classicelite" and style ~= "classicrare" then
        style = (style == "rare" or style == "rareelite") and "classicrare" or "classicelite"
        self.db.style = style
    end
    local x, y = self.db.x or 0, self.db.y or 0
    local container = frame.PlayerFrameContainer
    local portrait = container and container.PlayerPortrait or _G.PlayerPortrait

    if not tex then
        tex = (container or frame):CreateTexture(nil, "OVERLAY", nil, 7)
    end
    tex:ClearAllPoints()
    tex:SetTexCoord(0, 1, 0, 1)

    if container and portrait then
        -- Newer frame, classic dragon: its part of the classic picture,
        -- mirrored, scaled from the 64 px target portrait to the player's.
        local file = CLASSIC[style] or OLDFRAME[style] or CLASSIC.classicelite
        local s = (portrait:GetWidth() or 60) / 64
        if s <= 0 then s = 60 / 64 end
        tex:SetTexture(file)
        tex:SetTexCoord(1, 0.5567, 0, 0.78125)
        tex:SetSize(113 * s, 99 * s)
        tex:SetPoint("TOPLEFT", portrait, "CENTER", -73 * s + x, 44 * s + y)
    elseif _G.PlayerFrameTexture then
        -- Older frame: the whole classic frame picture over Blizzard's.
        tex:SetTexture(OLDFRAME[style] or CLASSIC.classicelite)
        tex:SetTexCoord(1, 0.09375, 0, 0.78125)
        tex:SetPoint("TOPLEFT", _G.PlayerFrameTexture, "TOPLEFT", x, y)
        tex:SetPoint("BOTTOMRIGHT", _G.PlayerFrameTexture, "BOTTOMRIGHT", x, y)
    else
        tex:Hide()
        return
    end
    tex:Show()
end

function M:OnEnable() self:Apply() end
function M:OnDisable() self:Apply() end
function M:OnSettingChanged() self:Apply() end
M:On("PLAYER_ENTERING_WORLD", function() M:Apply() end)
