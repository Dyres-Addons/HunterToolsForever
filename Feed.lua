local addonName, HTF = ...

-- The feeding button (Dyre, 2026-12-16): shown while your pet is out, or with
-- "Only show when hungry" (off by default) only while it is not Happy or you
-- are low on food. It is
-- also the hunger sign: a green border for Happy, yellow for Content, red for
-- Unhappy, with the food it uses and how many you carry, or "No food". One
-- click, or its key binding, feeds the food HTF.PickFood picks. It does
-- nothing while your pet is still eating, nor, with "Conserve food" (off by
-- default, Dyre, 2026-12-16: without it, players wonder why their pet does
-- not eat), while it is Happy. Right-click opens the food
-- list.
--
-- The button is secure: what it casts, and whether it shows, change only out
-- of combat, and the game allows no feeding in combat. Its picture and border
-- follow your pet at any time. The exact happiness number is secret on
-- Forever; the state (1 Unhappy, 2 Content, 3 Happy) is not.

BINDING_HEADER_HUNTERTOOLSFOREVER = "Hunter Tools Forever"
HTF.FEED_BINDING = "CLICK HunterToolsForeverFeedPet:LeftButton"
_G["BINDING_NAME_" .. HTF.FEED_BINDING] = "Feed your pet"

HTF.WARN_AT = {min = 0, max = 40, step = 1, default = 5}
local FEED_PET, FEED_EFFECT = 6991, 1539
local UNHAPPY, HAPPY = 1, 3
local MAX_AURAS = 40
local SIZE, PADDING = 40, 4
local GLOW_OUTSIDE, FACE = 1.4, 19 -- the glow's size, as on the action bars; the face's size
local DEFAULT_POINT = {point = "CENTER", relativePoint = "CENTER", x = -180, y = -140}
local NAMES = {[1] = "Unhappy", [2] = "Content", [3] = "Happy"}
local RED, YELLOW, GREEN = {0.9, 0.1, 0.1}, {1, 0.82, 0}, {0.2, 0.8, 0.2}
local state = {foods = {}}
local SCALE = {min = 50, max = 200, step = 5, default = 100}
local MESSAGE_POINT = {point = "CENTER", relativePoint = "CENTER", x = 0, y = 220}
local MESSAGE_WIDTH = 700
local MESSAGE_HOLD, MESSAGE_FADE = 3, 1 -- seconds
local widget, button, message

local function Plain(value)
    if not HTF.IsSecret(value) then
        return value
    end
end

-- 1, 2, or 3, then the pet's damage in percent and its loyalty rate; nil with
-- no pet, or when the client does not say.
local function Happiness()
    local read = type(C_PetInfo) == "table" and C_PetInfo.GetPetHappiness or GetPetHappiness
    if type(read) ~= "function" or not HTF.HasHunterPet() or Plain(UnitIsDead("pet")) then
        return nil
    end
    local value, damage, loyalty = read()
    value = Plain(value)
    if not NAMES[value] then
        return nil
    end
    return value, Plain(damage), Plain(loyalty)
end

-- Your pet has the Feed Pet effect. Auras can be secret in combat, where the
-- last answer stays; nothing can be fed there anyway.
local function IsEating()
    if InCombatLockdown() then
        return state.eating
    end
    for index = 1, MAX_AURAS do
        local aura = C_UnitAuras.GetAuraDataByIndex("pet", index, "HELPFUL")
        if not aura then
            return false
        elseif not HTF.IsSecret(aura.spellId) and aura.spellId == FEED_EFFECT then
            return true
        end
    end
    return false
end

function HTF.FeedSpell()
    return C_Spell.GetSpellName(FEED_PET) or "Feed Pet"
end

-- Puts Feed Pet on this bag slot on a secure button, or nothing. Out of combat.
-- "*" is any modifier: with Alt, Ctrl, or Shift held, the game does not look at
-- a plain "type1", so a key such as Alt-F did nothing (Dyre, 2026-12-16).
function HTF.AimFeed(target, food)
    target:SetAttribute("*type1", food and "spell" or nil)
    target:SetAttribute("*spell1", food and HTF.FeedSpell() or nil)
    target:SetAttribute("target-bag", food and food.bag or nil)
    target:SetAttribute("target-slot", food and food.slot or nil)
end

-- Low on food (Dyre, 2026-12-16: "treat pet food like a consumable (show when
-- you're low)"; on this button, not a second icon in Dyre's Buff Reminders):
-- all the food the button may use, at or below "Warn at". 0 turns it off.
local function IsLow()
    local warnAt = HTF.db.feed.warnAt
    return state.happiness ~= nil and warnAt > 0 and HTF.UsableFood(state.foods) <= warnAt
