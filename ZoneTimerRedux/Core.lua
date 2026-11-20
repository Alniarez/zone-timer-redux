-- ZoneTimerRedux/Core.lua

ZoneTimerRedux = {}
ZoneTimerRedux.VERSION  = "1.0"
-- tally sort: "zone", "time", "gold", or nil for the default order
ZoneTimerRedux.sortMode      = "time"
ZoneTimerRedux.sortAscending = false
ZoneTimerRedux.DEBUG    = AlniDev and AlniDev.debug.ZoneTimerRedux or false

-- Runtime state (not persisted) -----------------------------------------------
ZoneTimerRedux.currentZone = nil
ZoneTimerRedux.enteredTime = nil
ZoneTimerRedux.isPaused    = false

-- Debug helper ----------------------------------------------------------------

local function DebugPrint(...)
    if not ZoneTimerRedux.DEBUG then return end
    print("|cff33ff99ZoneTimerRedux:|r", ...)
end

-- SavedVariable placeholder (file-load-time only) -----------------------------
-- SavedVariables are NOT loaded yet when addon files execute; WoW makes them
-- available only after ADDON_LOADED fires.  This placeholder lets UI.lua create
-- its frames without crashing.  The authoritative initialization happens in the
-- ADDON_LOADED handler below, once the real saved data is accessible.
ZoneTimerSettings                      = ZoneTimerSettings or {}
ZoneTimerSettings.times                = ZoneTimerSettings.times or {}
ZoneTimerSettings.announcedMilestones  = ZoneTimerSettings.announcedMilestones or {}
ZoneTimerSettings.width                = ZoneTimerSettings.width   or 220
ZoneTimerSettings.opacity              = ZoneTimerSettings.opacity or 1.0
ZoneTimerSettings.fontSize             = ZoneTimerSettings.fontSize or 12
if ZoneTimerSettings.trackGold         == nil then ZoneTimerSettings.trackGold         = true  end
if ZoneTimerSettings.showAlerts        == nil then ZoneTimerSettings.showAlerts        = true  end
if ZoneTimerSettings.tallySort         == nil then ZoneTimerSettings.tallySort         = "time" end
if ZoneTimerSettings.goldenTheme       == nil then ZoneTimerSettings.goldenTheme       = true  end
-- the window theme used to be the goldenTheme checkbox; carry it over once
if ZoneTimerSettings.theme == nil then
    ZoneTimerSettings.theme = ZoneTimerSettings.goldenTheme ~= false and "gold" or "standard"
end
if ZoneTimerSettings.showLabels        == nil then ZoneTimerSettings.showLabels        = true  end
if ZoneTimerSettings.globalDataAdopted == nil then ZoneTimerSettings.globalDataAdopted = false end
if ZoneTimerSettings.windowVisible     == nil then ZoneTimerSettings.windowVisible     = true  end
if ZoneTimerSettings.mainPanelCharView == nil then ZoneTimerSettings.mainPanelCharView = false end

ZoneTimerRedux.charView = true  -- tally shows per-character data by default

ZoneGoldDB            = ZoneGoldDB or {}
ZoneTimerCharDB                      = ZoneTimerCharDB or {}
ZoneTimerCharDB.times                = ZoneTimerCharDB.times or {}
ZoneTimerCharDB.gold                 = ZoneTimerCharDB.gold  or {}
ZoneTimerCharDB.announcedMilestones  = ZoneTimerCharDB.announcedMilestones or {}

