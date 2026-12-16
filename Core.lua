local addonName, HTF = ...

local DEFAULT_TITLE = "Hunter Tools Forever"
local READY_MESSAGE = "  Ready. Type /htf for settings."
local SLASH_KEY = "HUNTERTOOLSFOREVER"
local PRIMARY_SLASH = "/htf"
local BACKUP_SLASH = "/huntertools"
local MAX_SLASH_ALIASES = 10
-- WoW: Forever's Interface numbers start here; Classic Era's are 115xx.
local FOREVER_INTERFACE = 16000
HTF.available = false

function HTF.Report(message)
    DEFAULT_CHAT_FRAME:AddMessage("HTF: " .. tostring(message))
end

-- Combat data can be a secret value on Forever: code may store and pass it
-- on, but never compare, concatenate, or print it.
function HTF.IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

-- True on WoW: Forever. An unreadable number counts as Classic Era, whose
-- rules are the stricter ones.
function HTF.IsForever()
    local interface = select(4, GetBuildInfo())
    return type(interface) == "number" and interface >= FOREVER_INTERFACE
end

-- Reads TOC fields so the banner follows the packaged version; never gates operations.
local function Metadata(field)
    if type(C_AddOns) ~= "table" or type(C_AddOns.GetAddOnMetadata) ~= "function" then
        return nil
    end
    local value = C_AddOns.GetAddOnMetadata(addonName, field)
    if type(value) == "string" and value:find("%S") then
        return value
    end
end

-- Dyre's Toolkit 2.14.0's "Welcome messages at login". Without it, the banner shows.
local function WelcomeHidden()
    local toolkit = rawget(_G, "DyresToolkit")
    return type(toolkit) == "table" and type(toolkit.ShowWelcome) == "function"
        and toolkit.ShowWelcome() == false
end

-- The banner and the ready hint only; problems are reported by the caller.
local function ReportLoaded(available)
    if WelcomeHidden() then
        return
    end
    local banner = Metadata("Title") or DEFAULT_TITLE
    local version, author = Metadata("Version"), Metadata("Author")
    if version then
        banner = banner .. " " .. version
    end
    if author then
        banner = banner .. " by " .. author
    end
    HTF.Report(banner)
    if available then
        HTF.Report(READY_MESSAGE)
    end
end

-- Functions other runtime files must define. A mixed install of old and new
-- files otherwise fails silently, because the client hides Lua errors by default.
local REQUIRED_NAMESPACE = {"ParseCommand", "HandleCommand", "RenamePet", "ScanFood", "PickFood", "InitializeFeed",
    "ToggleFoodList", "HappyMessage", "EditMessages", "InitializeMacros", "InitializeOptions", "OpenSettings"}

local function CheckInstalledFiles()
    for _, name in ipairs(REQUIRED_NAMESPACE) do
        if type(HTF[name]) ~= "function" then
            return false, "AddOn files are from different versions (missing " .. name
                .. "). Reinstall every Hunter Tools Forever file, then restart the client."
        end
    end
    return true
end

local function CheckClass()
    local _, classFile = UnitClass("player")
    if classFile ~= "HUNTER" then
        return false, "Hunter Tools Forever is for Hunters, so it stays off on this character."
    end
    return true
end

-- Another AddOn can register the same slash command; the last one loaded wins.
-- Returns the other command key, or nil when /htf is ours alone.
local function FindSlashConflict()
    for key in pairs(SlashCmdList) do
        if key ~= SLASH_KEY then
            for index = 1, MAX_SLASH_ALIASES do
                local alias = _G["SLASH_" .. key .. index]
                if type(alias) == "string" and alias:lower() == PRIMARY_SLASH then
                    return key
                end
            end
        end
    end
end

-- Dyre's Toolkit places, drags, and sizes the feeding button. Without it, or
-- with an old one, feeding stays off and renaming still works.
local TOOLKIT_CONTRACT = 2
local TOOLKIT_FUNCTIONS = {"RegisterAddOn", "IsLocked", "CreateWidget", "RegisterSettingsCategory",
    "AddWidgetSettings", "OpenSettings"}
HTF.TOOLKIT_MISSING = "Pet feeding needs Dyre's Toolkit: install or update it from CurseForge."

local function FindToolkit()
    local toolkit = rawget(_G, "DyresToolkit")
    toolkit = type(toolkit) == "table" and type(toolkit.RequireContract) == "function"
        and toolkit.RequireContract(TOOLKIT_CONTRACT)
    if type(toolkit) ~= "table" then
        return nil
    end
    for _, name in ipairs(TOOLKIT_FUNCTIONS) do
        if type(toolkit[name]) ~= "function" then
            return nil
        end
    end
    return toolkit