end

-- The game's own face for the pet's mood, in the corner: Forever has one atlas
-- for each (PetHappiness.lua), Classic Era one picture with all three.
local FACES = {
    [1] = {atlas = "UI-PetMad", left = 0.375, right = 0.5625},
    [2] = {atlas = "UI-PetNeutral", left = 0.1875, right = 0.375},
    [3] = {atlas = "UI-PetHappiness", left = 0, right = 0.1875},
}

local function DrawFace()
    local face = FACES[state.happiness]
    button.face:SetShown(face ~= nil)
    if not face then
        return
    end
    if type(C_Texture) == "table" and type(C_Texture.GetAtlasInfo) == "function"
            and C_Texture.GetAtlasInfo(face.atlas) then
        button.face:SetAtlas(face.atlas)
    else
        button.face:SetTexture("Interface\\PetPaperDollFrame\\UI-PetHappiness")
        button.face:SetTexCoord(face.left, face.right, 0, 0.359375)
    end
end

-- Two warnings can show at once (Dyre, 2026-12-16), each with its own sign: the
-- mood is the face and the thin border (green, yellow, red); low food is the
-- action bars' proc glow in red around it all (Dyre: "the game's cooler glow
-- instead of the flashing red border"). The count stays white: red was hard to
-- read on the food's picture. An Unhappy pet glows too, until it eats (Dyre,
-- 2026-12-16: "glow is missing, bug"): the face says which one it is, and the
-- tooltip says both.
local function Draw()
    state.low = IsLow()
    local glow = state.low or state.happiness == UNHAPPY and not state.eating
    button.alert:SetShown(glow)
    if glow and not button.glow:IsPlaying() then
        button.glow:Play()
    elseif not glow then
        button.glow:Stop()
    end
    DrawFace()
    local food, color = state.food, GREEN
    if state.happiness then
        color = state.happiness == HAPPY and GREEN or state.happiness == UNHAPPY and RED or YELLOW
    end
    button.border:SetBackdropBorderColor(color[1], color[2], color[3])
    button.icon:SetTexture(food and food.icon or C_Spell.GetSpellTexture(FEED_PET))
    button.icon:SetDesaturated(not food or state.eating == true)
    button.count:SetText(food and food.count or "")
    button.none:SetText(food and "" or "No food")
end

local function Apply()
    if InCombatLockdown() then
        return -- PLAYER_REGEN_ENABLED refreshes everything
    end
    local db = HTF.db.feed
    local hasPet = state.happiness ~= nil
    local hungry = hasPet and state.happiness < HAPPY
    HTF.AimFeed(button, hasPet and (hungry or not db.conserve) and not state.eating and state.food or nil)
    widget:SetShown(db.enabled and (not HTF.toolkit.IsLocked()
        or hasPet and (hungry or state.low or not db.onlyHungry)))
end

-- The game's own happiness tooltip (its words, PetFrame.lua), because the
-- button replaces that icon (Dyre, 2026-12-16), then what the button does.
local function ShowTooltip()
    local happiness, damage, loyalty = Happiness()
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(happiness and (_G["PET_HAPPINESS" .. happiness] or NAMES[happiness]) or "Feed your pet", 1, 1, 1)
    if happiness then
        if type(damage) == "number" then
            GameTooltip:AddLine((PET_DAMAGE_PERCENTAGE or "Causes %d%% of normal damage"):format(damage))
        end
        if type(loyalty) == "number" and loyalty ~= 0 then
            GameTooltip:AddLine(loyalty > 0 and (GAINING_LOYALTY or "Gaining Loyalty")
                or (LOSING_LOYALTY or "Losing Loyalty"))
        end
        local diet = HTF.PetFoodTypes()
        if #diet > 0 then
            GameTooltip:AddLine((PET_DIET_TEMPLATE or "Diet: %s"):format(table.concat(diet, ", ")), nil, nil, nil, true)
        end
    end
    GameTooltip:AddLine(" ")
    if state.eating then
        GameTooltip:AddLine("Your pet is eating.", 1, 1, 1)
    end
    local food = state.food
    GameTooltip:AddLine(food and ("Food: " .. food.name .. " (" .. food.count .. ")") or "No food", 1, 1, 1, true)
    if state.low then
        GameTooltip:AddLine("Running low: " .. HTF.UsableFood(state.foods) .. " left for your pet.", 1, 0.25, 0.25, true)
    end
    GameTooltip:AddLine(happiness == HAPPY and HTF.db.feed.conserve
        and "Conserve food is on, so a click feeds your pet only when it's hungry. Right-click to choose its food."
        or "Click to feed your pet. Right-click to choose its food.", 1, 1, 1, true)
    GameTooltip:Show()
