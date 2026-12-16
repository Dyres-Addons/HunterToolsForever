local _, HTF = ...

-- The food list (right-click on the feeding button, or /htf food): every food
-- in your bags that the pet you have out can eat, how many you carry, and the
-- happiness one feeding gives. A click on a food feeds it now; the checkbox
-- marks it as pet food (Food.lua). Dragging a food onto another place in the
-- list changes the order, which is the order they are used in; the one the
-- feeding button uses next is gold. A marked food you ran out of stays in the
-- list, so its mark can be removed.
--
-- The rows are secure buttons, so the list opens only out of combat and
-- closes when combat starts.

local WIDTH, ROW_HEIGHT, ICON, TOP, BOTTOM = 330, 26, 22, 78, 42
local LINE_HEIGHT = 3
local GAIN_RIGHT, CHECK_RIGHT = -84, -24
local TICKS = 10 -- of one feeding: HTF.FoodGain is the gain of one tick
local IN_COMBAT = "You can open the food list after combat."
local NO_PET = "Call your pet to see its food."
local NOTHING = "You carry no food your pet eats."
local rows, listed = {}, {}
local window, ghost, dropLine, dragged

local function Label(parent, font, text, ...)
    local label = parent:CreateFontString(nil, "ARTWORK", font)
    label:SetPoint(...)
    label:SetText(text)
    return label
end

