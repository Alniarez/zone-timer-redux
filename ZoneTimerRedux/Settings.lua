-- ZoneTimerRedux/Settings.lua
-- Settings page, drawn on its own frame (canvas): addon options on Blizzard's settings rows get its Discord
-- settings blocked

if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end

local ZTR = ZoneTimerRedux
local S   -- ZoneTimerSettings, once the saved variables are loaded

-- Only the themes that suit every frame here: the timer window and the
-- toasts have no title bar or close button, so the window-only Basic
-- and Panel are left out (GetThemes("toast")).
local THEME_DESCRIPTIONS = {
    gold     = "A gold dialog border with a title banner.",
    modern   = "The Game Menu's border and header.",
    standard = "A grey dialog border with a title banner.",
    tooltip  = "A tooltip's thin border.",
}

local function GetThemeOptions()
    local list = {}
    for _, name in ipairs(AlnUI:GetThemes("toast")) do
        table.insert(list, { value = name, label = name:sub(1, 1):upper() .. name:sub(2), tooltip = THEME_DESCRIPTIONS[name] })
    end
    return list
end

-- Delay all registration until PLAYER_LOGIN.
-- By that point SavedVariables are guaranteed loaded, the Settings UI is fully
-- initialised, and addon compartment frames are available.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    S = ZoneTimerSettings

    local page = AlnUI:CreateSettingsPage({ name = "Zone Timer Redux" })

    -- Timer Window -------------------------------------------------------------
    -- Visibility, layout, and visual style of the main timer frame.

    page:AddHeader("Timer Window")

    page:AddCheckbox({
        label   = "Show timer window",
        tooltip = "Show or hide the main timer window. You can also toggle it with /zt.",
        get     = function() return S.windowVisible ~= false end,
        set     = function(value)
            S.windowVisible = value
            if ZoneTimerRedux.SetWindowVisible then
                ZoneTimerRedux.SetWindowVisible(value)
            end
        end,
    })

    page:AddDropdown({
        label   = "Window theme",
        tooltip = "The border style of every Zone Timer Redux window and of the milestone toasts.",
        options = GetThemeOptions,
        get     = function() return S.theme or "gold" end,
        set     = function(value)
            S.theme = value
            if ZoneTimerRedux.ApplyWindowTheme then ZoneTimerRedux.ApplyWindowTheme() end
        end,
    })

    page:AddSlider({
        label   = "Font size",
        tooltip = "Font size for text in the main timer window.",
        min = 8, max = 24, step = 1,
        get     = function() return S.fontSize end,
        set     = function(value)
            S.fontSize = value
            if ZoneTimerRedux.SetFontSize then ZoneTimerRedux.SetFontSize(value) end
        end,
    })

    page:AddCheckbox({
        label   = "Show labels",
        tooltip = "Show 'Time' and 'Gold' labels next to the values. When off, values are centered.",
        get     = function() return S.showLabels ~= false end,
        set     = function(value)
            S.showLabels = value
            if ZoneTimerRedux.SetShowLabels then ZoneTimerRedux.SetShowLabels(value) end
        end,
    })

    page:AddCheckbox({
        label   = "Show character data",
        tooltip = "Show per-character time and gold on the main timer window instead of account-wide totals.",
        get     = function() return S.mainPanelCharView == true end,
        set     = function(value) S.mainPanelCharView = value end,
    })

    page:AddSlider({
        label   = "Window width",
        tooltip = "Width of the main timer window in pixels.",
        min = 100, max = 400, step = 10,
        get     = function() return S.width end,
        set     = function(value)
            S.width = value
            if ZoneTimerRedux.LayoutMainFrame then ZoneTimerRedux.LayoutMainFrame() end
        end,
    })

    page:AddSlider({
        label   = "Window opacity",
        tooltip = "Opacity of the main timer window.",
        min = 0.1, max = 1.0, step = 0.1,
        format  = function(v) return string.format("%.1f", v) end,
        get     = function() return S.opacity end,
        set     = function(value)
            S.opacity = value
            ZoneTimerRedux.mainFrame:SetAlpha(value)
        end,
    })

    -- Tracking -----------------------------------------------------------------
    -- What data to collect and how to display it.

    page:AddHeader("Tracking")

    page:AddCheckbox({
        label   = "Track gold",
        tooltip = "Track gold earned per zone and display it on the timer.",
        get     = function() return S.trackGold ~= false end,
        set     = function(value)
            S.trackGold = value
            if ZoneTimerRedux.SetGoldTracking then ZoneTimerRedux.SetGoldTracking(value) end
        end,
    })

    page:AddCheckbox({
        label   = "Milestone alerts",
        tooltip = "Show a toast notification when you reach a time or gold milestone in a zone.",
        get     = function() return S.showAlerts ~= false end,
        set     = function(value) S.showAlerts = value end,
    })

    page:AddCheckbox({
        label   = "Sort tally by gold",
        tooltip = "Sort the tally window by gold earned instead of time spent.",
        get     = function() return S.tallySort == "gold" end,
        set     = function(value)
            -- the checkbox means "most gold first", or "most time first" when off
            S.tallySort          = value and "gold" or "time"
            S.tallySortAscending = false
            ZTR.sortMode      = S.tallySort
            ZTR.sortAscending = false
            if ZoneTimerRedux.SyncTallySort then ZoneTimerRedux.SyncTallySort() end
        end,
    })

    -- Data ---------------------------------------------------------------------
    -- Reset tools for recorded zone data.

    page:AddHeader("Data")

    page:AddButton({
        label   = "Reset current zone",
        text    = "Reset",
        tooltip = "Clears the recorded time for the zone you are currently in, for the account and this character.",
        onClick = function()
            if ZoneTimerRedux.ResetCurrentZone then ZoneTimerRedux.ResetCurrentZone() end
        end,
    })

    page:AddButton({
        label   = "Reset all zones",
        text    = "Reset All",
        tooltip = "Clears all recorded zone times, gold and milestones, for the account and this character.",
        onClick = function()
            ZoneTimerRedux:ResetAll()
        end,
    })

    page:AddButton({
        label   = "Adopt global data as character data",
        text    = "Adopt",
        tooltip = "Replaces this character's zone time and gold history with the account-wide data. "
            .. "Use this if you were tracking time before per-character tracking was added and want "
            .. "that history to count as this character's own. "
            .. "This overwrites any existing character data and cannot be undone. "
            .. "The button is permanently disabled after use.",
        enabled = function() return not S.globalDataAdopted end,
        onClick = function()
            if S.globalDataAdopted then return end
            ZoneTimerRedux:AdoptGlobalData()
            page:Refresh()
            print("|cff33ff99ZoneTimerRedux:|r Global data adopted into this character.")
        end,
    })

    page:AddButton({
        label   = "Migrate data from the original ZoneTimer addon",
        text    = "How to",
        tooltip = "If you have history saved in the original ZoneTimer addon, click for step-by-step instructions on how to bring it into ZoneTimer Redux.",
        onClick = function()
            if ZoneTimerRedux.ShowMigrationHelp then ZoneTimerRedux.ShowMigrationHelp() end
        end,
    })

    local category = page:Register()

    -- Re-apply all saved visual settings to the frames.  UI.lua built the frames
    -- at file-load time using placeholder defaults (SavedVariables weren't loaded
    -- yet); by PLAYER_LOGIN the real saved values are in ZoneTimerSettings.
    if ZoneTimerRedux.LayoutMainFrame  then ZoneTimerRedux.LayoutMainFrame()  end
    if ZoneTimerRedux.ApplyWindowTheme then ZoneTimerRedux.ApplyWindowTheme() end
    if ZoneTimerRedux.mainFrame then
        ZoneTimerRedux.mainFrame:SetAlpha(ZoneTimerSettings.opacity)
        if ZoneTimerSettings.windowVisible ~= false then
            ZoneTimerRedux.mainFrame:Show()
        else
            ZoneTimerRedux.mainFrame:Hide()
        end
    end

    -- AddOn Compartment --------------------------------------------------------

    if AddonCompartmentFrame then
        AddonCompartmentFrame:RegisterAddon({
            text                = "Zone Timer Redux",
            icon                = "Interface\\Icons\\inv_misc_pocketwatch_01",
            registerForAnyClick = true,
            func                = function()
                if GetMouseButtonClicked() == "RightButton" then
                    Settings.OpenToCategory(category:GetID())
                elseif ZoneTimerRedux.mainFrame then
                    ZoneTimerRedux.SetWindowVisible(not ZoneTimerRedux.mainFrame:IsShown())
                end
            end,
            funcOnEnter = function(button)
                GameTooltip:SetOwner(button, "ANCHOR_LEFT")
                GameTooltip:AddLine("Zone Timer Redux", 1, 0.82, 0)
                GameTooltip:AddLine("Left-click: toggle main window", 1, 1, 1)
                GameTooltip:AddLine("Right-click: open settings", 1, 1, 1)
                GameTooltip:Show()
            end,
            funcOnLeave = function() GameTooltip:Hide() end,
        })
    end
end)
