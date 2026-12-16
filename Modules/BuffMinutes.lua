-- AllInOne: the time left of your buffs in minutes. Blizzard's buff icons
-- show long buffs in hours ("2 h" for the Rallying Cry of the Dragonslayer);
-- this shows minutes instead ("118 m"), and seconds in the last minute.
--
-- Right after Blizzard writes its time under an icon, the same text is
-- written again in minutes (a secure post-hook: Blizzard's own code runs
-- unchanged and is not tainted). Where the game hides the time of a buff
-- (it can in combat), or a client has no such function, Blizzard's text
-- stays as it is.
--
-- Cost: one short text update per icon whenever Blizzard updates its time.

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

local function Format(left)
    if left >= 60 then return ("%d m"):format(floor(left / 60)) end
    return ("%d s"):format(floor(left))
end

-- Blizzard's time text of a buff button.
local function DurationText(b)
    return b.Duration or b.duration or (b.GetName and b:GetName() and _G[b:GetName() .. "Duration"])
end

-- Runs right after Blizzard has written the time of a button.
local function After(b, timeLeft)
    if not M.enabled or type(timeLeft) ~= "number" or IsSecret(timeLeft) or timeLeft <= 0 then return end
    local d = DurationText(b)
    if d and d:IsShown() then d:SetText(Format(timeLeft)) end
end

local hooked = {}
local function HookButton(b)
    if hooked[b] or type(b) ~= "table" or type(b.UpdateDuration) ~= "function" then return end
    hooked[b] = true
    hooksecurefunc(b, "UpdateDuration", After)
end

local function HookAll()
    -- Classic buff frame: one global function for every button.
    if not hooked.global and type(_G.AuraButton_UpdateDuration) == "function" then
        hooked.global = true
        hooksecurefunc("AuraButton_UpdateDuration", After)
    end
    -- Newer buff frame: each button has the method (copied from the mixin
    -- when the button was made), so existing buttons are hooked one by one.
    for _, frame in ipairs({ _G.BuffFrame, _G.DebuffFrame }) do
        if frame and frame.auraFrames then
            for _, b in ipairs(frame.auraFrames) do HookButton(b) end
        end
    end
end

function M:OnEnable()
    HookAll()
    -- Buttons can be made later (more buffs than before): look again now
    -- and then. Cheap: only buttons not yet hooked are touched.
    if not self.ticker then self.ticker = C_Timer.NewTicker(5, HookAll) end
end

function M:OnDisable()
    -- The hooks stay, but do nothing while the module is off; Blizzard writes
    -- its own text again at its next update.
end

M:On("UNIT_AURA", function(unit) if unit == "player" then HookAll() end end)