-- ADDON_LOADED: authoritative init on the real SavedVariables ------------------
-- After this event ZoneTimerSettings is the real saved table (WoW replaced the
-- placeholder above with data loaded from disk).  Re-applying defaults here
-- fills in any keys added in newer addon versions for users with older save files.
local _coreInitFrame = CreateFrame("Frame")
_coreInitFrame:RegisterEvent("ADDON_LOADED")
_coreInitFrame:SetScript("OnEvent", function(self, event, addonName)
    if addonName ~= "ZoneTimerRedux" then return end
    self:UnregisterAllEvents()

    ZoneTimerSettings.times                = ZoneTimerSettings.times or {}
    ZoneTimerSettings.announcedMilestones  = ZoneTimerSettings.announcedMilestones or {}
    ZoneTimerSettings.width                = ZoneTimerSettings.width   or 220
    ZoneTimerSettings.opacity              = ZoneTimerSettings.opacity or 1.0
    ZoneTimerSettings.fontSize             = ZoneTimerSettings.fontSize or 12
    if ZoneTimerSettings.trackGold         == nil then ZoneTimerSettings.trackGold         = true  end
    if ZoneTimerSettings.showAlerts        == nil then ZoneTimerSettings.showAlerts        = true  end
    if ZoneTimerSettings.tallySort         == nil then ZoneTimerSettings.tallySort         = "time" end
    if ZoneTimerSettings.goldenTheme       == nil then ZoneTimerSettings.goldenTheme       = true  end
    if ZoneTimerSettings.theme == nil then
        ZoneTimerSettings.theme = ZoneTimerSettings.goldenTheme ~= false and "gold" or "standard"
    end
    if ZoneTimerSettings.showLabels        == nil then ZoneTimerSettings.showLabels        = true  end
    if ZoneTimerSettings.globalDataAdopted == nil then ZoneTimerSettings.globalDataAdopted = false end
    if ZoneTimerSettings.windowVisible     == nil then ZoneTimerSettings.windowVisible     = true  end
    if ZoneTimerSettings.mainPanelCharView == nil then ZoneTimerSettings.mainPanelCharView = false end

    -- "none" saves the unsorted state; tallySort itself defaults to "time"
    ZoneTimerRedux.sortMode      = ZoneTimerSettings.tallySort ~= "none" and ZoneTimerSettings.tallySort or nil
    ZoneTimerRedux.sortAscending = ZoneTimerSettings.tallySortAscending == true

    ZoneGoldDB                           = ZoneGoldDB or {}
    ZoneTimerCharDB                      = ZoneTimerCharDB or {}
    ZoneTimerCharDB.times                = ZoneTimerCharDB.times or {}
    ZoneTimerCharDB.gold                 = ZoneTimerCharDB.gold  or {}
    ZoneTimerCharDB.announcedMilestones  = ZoneTimerCharDB.announcedMilestones or {}
end)

-- Formatting -------------------------------------------------------------------

function ZoneTimerRedux:FormatTime(seconds)
    seconds = tonumber(seconds) or 0
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if h > 0 then return string.format("%dh %dm %ds", h, m, s) end
    if m > 0 then return string.format("%dm %ds", m, s) end
    return string.format("%ds", s)
end

function ZoneTimerRedux:ColorTime(text)
    local h, m, s = text:match("(%d+)h (%d+)m (%d+)s")
    if h then
        return string.format("|cffffd200%sh|r |cffc7c7cf%sm|r |cff9d9d9d%ss|r", h, m, s)
    end
    local m2, s2 = text:match("(%d+)m (%d+)s")
    if m2 then
        return string.format("|cffc7c7cf%sm|r |cff9d9d9d%ss|r", m2, s2)
    end
    return text
end

function ZoneTimerRedux:FormatGold(copper)
    copper = tonumber(copper) or 0
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    return string.format("%dg %ds %dc", g, s, c)
end

function ZoneTimerRedux:ColorGold(text)
    local g, s, c = text:match("(%d+)g (%d+)s (%d+)c")
    if not g then return text end
    return string.format("|cffFFD700%sg|r |cffffffff%ss|r |cffff7f00%sc|r", g, s, c)
end

-- Data accessors ---------------------------------------------------------------

function ZoneTimerRedux:GetActiveTimes()
    return self.charView and ZoneTimerCharDB.times or ZoneTimerSettings.times
end

function ZoneTimerRedux:GetActiveGoldDB()
    return self.charView and ZoneTimerCharDB.gold or ZoneGoldDB
end

function ZoneTimerRedux:GetZoneGold(zone)
    if ZoneTimerSettings.mainPanelCharView then
        return ZoneTimerCharDB.gold[zone] or 0
    end
    return ZoneGoldDB[zone] or 0
end

function ZoneTimerRedux:GetCurrentTime()
    if not self.currentZone then return 0 end
    local times = ZoneTimerSettings.mainPanelCharView and ZoneTimerCharDB.times or ZoneTimerSettings.times
    local saved = times[self.currentZone] or 0
    if self.isPaused or not self.enteredTime then return saved end
    return saved + (time() - self.enteredTime)
end

