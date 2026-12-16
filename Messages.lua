local _, HTF = ...

-- What the feeding button says when "Conserve food" keeps it from feeding a
-- Happy pet: one line at random from the player's own list (Dyre, 2026-12-16:
-- "let the user enter their own message; we randomly pick between them").
-- The list starts as the ones below; an empty one goes back to them. %p is
-- the pet's name.

HTF.DEFAULT_HAPPY_MESSAGES = {
    "Hunter Tools Forever: %p isn't hungry right now",
    "Hunter Tools Forever: Conserving food because %p is happy",
    "%p says \"Stop trying to make me fat!\"",
}
local MAX_MESSAGES, MAX_LETTERS = 20, 120
local WIDTH, HEIGHT = 520, 260
local window

-- The text's lines, trimmed, without empty ones; nil when none is left.
local function Lines(text)
    local lines = {}
    for line in text:gmatch("[^\r\n]+") do
        line = line:match("^%s*(.-)%s*$")
        if line ~= "" and #lines < MAX_MESSAGES then
            lines[#lines + 1] = line
        end
    end
    return #lines > 0 and lines or nil
end

-- A saved list, repaired: nil stands for the defaults.
function HTF.SanitizeMessages(saved)
    local texts = {}
    for _, text in ipairs(type(saved) == "table" and saved or {}) do
        texts[#texts + 1] = type(text) == "string" and text or nil
    end
    return Lines(table.concat(texts, "\n"))
end

local function Messages()
    return HTF.db.happyMessages or HTF.DEFAULT_HAPPY_MESSAGES
end

local function PetName()
    local name = UnitName("pet")
    if HTF.IsSecret(name) or type(name) ~= "string" or name == "" then
        return "your pet"
    end
    return name
end

function HTF.HappyMessage()
    local messages = Messages()
    -- A function, so a name is never read as a pattern.
    return (messages[math.random(#messages)]:gsub("%%[pP]", PetName))
end

local function Save()
    local lines = Lines(window.edit:GetText())
    -- The defaults unchanged are not a list of the player's own.
    if lines and table.concat(lines, "\n") == table.concat(HTF.DEFAULT_HAPPY_MESSAGES, "\n") then
        lines = nil
    end
    HTF.db.happyMessages = lines
    window:Hide()
end

local function Button(text, width, ...)
    local button = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetPoint(...)
    button:SetText(text)
    return button
end

local function CreateWindow()
    window = CreateFrame("Frame", "HunterToolsForeverMessages", UIParent, "BackdropTemplate")
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = {left = 3, right = 3, top = 3, bottom = 3}})
    window:SetBackdropColor(0.08, 0.06, 0.03)
    window:SetBackdropBorderColor(1, 0.82, 0)
    window:EnableMouse(true)
    local title = window:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", 14, -14)
    title:SetText("Happy pet messages")
    local help = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", 14, -34)
    help:SetText("One message on each line. The feeding button picks one at random. %p is your pet's name.")
    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -58)
    scroll:SetPoint("BOTTOMRIGHT", -36, 48)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(WIDTH - 56)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(MAX_MESSAGES * MAX_LETTERS)
    edit:SetScript("OnEscapePressed", function() window:Hide() end)
    scroll:SetScrollChild(edit)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function() edit:SetFocus() end)
    window.edit = edit
    window.save = Button("Save", 90, "BOTTOMRIGHT", -14, 14)
    window.save:SetScript("OnClick", Save)
    window.cancel = Button("Cancel", 90, "BOTTOMRIGHT", -110, 14)
    window.cancel:SetScript("OnClick", function() window:Hide() end)
    window.defaults = Button("Use the defaults", 130, "BOTTOMLEFT", 14, 14)
    window.defaults:SetScript("OnClick", function()
        edit:SetText(table.concat(HTF.DEFAULT_HAPPY_MESSAGES, "\n"))
    end)
    table.insert(UISpecialFrames, "HunterToolsForeverMessages")
end

function HTF.EditMessages()
    if not window then
        CreateWindow()
    end
    window.edit:SetText(table.concat(Messages(), "\n"))
    window:Show()
    window.edit:SetFocus()
end
