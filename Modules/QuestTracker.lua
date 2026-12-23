-- AllInOne: quest tracker. Every quest of your log, grouped by the place it
-- belongs to (the headers of the quest log: zone, dungeon, class, city),
-- with level, objectives and a button for the item the quest needs – one
-- click uses it.
--
-- Our own window, Blizzard's tracker is hidden while it is on (switchable).
-- Item buttons are the game's secure buttons, so in combat only the texts
-- change; when quests or objectives come or go, the list is rebuilt after
-- combat.
--
-- Cost: the list is built when the quest log or the bags change (at most
-- five times a second), nothing runs on a timer.

local ADDON, ns = ...
if ns.env then setfenv(1, ns.env) end
local AIO, L = ns.AIO, ns.L
local Style = AIO.Style

-- Cooldown spiral. On the newer client the times can be protected values,
-- which can't be compared: they go to the spiral unchecked (it can show
-- them), and nothing breaks if it can't.
local function ShowCooldown(cd, start, dur, on)
    local secret = _G.issecretvalue
    if secret and (secret(start) or secret(dur) or secret(on)) then
        if not pcall(cd.SetCooldown, cd, start, dur) then cd:Clear() end
        return
    end
    if start and dur and dur > 1.5 and on ~= 0 then cd:SetCooldown(start, dur) else cd:Clear() end
end
local C = Style.color

if GetLocale() == "deDE" then
    L["Quest tracker"]           = "Quest-Tracker"
    L["All your quests by place, with objectives and quest items."] = "Alle Quests nach Ort, mit Zielen und Quest-Gegenständen."
    L["Shows the quests you track in the quest log (or every quest of your log), grouped by the place it belongs to (the headers of the quest log), with level, objectives and a button for the item the quest needs. Click a place or a quest to fold it, Shift-click a quest to link it in the chat, right-click a quest to stop tracking it. Hold Alt and drag the title to move it."] =
        "Zeigt die Quests, die du im Questlog verfolgst (oder alle Quests deines Questlogs), gruppiert nach dem Ort, zu dem sie gehören (die Überschriften des Questlogs), mit Stufe, Zielen und einem Knopf für den Gegenstand, den die Quest braucht. Klick auf einen Ort oder eine Quest klappt sie ein, Shift-Klick auf eine Quest verlinkt sie im Chat, Rechtsklick hört auf, sie zu verfolgen. Mit gedrückter Alt-Taste und Ziehen am Titel verschiebst du ihn."
    L["Only quests tracked in the quest log"] = "Nur Quests, die im Questlog verfolgt werden"
    L["Current zone first"]      = "Aktuelle Zone zuerst"
    L["Hide Blizzard's quest tracker"] = "Blizzards Quest-Tracker ausblenden"
    L["Show quest items"]        = "Quest-Gegenstände zeigen"
    L["Finished objectives"]     = "Erledigte Ziele zeigen"
    L["Width"]                   = "Breite"
    L["Height"]                  = "Höhe"
    L["Text size"]               = "Textgrösse"
    L["Reset position"]          = "Position zurücksetzen"
    L["Show hidden quests again"] = "Ausgeblendete Quests wieder zeigen"
    L["Quests: %d/%d"]           = "Quests: %d/%d"
    L["Quest Complete!"]         = "Quest abgeschlossen!"
    L["Quest failed"]            = "Quest gescheitert"
    L["Turn in"]                 = "Abgeben"
    L["… %d more"]               = "… %d weitere"
    L["Click: fold · Shift: link in chat · Right-click: hide"] = "Klick: einklappen · Shift: im Chat verlinken · Rechtsklick: ausblenden"
    L["Click: fold all · Alt + drag: move"] = "Klick: alles einklappen · Alt + Ziehen: verschieben"
    L["Updated after combat"]    = "Wird nach dem Kampf aktualisiert"
    L["Click: show on the map"]  = "Klick: auf der Karte zeigen"
end

local defaults = {
    follow = true, zoneFirst = true, hideBlizzard = true, items = true, showDone = false,
    width = 260, height = 520, font = 12,
    point = { "TOPRIGHT", "UIParent", "TOPRIGHT", -80, -260 },
    folded = {}, hidden = {}, collapsed = false,
}