function ZoneTimerRedux:GetSortedZones()
    local times  = self:GetActiveTimes()
    local goldDB = self:GetActiveGoldDB()
    local list   = {}
    local liveElapsed = (self.currentZone and not self.isPaused and self.enteredTime)
        and (time() - self.enteredTime) or nil
    local sawCurrentZone = false

    for zone, t in pairs(times) do
        if liveElapsed and zone == self.currentZone then
            t = t + liveElapsed
            sawCurrentZone = true
        end
        table.insert(list, { zone = zone, time = t, gold = goldDB[zone] or 0 })
    end

    -- currentZone may have no saved time yet (freshly entered zone), so it
    -- wouldn't otherwise appear in the list until the timer is saved.
    if liveElapsed and not sawCurrentZone then
        table.insert(list, { zone = self.currentZone, time = liveElapsed, gold = goldDB[self.currentZone] or 0 })
    end

    local key, ascending = self.sortMode, self.sortAscending
    table.sort(list, function(a, b)
        -- default order: most time first
        if key == nil then return a.time > b.time end
        local x, y = a[key], b[key]
        if key == "zone" then x, y = x:lower(), y:lower() end
        if x == y then return a.zone < b.zone end
        if ascending then return x < y end
        return x > y
    end)
    return list
end


-- forward declaration - defined in the Milestones section below
local ActiveMilestones

-- Zone lifecycle ---------------------------------------------------------------

function ZoneTimerRedux:SaveCurrentZone()
    if self.currentZone and self.enteredTime and not self.isPaused then
        local elapsed = time() - self.enteredTime
        ZoneTimerSettings.times[self.currentZone] =
            (ZoneTimerSettings.times[self.currentZone] or 0) + elapsed
        ZoneTimerCharDB.times[self.currentZone] =
            (ZoneTimerCharDB.times[self.currentZone] or 0) + elapsed
        DebugPrint(string.format("Saved %q: +%ds (total %ds, char %ds)",
            self.currentZone, elapsed,
            ZoneTimerSettings.times[self.currentZone],
            ZoneTimerCharDB.times[self.currentZone]))
    end
end

function ZoneTimerRedux:EnterZone(zone)
    if not zone or zone == "" then return end
    self:SaveCurrentZone()
    self.currentZone = zone
    self.enteredTime = self.isPaused and nil or time()
    DebugPrint(string.format("Entered zone: %q (paused: %s)", tostring(zone), tostring(self.isPaused)))

    local ann = ActiveMilestones()
    local times = ZoneTimerSettings.mainPanelCharView and ZoneTimerCharDB.times or ZoneTimerSettings.times
    local isNew = not (times[zone] and times[zone] > 0)
               and not (ann[zone] and ann[zone]["discovered"])
    if isNew and ZoneTimerSettings.showAlerts then
        ann[zone] = ann[zone] or {}
        ann[zone]["discovered"] = true
        DebugPrint(string.format("New zone discovered: %q", zone))
        if ZoneTimerRedux_ShowDiscoveredAlert then
            ZoneTimerRedux_ShowDiscoveredAlert(zone)
        end
    end
end

function ZoneTimerRedux:Pause()
    self:SaveCurrentZone()
    self.isPaused    = true
    self.enteredTime = nil
    DebugPrint("Timer paused.")
end

function ZoneTimerRedux:Resume()
    -- a running timer keeps its start, or the time since the last save is lost
    if not self.isPaused then return end
    self.isPaused    = false
    self.enteredTime = time()
    DebugPrint("Timer resumed.")
end

-- Resets ----------------------------------------------------------------------
-- Account and character data both, so the reset shows in either view. Other
-- characters keep theirs: their data is only loaded on that character.

-- the live session restarts too, so time before the reset is not added back
local function RestartSession()
    if ZoneTimerRedux.enteredTime then ZoneTimerRedux.enteredTime = time() end
end

-- Clears a zone's time and its time milestones. Gold and "discovered" stay.
function ZoneTimerRedux:ResetZone(zone)
    if not zone then return end
    for _, db in ipairs({ ZoneTimerSettings, ZoneTimerCharDB }) do
        db.times[zone] = nil
        local ann = db.announcedMilestones[zone]
        if ann then
            for key in pairs(ann) do
                if type(key) == "number" then ann[key] = nil end
            end
        end
    end
    if zone == self.currentZone then RestartSession() end
    DebugPrint(string.format("Reset %q.", zone))
end

-- Clears every zone's time, gold and milestones. Gold goes too: with its
-- milestones cleared, every gold milestone would announce again at once.
function ZoneTimerRedux:ResetAll()
    ZoneTimerSettings.times               = {}
    ZoneTimerSettings.announcedMilestones = {}
    ZoneGoldDB                            = {}
    ZoneTimerCharDB.times                 = {}
    ZoneTimerCharDB.gold                  = {}
    ZoneTimerCharDB.announcedMilestones   = {}
    RestartSession()
    DebugPrint("Reset all zones.")
end

-- Milestones -------------------------------------------------------------------

ActiveMilestones = function()
    return ZoneTimerSettings.mainPanelCharView
        and ZoneTimerCharDB.announcedMilestones
        or  ZoneTimerSettings.announcedMilestones