end

-- Settings, saved or copied from a profile; anything damaged goes back to its
-- default.
function HTF.SanitizeDB(db)
    db = type(db) == "table" and db or {}
    db.petFood = type(db.petFood) == "table" and db.petFood or {}
    for itemID, itemLevel in pairs(db.petFood) do
        if type(itemID) ~= "number" or type(itemLevel) ~= "number" then
            db.petFood[itemID] = nil
        end
    end
    db.feed = type(db.feed) == "table" and db.feed or {}
    db.message = type(db.message) == "table" and db.message or {}
    local order, seen = {}, {}
    for _, itemID in ipairs(type(db.foodOrder) == "table" and db.foodOrder or {}) do
        if type(itemID) == "number" and not seen[itemID] then
            seen[itemID] = true
            order[#order + 1] = itemID
        end
    end
    db.foodOrder = order
    db.happyMessages = HTF.SanitizeMessages(db.happyMessages)
    -- The macro switches, and the macros the Toolkit keeps for us (name -> true).
    db.macros = type(db.macros) == "table" and db.macros or {}
    for _, macro in ipairs(HTF.MACROS) do
        db.macros[macro.key] = db.macros[macro.key] == true
    end
    db.ownedMacros = type(db.ownedMacros) == "table" and db.ownedMacros or {}
    db.feed.enabled = db.feed.enabled ~= false
    db.feed.onlyHungry = db.feed.onlyHungry == true
    db.feed.conserve = db.feed.conserve == true
    local warnAt, range = db.feed.warnAt, HTF.WARN_AT
    db.feed.warnAt = type(warnAt) == "number" and warnAt == warnAt
        and math.max(range.min, math.min(range.max, math.floor(warnAt + 0.5))) or range.default
    db.feed.hideGameIcon = db.feed.hideGameIcon == true
    db.feed.always = nil -- its opposite, in a test build
    return db
end

local function LoadDB()
    HunterToolsForeverDB = HTF.SanitizeDB(HunterToolsForeverDB)
    HTF.db = HunterToolsForeverDB
end

-- Dyre's Toolkit Profile (Toolkit 2.10.0): copy, export, and import these
-- settings with the other Dyre's AddOns'. Not in it: the pet food marks and
-- their order, which are about this character's pets and bags, and the macros
-- kept on this character.
HTF.PROFILE_CHARACTER_KEYS = {"petFood", "foodOrder", "ownedMacros"}

-- After a copy or import, out of combat: the new values are in HTF.db already.
local function ApplyProfile()
    if type(HTF.toolkit.ReapplyWidgets) == "function" then
        HTF.toolkit.ReapplyWidgets(addonName)
    end
    HTF.ApplyMacros()
    HTF.RefreshFeed()
end

-- Before the frames are built, so a part copied while HTF was not loaded counts.
local function RegisterProfilePart()
    if type(HTF.toolkit.RegisterProfilePart) == "function" then
        HTF.toolkit.RegisterProfilePart({addon = addonName, title = DEFAULT_TITLE,
            current = function() return HTF.db end, sanitize = HTF.SanitizeDB,
            characterKeys = HTF.PROFILE_CHARACTER_KEYS, refresh = ApplyProfile})
    end
end

local function StartFeeding()
    HTF.toolkit = FindToolkit()
    if not HTF.toolkit then
        HTF.Report(HTF.TOOLKIT_MISSING)
        return
    end
    RegisterProfilePart()
    HTF.InitializeFeed()
    HTF.InitializeMacros()
    HTF.InitializeOptions()
    HTF.toolkit.RegisterAddOn({addon = addonName, title = DEFAULT_TITLE, setLocked = HTF.RefreshFeed,
        openSettings = HTF.OpenSettings})
end

SLASH_HUNTERTOOLSFOREVER1 = PRIMARY_SLASH
SLASH_HUNTERTOOLSFOREVER2 = BACKUP_SLASH
SlashCmdList[SLASH_KEY] = function(message) HTF.HandleCommand(message) end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    local available, message = CheckInstalledFiles()
    if available then
        available, message = CheckClass()
    end
    LoadDB()
    HTF.available = available
    ReportLoaded(available)
    local conflict = FindSlashConflict()
    if conflict then
        HTF.Report("Another AddOn (" .. conflict .. ") also uses " .. PRIMARY_SLASH
            .. ". Use " .. BACKUP_SLASH .. " instead.")
    end
    if not available then
        HTF.Report(message)
        return
    end
    StartFeeding()
end)