end

local function Redraw()
    Draw()
    Apply()
    HTF.RefreshFoodList()
    if GameTooltip:IsOwned(button) then
        ShowTooltip()
    end
end

-- "Hide the game's happiness icon" (Dyre, 2026-12-16): the face beside the pet
-- frame, which the feeding button replaces, so it stays while that is off. Made
-- clear and mouse-free, not hidden: the game shows it again at each change of
-- happiness (PetFrame.lua, SetHappiness).
local ApplyGameIcon
function ApplyGameIcon()
    local icon, db = PetFrameHappiness, HTF.db.feed
    if not icon or InCombatLockdown() then
        return -- PLAYER_REGEN_ENABLED refreshes everything
    end
    -- Set again each time while hidden: Forever's icon sets its OnEnter script
    -- at each update (PetHappiness.lua, UpdateHappiness), which turns its mouse
    -- on again, and with it took the clicks on a button placed over it (Dyre,
    -- 2026-12-16). So also right after its own update.
    local hide = db.enabled and db.hideGameIcon
    if hide and not state.gameIconHooked and type(icon.UpdateHappiness) == "function" then
        state.gameIconHooked = true
        hooksecurefunc(icon, "UpdateHappiness", ApplyGameIcon)
    end
    if hide or state.gameIconHidden then
        state.gameIconHidden = hide
        icon:SetAlpha(hide and 0 or 1)
        icon:EnableMouse(not hide)
    end
end

-- The bags or the pet changed: the food is chosen again.
function HTF.RefreshFeed()
    if not button then
        return
    end
    ApplyGameIcon()
    state.foods = HTF.ScanFood()
    state.food = HTF.PickFood(state.foods)
    state.happiness, state.eating = Happiness(), IsEating()
    Redraw()
end

-- The happiness or an aura changed: redrawn only when it matters, because
-- both events come often.
local function RefreshPetState()
    ApplyGameIcon()
    local happiness, eating = Happiness(), IsEating()
    if happiness ~= state.happiness or eating ~= state.eating then
        state.happiness, state.eating = happiness, eating
        Redraw()
    end
end

function HTF.FeedState()
    return state
end

-- Why a click or the key feeds nothing (Dyre, 2026-12-16: a silent button
-- looked broken); nil when it feeds.
local function Refusal()
    if state.eating then
        return "Your pet is still eating."
    elseif state.happiness == HAPPY and HTF.db.feed.conserve then
        return HTF.HappyMessage()
    elseif not state.happiness then
        return "Call your pet first, then feed it."
    elseif not state.food then
        return "You have no food to give your pet."
    end
end