-- The gap between rows nearest the mouse, as in Dyre's Quest Targeting's
-- target box: 0 anywhere above the first row to #listed anywhere below the
-- last, also past the window's top and bottom (Dyre, 2026-12-16: "users are
-- going to drag higher and lower than the list"). nil beside the window: a
-- drop there cancels.
local function DropGap()
    local x, y = GetCursorPosition()
    local scale = window:GetEffectiveScale()
    x, y = x / scale, y / scale
    if x < window:GetLeft() or x > window:GetRight() then
        return nil
    end
    local gap = math.floor((window:GetTop() - TOP - y) / ROW_HEIGHT + 0.5)
    return math.max(0, math.min(#listed, gap))
end

-- A gold line where the food would drop.
local function PlaceDropLine()
    local gap = DropGap()
    dropLine:SetShown(gap ~= nil)
    if gap then
        dropLine:ClearAllPoints()
        dropLine:SetPoint("TOPLEFT", window, "TOPLEFT", 8, -TOP - gap * ROW_HEIGHT + LINE_HEIGHT / 2)
    end
end

-- A picture of the food that follows the mouse: the game moves it. It shows
-- only while a food is dragged, so its OnUpdate (the line) runs only then.
local function StartDrag(index)
    if InCombatLockdown() or not listed[index] then
        return
    end
    if not ghost then
        ghost = CreateFrame("Frame", nil, UIParent)
        ghost:SetSize(ICON * 1.5, ICON * 1.5)
        ghost:SetFrameStrata("TOOLTIP")
        ghost:SetMovable(true)
        ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
        ghost.icon:SetAllPoints()
        ghost:SetScript("OnUpdate", PlaceDropLine)
        -- Its own frame over the rows, which would cover a line of the window's.
        dropLine = CreateFrame("Frame", nil, window)
        dropLine:SetFrameLevel(window:GetFrameLevel() + 20)
        dropLine:SetSize(WIDTH - 16, LINE_HEIGHT)
        local gold = dropLine:CreateTexture(nil, "OVERLAY")
        gold:SetAllPoints()
        gold:SetColorTexture(1, 0.82, 0)
    end
    dragged = index
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    ghost.icon:SetTexture(listed[index].icon)
    ghost:ClearAllPoints()
    ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    ghost:Show()
    ghost:StartMoving()
    PlaceDropLine()
    rows[index]:SetAlpha(0.4)
end

local function EndDrag()
    if not dragged then
        return nil
    end
    local from = dragged
    dragged = nil
    ghost:StopMovingOrSizing()
    ghost:Hide()
    dropLine:Hide()
    rows[from]:SetAlpha(1)
    return from
end

local function Drop()
    local from = EndDrag()
    local gap = from and DropGap()
    if gap and not InCombatLockdown() then
        -- The gaps count the dragged row too; one beside it changes nothing.
        HTF.MoveFood(listed, from, gap < from and gap + 1 or gap)
        HTF.RefreshFeed()
    end
end

local function CreateRow(index)
    local row = CreateFrame("Button", nil, window, "SecureActionButtonTemplate")
    row:SetSize(WIDTH - 60, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 12, -TOP - (index - 1) * ROW_HEIGHT)
    row:RegisterForClicks("AnyUp", "AnyDown")
    row:SetAttribute("useOnKeyDown", false)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function() StartDrag(index) end)
    row:SetScript("OnDragStop", Drop)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("LEFT")
    row.name = Label(row, "GameFontHighlight", "", "LEFT", ICON + 6, 0)
    row.name:SetWidth(170)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.gain = Label(window, "GameFontHighlight", "", "RIGHT", window, "TOPRIGHT", GAIN_RIGHT,
        -TOP - (index - 0.5) * ROW_HEIGHT)
    row.check = CreateFrame("CheckButton", nil, window, "UICheckButtonTemplate")
    row.check:SetSize(24, 24)
    row.check:SetPoint("RIGHT", window, "TOPRIGHT", CHECK_RIGHT, -TOP - (index - 0.5) * ROW_HEIGHT)
    row.check:SetScript("OnClick", function(self)
        HTF.SetPetFood(row.food.itemID, row.food.itemLevel, self:GetChecked() == true)
        HTF.RefreshFeed()
    end)
    rows[index] = row
    return row
end

local function FillRow(row, food, eating)
    row.food = food
    HTF.AimFeed(row, food.slot and not eating and food or nil)
    row.icon:SetTexture(food.icon)
    row.icon:SetDesaturated(food.count == 0)
    row.name:SetText(food.name .. " (" .. food.count .. ")")
    local picked = HTF.FeedState().food
    if picked and picked.itemID == food.itemID then
        row.name:SetTextColor(1, 0.82, 0)
    else
        local shade = food.count == 0 and 0.5 or 1
        row.name:SetTextColor(shade, shade, shade)
    end
    row.gain:SetText("+" .. food.gain * TICKS)
    row.check:SetChecked(food.marked)
    row:Show()
    row.gain:Show()
    row.check:Show()
end

-- Redraws an open list. Out of combat only, as the list is.
function HTF.RefreshFoodList()
    if not window or not window:IsShown() or InCombatLockdown() then
        return
    end
    local state = HTF.FeedState()
    local foods = {}
    for _, source in ipairs({state.foods, HTF.MissingPetFood(state.foods)}) do
        for _, food in ipairs(source) do
            foods[#foods + 1] = food
        end
    end
    HTF.SortFoods(foods)
    -- The bags changed under a drag: its place may hold another food now.
    EndDrag()
    listed = foods
    window.reset:SetEnabled(HTF.HasFoodOrder())
    for index, food in ipairs(foods) do
        FillRow(rows[index] or CreateRow(index), food, state.eating)
    end
    for index = #foods + 1, #rows do
        rows[index]:Hide()
        rows[index].gain:Hide()
        rows[index].check:Hide()
    end
    window.empty:SetText(#foods > 0 and "" or HTF.HasHunterPet() and NOTHING or NO_PET)
    window:SetHeight(TOP + math.max(1, #foods) * ROW_HEIGHT + BOTTOM)
end

local function CreateWindow()
    window = CreateFrame("Frame", "HunterToolsForeverFoodList", UIParent, "BackdropTemplate")
    window:SetSize(WIDTH, 100)
    window:SetPoint("TOP", UIParent, "CENTER", 0, 200)
    window:SetFrameStrata("DIALOG")
    window:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = {left = 3, right = 3, top = 3, bottom = 3}})
    window:SetBackdropColor(0.08, 0.06, 0.03)
    window:SetBackdropBorderColor(1, 0.82, 0)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    Label(window, "GameFontNormal", "Food for your pet", "TOPLEFT", 12, -12)
    Label(window, "GameFontNormalSmall", "Food", "TOPLEFT", 12, -TOP + 18)
    Label(window, "GameFontHighlightSmall", "Click to feed. Drag to change the order. Gold is next.", "TOPLEFT", 12, -32)
    Label(window, "GameFontNormalSmall", "Happiness", "TOPRIGHT", GAIN_RIGHT + 6, -TOP + 18)
    Label(window, "GameFontNormalSmall", "Pet food", "TOPRIGHT", -14, -TOP + 18)
    window.empty = Label(window, "GameFontHighlight", "", "TOPLEFT", 12, -TOP - 6)
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", HTF.CloseFoodList)
    window.reset = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    window.reset:SetSize(130, 22)
    window.reset:SetPoint("BOTTOMLEFT", 12, 12)
    window.reset:SetText("Automatic order")
    window.reset:SetScript("OnClick", function()
        HTF.ResetFoodOrder()
        HTF.RefreshFeed()
    end)
    window:SetScript("OnHide", EndDrag)
    table.insert(UISpecialFrames, "HunterToolsForeverFoodList")
    window:Hide()
end

function HTF.CloseFoodList()
    if window and not InCombatLockdown() then
        window:Hide()
    end
end

function HTF.ToggleFoodList()
    if not HTF.toolkit then
        HTF.Report(HTF.TOOLKIT_MISSING)
    elseif InCombatLockdown() then
        HTF.Report(IN_COMBAT)
    elseif window and window:IsShown() then
        window:Hide()
    else
        if not window then
            CreateWindow()
        end
        window:Show()
        HTF.RefreshFeed()
    end
end