end

-- 30m, 1h, 2h, 3h, 5h, then every 10h up to 200h
do
    local m = { 30, 60, 120, 180, 300 }
    for i = 1, 20 do table.insert(m, i * 600) end
    ZoneTimerRedux.MILESTONES = m
end

function ZoneTimerRedux:CheckMilestones(zone, totalSeconds)
    if not zone then return end
    local ann = ActiveMilestones()
    ann[zone] = ann[zone] or {}
    local minutes = math.floor(totalSeconds / 60)
    for _, m in ipairs(self.MILESTONES) do
        if minutes >= m and not ann[zone][m] then
            ann[zone][m] = true
            DebugPrint(string.format("Milestone %dm reached in %q (alerts: %s)", m, zone, tostring(ZoneTimerSettings.showAlerts)))
            if ZoneTimerSettings.showAlerts then
                ZoneTimerRedux_ShowMilestoneAlert(zone, m)
            end
        end
    end
end

-- Forever's gold is much lower: 1g, 5g, 10g, 25g, 50g, then every 100g. Retail: every 1,000g.
local IS_FOREVER = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
local FOREVER_GOLD_MILESTONES = { 1, 5, 10, 25, 50 }

---The gold milestones up to `gold`, each with the key it's saved under.
---@param gold number
---@return table
local function GoldMilestones(gold)
    local list = {}
    if IS_FOREVER then
        for _, amount in ipairs(FOREVER_GOLD_MILESTONES) do
            if amount <= gold then
                table.insert(list, { amount = amount, key = "gold" .. amount })
            end
        end
        for amount = 100, gold, 100 do
            table.insert(list, { amount = amount, key = "gold" .. amount })
        end
    else
        for k = 1, math.floor(gold / 1000) do
            table.insert(list, { amount = k * 1000, key = "g" .. k })
        end
    end
    return list
end

function ZoneTimerRedux:CheckGoldMilestones(zone, totalCopper)
    if not zone then return end
    local ann = ActiveMilestones()
    ann[zone] = ann[zone] or {}
    for _, m in ipairs(GoldMilestones(math.floor(totalCopper / 10000))) do
        if not ann[zone][m.key] then
            ann[zone][m.key] = true
            DebugPrint(string.format("Gold milestone %dg reached in %q (alerts: %s)", m.amount, zone, tostring(ZoneTimerSettings.showAlerts)))
            if ZoneTimerSettings.showAlerts then
                ZoneTimerRedux_ShowGoldMilestoneAlert(zone, m.amount)
            end
        end
    end
end

function ZoneTimerRedux:AdoptGlobalData()
    if ZoneTimerSettings.globalDataAdopted then return end
    for zone, globalTime in pairs(ZoneTimerSettings.times) do
        ZoneTimerCharDB.times[zone] = globalTime
    end
    for zone, globalGold in pairs(ZoneGoldDB) do
        ZoneTimerCharDB.gold[zone] = globalGold
    end
    ZoneTimerSettings.globalDataAdopted = true
    DebugPrint("Global data adopted.")
end

-- Gold tracking ----------------------------------------------------------------

local goldFrame = CreateFrame("Frame")
goldFrame:RegisterEvent("CHAT_MSG_MONEY")
goldFrame:SetScript("OnEvent", function(_, _, message)
    local zone = GetRealZoneText()
    if not zone then return end

    local locale    = GetLocale()
    local goldPat   = locale == "ptBR" and "(%d+)[^%d]*[Oo]uro"  or "(%d+)[^%d]*[Gg]old"
    local silverPat = locale == "ptBR" and "(%d+)[^%d]*[Pp]rata" or "(%d+)[^%d]*[Ss]ilver"
    local copperPat = locale == "ptBR" and "(%d+)[^%d]*[Cc]obre" or "(%d+)[^%d]*[Cc]opper"

    local g = tonumber(string.match(message, goldPat))   or 0
    local s = tonumber(string.match(message, silverPat)) or 0
    local c = tonumber(string.match(message, copperPat)) or 0

    local earned = g * 10000 + s * 100 + c
    ZoneGoldDB[zone]          = (ZoneGoldDB[zone] or 0) + earned
    ZoneTimerCharDB.gold[zone] = (ZoneTimerCharDB.gold[zone] or 0) + earned
    DebugPrint(string.format("Gold in %q: +%dc (total %dc, char %dc)",
        zone, earned, ZoneGoldDB[zone], ZoneTimerCharDB.gold[zone]))
end)