local M = AIO:NewModule("questtracker", {
    title    = L["Quest tracker"],
    short    = L["All your quests by place, with objectives and quest items."],
    desc     = L["Shows the quests you track in the quest log (or every quest of your log), grouped by the place it belongs to (the headers of the quest log), with level, objectives and a button for the item the quest needs. Click a place or a quest to fold it, Shift-click a quest to link it in the chat, right-click a quest to stop tracking it. Hold Alt and drag the title to move it."],
    category = "quests",
    default  = true,
    defaults = defaults,
    -- Questie brings its own tracker: while that is on, ours pauses.
    conflictCheck = function()
        local q = _G.Questie
        local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)("Questie")
        if not loaded or type(q) ~= "table" then return end
        local p = q.db and q.db.profile
        if type(p) == "table" and p.trackerEnabled == false then return end
        return "Questie"
    end,
    options  = {
        { type = "toggle", key = "hideBlizzard", label = L["Hide Blizzard's quest tracker"] },
        { type = "toggle", key = "follow", label = L["Only quests tracked in the quest log"] },
        { type = "toggle", key = "zoneFirst", label = L["Current zone first"], half = true },
        { type = "toggle", key = "items", label = L["Show quest items"], half = true },
        { type = "toggle", key = "showDone", label = L["Finished objectives"], half = true },
        { type = "slider", key = "width", label = L["Width"], min = 180, max = 420, step = 10 },
        { type = "slider", key = "height", label = L["Height"], min = 200, max = 900, step = 20 },
        { type = "slider", key = "font", label = L["Text size"], min = 9, max = 16, step = 1 },
        { type = "button", label = L["Show hidden quests again"], func = function(m)
            wipe(m.db.hidden); m:Update(true)
        end },
        { type = "button", label = L["Reset position"], func = function(m)
            m.db.point = nil; AIO.CopyDefaults(m.db, defaults); m:Place()
        end },
    },
})

-- ---------------------------------------------------------------------------
-- Reading the quest log
-- ---------------------------------------------------------------------------

local CQ = C_QuestLog or {}

local function MaxQuests()
    if CQ.GetMaxNumQuestsCanAccept then
        local ok, n = pcall(CQ.GetMaxNumQuestsCanAccept)
        if ok and n and n > 0 then return n end
    end
    return _G.MAX_QUESTLOG_QUESTS or _G.MAX_QUESTS or 25
end

-- Whether the quest is tracked in the quest log (its tick there).
local function IsWatched(index, questID)
    if _G.IsQuestWatched and index then
        local ok, w = pcall(_G.IsQuestWatched, index)
        if ok then return w and true or false end
    end
    if CQ.GetQuestWatchType and questID then
        local ok, t = pcall(CQ.GetQuestWatchType, questID)
        if ok then return t ~= nil end
    end
    if CQ.IsQuestWatched and questID then
        local ok, w = pcall(CQ.IsQuestWatched, questID)
        if ok then return w and true or false end
    end
    return true
end

-- Tracked, by the quest alone (for quests of folded places, which have no
-- line in the quest log right now). Unknown: not shown.
local function WatchedByID(questID)
    if not questID then return false end
    if CQ.GetQuestWatchType then
        local ok, t = pcall(CQ.GetQuestWatchType, questID)
        if ok then return t ~= nil end
    end
    if CQ.IsQuestWatched then
        local ok, w = pcall(CQ.IsQuestWatched, questID)
        if ok then return w and true or false end
    end
    -- Classic: the watch list holds quest log lines; folded ones are not
    -- among them, so look the quest up in the list of watches.
    if _G.GetNumQuestWatches and _G.GetQuestIndexForWatch and CQ.GetQuestIDForLogIndex then
        for w = 1, GetNumQuestWatches() or 0 do
            local idx = GetQuestIndexForWatch(w)
            local ok, id = pcall(CQ.GetQuestIDForLogIndex, idx)
            if ok and id == questID then return true end
        end
    end
    return false
end

-- Stops tracking the quest in the quest log too.
local function Unwatch(index, questID)
    if CQ.RemoveQuestWatch and questID then
        if pcall(CQ.RemoveQuestWatch, questID) then return true end
    end
    if _G.RemoveQuestWatch and index then
        if pcall(_G.RemoveQuestWatch, index) then return true end
    end
end