-- A large message with its own place (Dyre, 2026-12-16: "keep it large, but
-- make it movable like the hunter pet taunt warning"): a Toolkit widget that
-- fades, with a sample while frames are unlocked, as Dyre's Threat and Combat
-- Tools' pet taunt warning.
local function Say(text)
    message.text:SetText(text)
    message.fader:Stop()
    message.content:SetAlpha(1)
    message.content:Show()
    message.fader:Play()
end

local function CreateMessage()
    local frame = CreateFrame("Frame", "HunterToolsForeverMessage", UIParent)
    local content = CreateFrame("Frame", nil, frame)
    content:SetAllPoints(frame)
    content:Hide()
    local text = content:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    text:SetPoint("CENTER")
    text:SetWidth(MESSAGE_WIDTH) -- a longer one goes on a second line
    local fader = content:CreateAnimationGroup()
    local fade = fader:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetStartDelay(MESSAGE_HOLD)
    fade:SetDuration(MESSAGE_FADE)
    fader:SetScript("OnFinished", function() content:Hide() end)
    message = {text = text, content = content, fader = fader}
    HTF.messageWidget = HTF.toolkit.CreateWidget({
        addon = addonName, key = "message", title = "Feeding messages", frame = frame, store = HTF.db.message,
        width = MESSAGE_WIDTH, height = 50, point = MESSAGE_POINT, sizes = {scale = SCALE},
        onUnlock = function(_, unlocked)
            if unlocked then
                fader:Stop()
                text:SetText(HTF.HappyMessage())
                content:SetAlpha(1)
                content:Show()
            elseif not fader:IsPlaying() then
                content:Hide()
            end
        end,
    })
end

local function CreateButton()
    button = CreateFrame("Button", "HunterToolsForeverFeedPet", widget, "SecureActionButtonTemplate")
    button:SetSize(SIZE, SIZE)
    button:SetPoint("CENTER")
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.border = CreateFrame("Frame", nil, button, "BackdropTemplate")
    button.border:SetPoint("TOPLEFT", -PADDING, PADDING)
    button.border:SetPoint("BOTTOMRIGHT", PADDING, -PADDING)
    button.border:SetBackdrop({edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14})
    -- The action bars' proc glow. Our own frame with that art, as in Dyre's Buff
    -- Reminders: the game's template stops its loop on hide for good.
    button.alert = CreateFrame("Frame", nil, button)
    button.alert:SetPoint("CENTER")
    button.alert:SetSize((SIZE + 2 * PADDING) * GLOW_OUTSIDE, (SIZE + 2 * PADDING) * GLOW_OUTSIDE)
    button.alert:EnableMouse(false)
    button.alert:Hide()
    local art = button.alert:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints()
    art:SetAtlas("UI-HUD-ActionBar-Proc-Loop-Flipbook")
    art:SetDesaturated(true) -- the art is gold; a color on top of gold is muddy
    art:SetVertexColor(1, 0.15, 0.1)
    button.glow = button.alert:CreateAnimationGroup()
    button.glow:SetLooping("REPEAT")
    local book = button.glow:CreateAnimation("FlipBook")
    book:SetTarget(art)
    book:SetFlipBookRows(6)
    book:SetFlipBookColumns(5)
    book:SetFlipBookFrames(30)
    book:SetFlipBookFrameWidth(0)
    book:SetFlipBookFrameHeight(0)
    book:SetDuration(1)
    -- Over the border and the glow.
    local texts = CreateFrame("Frame", nil, button)
    texts:SetAllPoints()
    texts:SetFrameLevel(button.alert:GetFrameLevel() + 2)
    button.face = texts:CreateTexture(nil, "OVERLAY")
    button.face:SetSize(FACE, FACE)
    button.face:SetPoint("TOPLEFT", -PADDING - 3, PADDING + 3)
    button.count = texts:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    local font = button.count:GetFont()
    button.count:SetFont(type(font) == "string" and font or "Fonts\\ARIALN.TTF", 16, "THICKOUTLINE")
    button.count:SetShadowColor(0, 0, 0, 1)
    button.count:SetShadowOffset(1, -1)
    button.count:SetPoint("BOTTOMRIGHT", -1, 1)
    button.none = texts:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.none:SetPoint("CENTER")
    button.none:SetWidth(SIZE)
    button:SetScript("OnEnter", ShowTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("PostClick", function(_, mouseButton, down)
        if down then
            return
        elseif mouseButton == "RightButton" then
            HTF.ToggleFoodList()
        elseif mouseButton == "LeftButton" and not InCombatLockdown() then
            local reason = Refusal()
            if reason then
                Say(reason)
            end
        end
    end)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "UNIT_HAPPINESS" or event == "UNIT_AURA" then
        RefreshPetState()
    elseif event == "PLAYER_REGEN_DISABLED" then
        HTF.CloseFoodList()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        -- A food the client had no facts for yet (Food.lua notes it).
        if HTF.foodInfoMissing then
            HTF.RefreshFeed()
        end
    else
        HTF.RefreshFeed()
    end
end)

function HTF.InitializeFeed()
    widget = CreateFrame("Frame", "HunterToolsForeverFeed", UIParent)
    CreateButton()
    CreateMessage()
    -- It holds a secure button, so the Toolkit changes it only out of combat.
    HTF.feedWidget = HTF.toolkit.CreateWidget({
        addon = addonName, key = "feed", title = "Feed Pet", frame = widget, store = HTF.db.feed,
        width = SIZE + 2 * PADDING, height = SIZE + 2 * PADDING, point = DEFAULT_POINT, mouse = "always",
        sizes = {scale = SCALE},
    })
    widget:AddDragHandle(button)
    for _, event in ipairs({"BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "GET_ITEM_INFO_RECEIVED", "PLAYER_ENTERING_WORLD",
        "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "SPELLS_CHANGED"}) do
        events:RegisterEvent(event)
    end
    events:RegisterUnitEvent("UNIT_PET", "player")
    for _, event in ipairs({"UNIT_HAPPINESS", "UNIT_AURA", "UNIT_LEVEL"}) do
        events:RegisterUnitEvent(event, "pet")
    end
    HTF.RefreshFeed()
end
