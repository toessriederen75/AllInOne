-- AllInOne: the time left of your buffs in minutes. Blizzard's buff icons
-- show long buffs in hours ("2 h" for the Rallying Cry of the Dragonslayer);
-- this shows minutes instead ("118 m"), and seconds in the last minute.
--
-- Blizzard's own time text is only made see-through and our text is drawn
-- on top of it, from our own timer: no Blizzard function is changed or
-- hooked, so the buff frame is not touched by add-on code (it reads auras
-- in its own layout passes, which add-on code must stay out of). Where the
-- game hides the time of a buff (it can in combat), Blizzard's text shows.
--
-- Cost: one pass over the buff icons twice a second.

local ADDON, ns = ...
if ns.env then setfenv(1, ns.env) end
local AIO, L = ns.AIO, ns.L

if GetLocale() == "deDE" then
    L["Buff times in minutes"] = "Buff-Zeiten in Minuten"
    L["Shows the time left of buffs in minutes instead of hours."] = "Zeigt die Restzeit von Buffs in Minuten statt in Stunden."
    L["Blizzard's buff icons show long buffs in hours (\"2 h\"). This shows the time left in minutes (\"118 m\"), and in seconds in the last minute. Your debuffs too."] =
        "Blizzards Buff-Symbole zeigen lange Buffs in Stunden («2 h»). Dieses Modul zeigt die Restzeit in Minuten («118 m»), in der letzten Minute in Sekunden. Auch bei deinen Debuffs."
end

local M = AIO:NewModule("buffminutes", {
    title    = L["Buff times in minutes"],
    short    = L["Shows the time left of buffs in minutes instead of hours."],
    desc     = L["Blizzard's buff icons show long buffs in hours (\"2 h\"). This shows the time left in minutes (\"118 m\"), and in seconds in the last minute. Your debuffs too."],
    category = "display",
    default  = true,
})

local IsSecret = _G.issecretvalue or function() return false end
local floor = math.floor

local overlays = {}   -- Blizzard button -> our font string

local function Format(left)
    if left >= 60 then return ("%d m"):format(floor(left / 60)) end
    return ("%d s"):format(floor(left))
end

-- Blizzard's time text of a buff button.
local function DurationText(b)
    return b.Duration or b.duration or (b.GetName and b:GetName() and _G[b:GetName() .. "Duration"])
end

-- When the buff of a button runs out (nil when not known or hidden).
local function Expires(b, filter)
    local info = b.buttonInfo
    if type(info) == "table" then
        local e = info.expirationTime
        if e ~= nil and not IsSecret(e) then return e end
        local id = info.auraInstanceID
        if id and not IsSecret(id) and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", id)
            if ok and a and not IsSecret(a.expirationTime) then return a.expirationTime end
        end
        return
    end
    -- Classic buttons: the aura index is the button's id.
    local index = b.GetID and b:GetID()
    if index and index > 0 and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, filter)
        if ok and a and not IsSecret(a.expirationTime) then return a.expirationTime end
    end
end

local function Restore(b)
    local o = overlays[b]
    if o then o:Hide() end
    local d = DurationText(b)
    if d then d:SetAlpha(1) end
end

local function Overlay(b, d)
    local o = overlays[b]
    if not o then
        o = b:CreateFontString(nil, "OVERLAY")
        o:SetFontObject(d:GetFontObject() or GameFontNormalSmall)
        local font, size, flags = d:GetFont()
        if font then o:SetFont(font, size, flags) end
        -- Centred on Blizzard's text, with room of its own: "118 m" is
        -- wider than "2 h" and would be cut off in that text's box.
        o:SetPoint("CENTER", d, "CENTER")
        o:SetWordWrap(false)
        overlays[b] = o
    end
    return o
end

local function Do(b, filter, now)
    if not b or not b:IsShown() then return end
    local d = DurationText(b)
    if not d then return end
    local e = M.enabled and Expires(b, filter)
    local left = e and e > 0 and (e - now)
    if not left or left <= 0 or not d:IsShown() then Restore(b) return end
    local o = Overlay(b, d)
    o:SetText(Format(left))
    o:SetTextColor(d:GetTextColor())
    o:Show()
    -- Blizzard's text only goes when ours is really there.
    if o:IsVisible() and (o:GetStringWidth() or 0) > 0 then
        d:SetAlpha(0)
    else
        Restore(b)
    end
end

local function Each(fn)
    local bf, df = _G.BuffFrame, _G.DebuffFrame
    if bf and bf.auraFrames then
        for _, b in ipairs(bf.auraFrames) do fn(b, "HELPFUL") end
    end
    if df and df.auraFrames then
        for _, b in ipairs(df.auraFrames) do fn(b, "HARMFUL") end
    end
    if not (bf and bf.auraFrames) then
        for i = 1, 32 do
            local b = _G["BuffButton" .. i]
            if not b then break end
            fn(b, "HELPFUL")
        end
        for i = 1, 16 do
            local b = _G["DebuffButton" .. i]
            if not b then break end
            fn(b, "HARMFUL")
        end
    end
end

local function Tick()
    local now = GetTime()
    Each(function(b, filter) Do(b, filter, now) end)
end

local ticker
function M:OnEnable()
    if not ticker then ticker = C_Timer.NewTicker(0.5, Tick) end
    Tick()
end

function M:OnDisable()
    if ticker then ticker:Cancel(); ticker = nil end
    for b in pairs(overlays) do Restore(b) end
end