local function Tag(questID)
    local id
    if CQ.GetQuestTagInfo then
        local ok, info = pcall(CQ.GetQuestTagInfo, questID)
        if ok and type(info) == "table" then id = info.tagID end
    elseif GetQuestTagInfo then
        local ok, t = pcall(GetQuestTagInfo, questID)
        if ok then id = t end
    end
    if id == 81 then return "D" elseif id == 62 then return "R" elseif id == 1 then return "+" end
    return ""
end

-- Older clients name the kind of quest in the quest log itself.
local TAG_TEXT = {
    [_G.LFG_TYPE_DUNGEON or "Dungeon"] = "D", Dungeon = "D", Dungeon_Heroic = "D",
    [_G.RAID or "Raid"] = "R", Raid = "R", [_G.ELITE or "Elite"] = "+", Elite = "+",
}
local function TagOf(questID, text)
    local t = questID and Tag(questID) or ""
    if t == "" and type(text) == "string" then t = TAG_TEXT[text] or "" end
    return t
end

--- Objectives of a quest: list of { text, done }.
local function Objectives(index, questID)
    local list = {}
    if CQ.GetQuestObjectives and questID then
        local ok, objs = pcall(CQ.GetQuestObjectives, questID)
        if ok and type(objs) == "table" then
            for _, o in ipairs(objs) do
                if o.text and o.text ~= "" then list[#list + 1] = { o.text, o.finished } end
            end
            return list
        end
    end
    if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
        for i = 1, GetNumQuestLeaderBoards(index) or 0 do
            local text, _, done = GetQuestLogLeaderBoard(i, index)
            if text and text ~= "" then list[#list + 1] = { text, done } end
        end
    end
    return list
end

-- ---------------------------------------------------------------------------
-- The item a quest needs
-- ---------------------------------------------------------------------------

-- Usable quest items in the bags: item ID -> name.
local bagItems = {}
local function ScanBags()
    wipe(bagItems)
    local GetSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local GetID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
    local Spell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    local Info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (GetSlots and GetID and Spell and Info) then return end
    for bag = 0, (_G.NUM_BAG_SLOTS or 4) do
        for slot = 1, GetSlots(bag) or 0 do
            local id = GetID(bag, slot)
            if id and not bagItems[id] then
                local _, _, _, _, _, classID = Info(id)
                if classID == 12 and Spell(id) then
                    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or GetItemInfo(id)
                    bagItems[id] = name or false
                end
            end
        end
    end
end

-- Questie's database, when it is installed: the item a quest hands out
-- (and needs used).
local questieDB
local function QuestieItem(questID)
    if questieDB == nil then
        questieDB = false
        local loader = _G.QuestieLoader
        if loader and loader.ImportModule then
            local ok, db = pcall(loader.ImportModule, loader, "QuestieDB")
            if ok and type(db) == "table" and db.QueryQuestSingle then questieDB = db end
        end
    end
    if not questieDB then return end
    local ok, id = pcall(questieDB.QueryQuestSingle, questID, "sourceItemId")
    if ok and type(id) == "number" and id > 0 and bagItems[id] ~= nil then return id end
end

local function ItemFor(index, questID, objectives)
    -- The game knows it (newer clients).
    if GetQuestLogSpecialItemInfo then
        local ok, link = pcall(GetQuestLogSpecialItemInfo, index)
        if ok and type(link) == "string" then
            local id = tonumber(link:match("item:(%d+)"))
            if id then return id end
        end
    end
    local id = questID and QuestieItem(questID)
    if id then return id end
    -- A usable quest item whose name the objectives mention.
    for itemID, name in pairs(bagItems) do
        if name then
            for _, o in ipairs(objectives) do
                if o[1]:find(name, 1, true) then return itemID end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Building the list
-- ---------------------------------------------------------------------------

-- Places folded in Blizzard's quest log hide their quests from the game's
-- list. We open them for a moment, read, and fold them again (not while
-- the quest log is open, and not in combat); otherwise the quests last
-- read for that place are shown.
local Expand = (CQ.ExpandQuestHeader) or _G.ExpandQuestHeader
local Collapse = (CQ.CollapseQuestHeader) or _G.CollapseQuestHeader
local cache = {}            -- place -> quests read last time
local quiet = false         -- our own folding, its updates are ignored

local function LogOpen()
    local q = _G.QuestLogFrame or _G.QuestMapFrame or _G.WorldMapFrame
    return q and q:IsVisible()
end

local function ReadAll(fn)
    local n = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
    local folded = {}
    for i = 1, n do
        local title, _, _, isHeader, isCollapsed = GetQuestLogTitle(i)
        if isHeader and isCollapsed then folded[title] = true end
    end
    local opened = false
    if next(folded) and Expand and Collapse and not InCombatLockdown() and not LogOpen() then
        quiet, opened = true, true
        pcall(Expand, 0)
        n = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
    end
    for i = 1, n do fn(i, opened and false or nil, folded) end
    if opened then
        for i = n, 1, -1 do
            local title, _, _, isHeader = GetQuestLogTitle(i)
            if isHeader and folded[title] then pcall(Collapse, i) end
        end
        C_Timer.After(0.5, function() quiet = false end)
    end
    return folded, opened
end

--- Groups in order: { name, quests = { {title, level, tag, done, index, id, objectives, item} } }
local function Collect()
    local db = M.db
    local groups, current, count = {}, nil, 0
    local entries = {}
    local folded, opened = ReadAll(function(i)
        local e = { GetQuestLogTitle(i) }
        e.i = i
        e.objs = (not e[4] and e[1]) and Objectives(i, e[8]) or nil
        e.item = (not e[4] and e[1] and db.items) and ItemFor(i, e[8], e.objs) or nil
        entries[#entries + 1] = e
    end)
    for _, e in ipairs(entries) do
        local title, level, _, isHeader, _, done, _, questID = e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8]
        local i = e.i
        if title then
            if isHeader then
                current = { name = title, quests = {} }
                groups[#groups + 1] = current
            else
                count = count + 1
                if (not db.follow or IsWatched(i, questID)) and not (questID and db.hidden[questID]) then
                    if not current then
                        current = { name = "", quests = {} }
                        groups[#groups + 1] = current
                    end
                    current.quests[#current.quests + 1] = {
                        title = title, level = level or 0, tag = TagOf(questID, e[3]),
                        done = done, index = i, id = questID, objectives = e.objs or {},
                        item = e.item,
                    }
                end
            end
        end
    end
    -- Folded places we could not open: the quests read last time, as far
    -- as they are still tracked. What was read openly is remembered as it
    -- is, also when nothing of the place is tracked.
    for _, g in ipairs(groups) do
        if #g.quests == 0 and folded[g.name] and not opened then
            local keep = {}
            for _, q in ipairs(cache[g.name] or {}) do
                if (not db.follow or WatchedByID(q.id)) and not (q.id and db.hidden[q.id]) then
                    keep[#keep + 1] = q
                end
            end
            g.quests = keep
            count = count + #keep
        else
            cache[g.name] = g.quests
        end
    end
    local _, total = GetNumQuestLogEntries()
    if type(total) == "number" and total > 0 then count = total end
    -- Empty places go, the current zone comes first.
    local out = {}
    local zone, sub = GetRealZoneText and GetRealZoneText(), GetSubZoneText and GetSubZoneText()
    for _, g in ipairs(groups) do
        if #g.quests > 0 then
            if db.zoneFirst and (g.name == zone or g.name == sub) then table.insert(out, 1, g)
            else out[#out + 1] = g end
        end
    end
    return out, count
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local f
local lines, buttons = {}, {}
local layoutKey            -- shape of the list last laid out
local pending = false

local function SavePosition()
    local point, _, rel, x, y = f:GetPoint(1)
    if point then M.db.point = { point, "UIParent", rel, math.floor((x or 0) + 0.5), math.floor((y or 0) + 0.5) } end
end

function M:Place()
    if not f or InCombatLockdown() then return end
    local p = self.db.point or defaults.point
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[3] or p[1], p[4] or 0, p[5] or 0)
    f:SetWidth(self.db.width)
end

-- ---------------------------------------------------------------------------
-- Showing a quest on the map
-- ---------------------------------------------------------------------------

local mapIDs   -- map name -> map ID, built the first time it is needed

local function MapByName(name)
    if not (name and C_Map and C_Map.GetMapChildrenInfo) then return end
    if not mapIDs then
        mapIDs = {}
        for _, root in ipairs({ 947, 946 }) do
            local ok, list = pcall(C_Map.GetMapChildrenInfo, root, nil, true)
            if ok and type(list) == "table" then
                for _, m in ipairs(list) do
                    if m.name and not mapIDs[m.name] then mapIDs[m.name] = m.mapID end
                end
            end
        end
    end
    return mapIDs[name]
end

--- Opens the map at the quest: the game's quest details where the client
--- has them (map and quest log in one window), else the map of the quest's
--- place – where Questie, if installed, marks the quest givers and goals.
local function OpenQuest(q, place)
    -- In combat the game's map must not be opened by an addon (its quest
    -- pins then fail).
    if InCombatLockdown() then return end
    if q.id and _G.QuestMapFrame_OpenToQuestDetails then
        if pcall(_G.QuestMapFrame_OpenToQuestDetails, q.id) then return end
    end
    local wm = _G.WorldMapFrame
    if not wm then return end
    if not wm:IsShown() then
        if _G.ToggleWorldMap then ToggleWorldMap() else ShowUIPanel(wm) end
    end
    local id = MapByName(place) or MapByName(GetRealZoneText and GetRealZoneText())
    if id and wm.SetMapID then wm:SetMapID(id) end
end

local function Line(i)
    local l = lines[i]
    if l then return l end
    l = CreateFrame("Button", nil, f)
    l:SetHeight(14)
    l.text = l:CreateFontString(nil, "OVERLAY")
    l.text:SetPoint("LEFT")
    l.text:SetPoint("RIGHT")
    l.text:SetJustifyH("LEFT")
    l.text:SetWordWrap(false)
    l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    l:SetScript("OnClick", function(self, button)
        local d = self.data
        if not d then return end
        if d.open then
            OpenQuest(d.open, d.place)
            return
        elseif d.group then
            M.db.folded["g:" .. d.group] = not M.db.folded["g:" .. d.group] or nil
        elseif d.quest then
            local q = d.quest
            if button == "RightButton" then
                -- Following the quest log: untrack it there as well.
                if not (M.db.follow and Unwatch(q.index, q.id)) and q.id then M.db.hidden[q.id] = true end
            elseif IsShiftKeyDown() and q.id and GetQuestLink then
                local link = GetQuestLink(q.id) or GetQuestLink(q.index)
                if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
                return
            elseif q.id then
                M.db.folded["q:" .. q.id] = not M.db.folded["q:" .. q.id] or nil
            end
        end
        M:Update(true)
    end)
    l:SetScript("OnEnter", function(self)
        if self.data and self.data.open then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.data.open.title, 1, 1, 1)
            GameTooltip:AddLine(L["Click: show on the map"], 0.6, 0.6, 0.6)
            GameTooltip:Show()
        elseif self.data and self.data.quest then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(self.data.quest.title, 1, 1, 1)
            GameTooltip:AddLine(L["Click: fold · Shift: link in chat · Right-click: hide"], 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end
    end)
    l:SetScript("OnLeave", GameTooltip_Hide)
    lines[i] = l
    return l
end

local function ItemButton(i)
    local b = buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", 1, -1)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints()
    b:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    buttons[i] = b
    return b
end

local function Build()
    if f then return end
    f = CreateFrame("Frame", "AllInOneQuestTracker", UIParent)
    f:SetFrameStrata("LOW")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetSize(defaults.width, 20)
    f.title = CreateFrame("Button", nil, f)
    f.title:SetPoint("TOPLEFT")
    f.title:SetPoint("TOPRIGHT")
    f.title:SetHeight(18)
    f.title.text = f.title:CreateFontString(nil, "OVERLAY")
    f.title.text:SetPoint("LEFT")
    f.title.text:SetJustifyH("LEFT")
    f.title:SetScript("OnClick", function(self)
        if Style.JustDragged(self) then return end
        M.db.collapsed = not M.db.collapsed
        M:Update(true)
    end)
    f.title:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L["Quest tracker"], 1, 1, 1)
        GameTooltip:AddLine(L["Click: fold all · Alt + drag: move"], 0.6, 0.6, 0.6)
        if pending then GameTooltip:AddLine(L["Updated after combat"], 1, 0.6, 0.2) end
        GameTooltip:Show()
    end)
    f.title:SetScript("OnLeave", GameTooltip_Hide)
    Style.AltDrag(f.title, f, SavePosition)
    M:Place()
end

local function DiffColor(level)
    if GetQuestDifficultyColor then
        local c = GetQuestDifficultyColor(level)
        if c then return c.r, c.g, c.b end
    end
    return 1, 0.82, 0
end

--- The rows to show: { kind, text, r, g, b, indent, data, item }
local function Rows(groups)
    local db = M.db
    local rows = {}
    for _, g in ipairs(groups) do
        local gFold = db.folded["g:" .. g.name]
        rows[#rows + 1] = { "group", g.name, 0.75, 0.75, 0.75, 0, { group = g.name } }
        if not gFold then
            for _, q in ipairs(g.quests) do
                local r, gg, b = DiffColor(q.level)
                local text = ("[%d%s] %s"):format(q.level, q.tag, q.title)
                rows[#rows + 1] = { "quest", text, r, gg, b, 8, { quest = q }, q.item }
                if not (q.id and db.folded["q:" .. q.id]) then
                    if q.done == 1 then
                        rows[#rows + 1] = { "obj", L["Quest Complete!"], 0.2, 1, 0.2, 20, { open = q, place = g.name } }
                    elseif q.done == -1 then
                        rows[#rows + 1] = { "obj", L["Quest failed"], 1, 0.2, 0.2, 20, { open = q, place = g.name } }
                    else
                        for _, o in ipairs(q.objectives) do
                            if not o[2] then
                                rows[#rows + 1] = { "obj", o[1], 0.9, 0.9, 0.9, 20, { open = q, place = g.name } }
                            elseif db.showDone then
                                rows[#rows + 1] = { "obj", o[1], 0.45, 0.45, 0.45, 20, { open = q, place = g.name } }
                            end
                        end
                    end
                end
            end
        end
    end
    return rows
end

local function ItemCount(id)
    return (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id)) or (GetItemCount and GetItemCount(id)) or 0
end

local function ItemIcon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)) or 134400
end

local function ItemCooldown(b)
    local get = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if not get or not b.itemID then return end
    local start, dur, on = get(b.itemID)
    ShowCooldown(b.cd, start, dur, on)
end

function M:Update(force)
    if not self.enabled then if f and not InCombatLockdown() then f:Hide() end return end
    Build()
    local db = self.db
    local groups, count = Collect()
    local font = Style.Font(db.font)
    f.title.text:SetFontObject(Style.Font(db.font + 1, "OUTLINE"))
    f.title.text:SetText(("|cffffd100?|r " .. L["Quests: %d/%d"]):format(count, MaxQuests()))
    local rows = db.collapsed and {} or Rows(groups)

    -- Same shape as before (only texts changed)? Then that's all, also in
    -- combat. Otherwise lay out again – not in combat (secure item buttons).
    local parts = {}
    for i, r in ipairs(rows) do parts[i] = r[1] .. (r[8] or "") end
    local key = table.concat(parts, ",") .. "|" .. db.width .. "|" .. db.font .. "|" .. db.height
    if InCombatLockdown() and key ~= layoutKey then
        pending = true
        -- Texts of lines that are still in the same place.
        for i, r in ipairs(rows) do
            local l = lines[i]
            if l and l:IsShown() and l.kind == r[1] then
                l.text:SetText(r[2]); l.text:SetTextColor(r[3], r[4], r[5])
            end
        end
        return
    end

    local rowH = db.font + 3
    local y = -20
    local maxY = -db.height
    local shown, used = 0, 0
    for i, r in ipairs(rows) do
        if y - rowH < maxY then break end
        local l = Line(i)
        l.kind, l.data = r[1], r[7]
        l.text:SetFontObject(r[1] == "group" and Style.Font(db.font + 1) or font)
        l.text:SetText(r[2])
        l.text:SetTextColor(r[3], r[4], r[5])
        if not InCombatLockdown() then
            l:SetHeight(rowH)
            local indent = r[6] + ((r[1] == "quest" and r[8]) and 22 or 0)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", f, "TOPLEFT", indent, y)
            l:SetPoint("RIGHT", f, "RIGHT")
            l:Show()
            if r[1] == "quest" and r[8] then
                used = used + 1
                local b = ItemButton(used)
                b.itemID = r[8]
                b:SetAttribute("type", "item")
                b:SetAttribute("item", "item:" .. r[8])
                b.icon:SetTexture(ItemIcon(r[8]))
                local n = ItemCount(r[8])
                b.count:SetText(n > 1 and n or "")
                b:SetSize(rowH + 4, rowH + 4)
                b:ClearAllPoints()
                b:SetPoint("RIGHT", l, "LEFT", -3, -2)
                ItemCooldown(b)
                b:Show()
            end
        end
        y = y - rowH
        shown = i
    end
    if not InCombatLockdown() then
        for i = shown + 1, #lines do lines[i]:Hide(); lines[i].data = nil end
        for i = used + 1, #buttons do buttons[i]:Hide(); buttons[i].itemID = nil end
        if shown < #rows then
            local l = Line(shown + 1)
            l.kind, l.data = "more", nil
            l.text:SetFontObject(font)
            l.text:SetText(L["… %d more"]:format(#rows - shown))
            l.text:SetTextColor(0.6, 0.6, 0.6)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", f, "TOPLEFT", 8, y)
            l:SetPoint("RIGHT", f, "RIGHT")
            l:Show()
            y = y - rowH
        end
        f:SetWidth(db.width)
        f:SetHeight(-y)
        f:Show()
        layoutKey = key
        pending = false
    end
end

-- ---------------------------------------------------------------------------
-- Blizzard's tracker
-- ---------------------------------------------------------------------------

local BLIZZ = { "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame" }
local hookedBlizz = {}
local hiddenParent

-- Blizzard's tracker is put into a hidden frame (out of combat): then no
-- Show() of the game brings it back. In combat, where that is not allowed,
-- it is only made invisible until combat ends.
local function Hidden()
    if not hiddenParent then
        hiddenParent = CreateFrame("Frame")
        hiddenParent:Hide()
    end
    return hiddenParent
end

local function Wanted() return M.enabled and M.db.hideBlizzard end

local function Apply(t)
    if Wanted() then
        if InCombatLockdown() then
            t:SetAlpha(0)
            pending = true
        else
            if not t.aioParent then t.aioParent = t:GetParent() or UIParent end
            if t:GetParent() ~= Hidden() then t:SetParent(hiddenParent) end
            t:SetAlpha(1)
        end
    else
        if InCombatLockdown() then pending = true return end
        if t.aioParent and t:GetParent() == hiddenParent then t:SetParent(t.aioParent) end
        t:SetAlpha(1)
    end
end

local function BlizzardTracker()
    for _, name in ipairs(BLIZZ) do
        local t = _G[name]
        if t then
            if not hookedBlizz[t] then
                hookedBlizz[t] = true
                t:HookScript("OnShow", function(self) if Wanted() then Apply(self) end end)
            end
            Apply(t)
        end
    end
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

local queued = false
local function Later()
    if queued then return end
    queued = true
    C_Timer.After(0.2, function() queued = false; M:Update() end)
end

function M:OnEnable()
    ScanBags()
    BlizzardTracker()
    self:Update(true)
end

function M:OnDisable()
    if f and not InCombatLockdown() then f:Hide() end
    BlizzardTracker()
end

function M:OnSettingChanged()
    BlizzardTracker()
    self:Place()
    layoutKey = nil
    self:Update(true)
end

M:On("QUEST_LOG_UPDATE", function() if not quiet then Later() end end)
M:On("QUEST_WATCH_LIST_CHANGED", Later)
M:On("QUEST_WATCH_UPDATE", Later)
M:On("UNIT_QUEST_LOG_CHANGED", function(unit) if unit == "player" then Later() end end)
M:On("ZONE_CHANGED_NEW_AREA", Later)
M:On("ZONE_CHANGED", Later)
M:On("BAG_UPDATE_DELAYED", function() ScanBags(); Later() end)
M:On("BAG_UPDATE_COOLDOWN", function() for _, b in ipairs(buttons) do if b:IsShown() then ItemCooldown(b) end end end)
M:On("PLAYER_ENTERING_WORLD", function()
    ScanBags(); BlizzardTracker(); Later()
    -- The game builds its tracker a little later on some clients.
    C_Timer.After(2, BlizzardTracker)
end)
M:On("ADDON_LOADED", function(name)
    if type(name) == "string" and (name:find("ObjectiveTracker", 1, true) or name:find("QuestWatch", 1, true)) then
        BlizzardTracker()
    end
end)
M:On("PLAYER_REGEN_ENABLED", function()
    if pending then BlizzardTracker(); layoutKey = nil; M:Update(true) end
end)

-- Questie's tracker can be switched on and off in Questie's options: look
-- again now and then, and after login once Questie has its settings.
C_Timer.After(5, function()
    if C_Timer.NewTicker then C_Timer.NewTicker(5, function() AIO:RecheckConflict("questtracker") end) end
    AIO:RecheckConflict("questtracker")
end)
