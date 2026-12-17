-- Run from the repository root: lua tests/run.lua
-- These mocks test AddOn logic, not client compatibility or protected actions.
if _VERSION ~= "Lua 5.1" then
    io.stderr:write("This suite requires Lua 5.1; found " .. tostring(_VERSION) .. "\n")
    os.exit(1)
end

local tests = {}
local function test(name, body) tests[#tests + 1] = {name = name, body = body} end
local function equal(actual, expected, context)
    if actual ~= expected then
        error((context or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function contains(actual, fragment)
    if type(actual) ~= "string" or not actual:find(fragment, 1, true) then
        error("expected text containing " .. fragment .. ", got " .. tostring(actual), 2)
    end
end

-- options: era, class, noPet, otherPet, used, noRename, slash, toolkit, skip
local function load(options)
    options = options or {}
    local state = {messages = {}, renamed = {}, combat = false, guid = "Pet-1", popup = nil}
    local env = setmetatable({}, {__index = _G})
    env._G = env
    env.SlashCmdList = options.slash or {}
    for key, value in pairs(options.globals or {}) do env[key] = value end
    env.DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) state.messages[#state.messages + 1] = text end}
    local toc, files = {}, {}
    for line in io.lines("HunterToolsForever.toc") do
        local key, value = line:match("^##%s*([^:]+):%s*(.-)%s*$")
        if key then toc[key] = value elseif line:find("%S") then files[#files + 1] = line:match("^%s*(.-)%s*$") end
    end
    env.C_AddOns = {GetAddOnMetadata = function(_, field) return toc[field] end}
    state.locked, state.happiness, state.auras = true, 3, {}
    env.DyresToolkit = options.toolkit or {}
    if options.toolkit ~= false then
        local toolkit = env.DyresToolkit
        toolkit.RequireContract = function(wanted) return wanted <= 2 and toolkit or nil end
        toolkit.RegisterSettingsCategory = function(title)
            if options.noSettings then return nil end
            state.page = {title = title, rows = {}, buttons = {}}
            return state.page, {AddInitializer = function(_, row) state.page.buttons[#state.page.buttons + 1] = row end}
        end
        toolkit.SETTINGS_SECTIONS_VERSION = options.sectionsVersion or 3
        state.sections = {}
        toolkit.AddSettingsSection = function(page, _, opts)
            state.sections[#state.sections + 1] = {page = page.title, addon = opts.addon, key = opts.key,
                part = opts.part, host = opts.host, primer = opts.primer, link = opts.link}
        end
        toolkit.SettingsSectionTitle = function(_, key) return key == "control" and "Owner's name" or nil end
        toolkit.SettingsSections = function(addon)
            return addon == "DyresBuffReminders" and options.reminderSections or {} end
        toolkit.AddWidgetSettings = function(_, _, shown, opts) state.sizes = state.sizes or {}
            state.sizes[opts.labels.scale] = shown end
        toolkit.OpenSettings = function(page) state.opened = page end
        toolkit.WatchSettings = function(row, variable) row.watch = variable end
        if not options.oldToolkit then
            state.macros = options.macros or {}
            toolkit.OutOfCombat = function(_, run)
                if state.combat then state.waiting = run else run() end
            end
            toolkit.CreateMacroKeeper = function(spec)
                return {Write = function(_, name, body) spec.owned[name] = true; state.macros[name] = body
                        state.icons = state.icons or {}; state.icons[name] = spec.icon end,
                    Delete = function(_, name) spec.owned[name] = nil; state.macros[name] = nil end}
            end
        end
        toolkit.RegisterProfilePart = function(spec) state.profile = spec; state.framesBefore = state.widgets; return true end
        toolkit.ReapplyWidgets = function() state.reapplied = true end
        toolkit.IsLocked = function() return state.locked end
        toolkit.RegisterAddOn = function(info) state.joined = info end
        toolkit.CreateWidget = function(spec)
            state.widgets = state.widgets or {}
            state.widgets[spec.key] = spec
            spec.frame.AddDragHandle = function() end
            return spec.frame
        end
    else
        env.DyresToolkit = nil
    end
    env.HunterToolsForeverDB = options.db
    env.Settings = {RegisterVerticalLayoutSubcategory = function(_, title) return {title = title}, {} end, VarType = {Boolean = "boolean", Number = "number"},
        CreateSliderOptions = function() return {} end,
        CreateSlider = function(page, setting, _, tooltip) return env.Settings.CreateCheckbox(page, setting, tooltip) end,
        RegisterProxySetting = function(_, variable, _, name, default, get, set)
            return {variable = variable, name = name, default = default, get = get, set = set}
        end,
        CreateCheckbox = function(page, setting, tooltip)
            setting.tooltip = tooltip
            function setting:AddModifyPredicate(predicate) self.active = predicate end
            page.rows[#page.rows + 1] = setting
            return setting
        end}
    env.C_KeyBindings = {GetBindingIndex = function(action)
        return options.binding and action == "CLICK HunterToolsForeverFeedPet:LeftButton" and 7 or nil
    end}
    env.CreateKeybindingEntryInitializer = function(index) return {binding = index} end
    env.CreateSettingsButtonInitializer = function(name, label, click) return {name = name, label = label, click = click,
        AddModifyPredicate = function(row, predicate) row.active = predicate end} end
    env.UISpecialFrames, env.UIParent = {}, {GetEffectiveScale = function() return 1 end}
    env.C_Texture = {GetAtlasInfo = function() return not options.era and {} or nil end}
    env.hooksecurefunc = function(object, name, after)
        local before = object[name]
        object[name] = function(...) before(...); after(...) end
    end
    env.GetCursorPosition = function() return state.x or 100, state.y or 0 end
    state.tip = {}
    env.GameTooltip = {SetOwner = function(self, owner) self.owner = owner; state.tip = {} end,
        SetText = function(_, text) state.tip[#state.tip + 1] = text end,
        AddLine = function(_, text) state.tip[#state.tip + 1] = text end,
        Show = function() end, Hide = function(self) self.owner = nil end,
        IsOwned = function(self, owner) return self.owner == owner end}
    if not options.noIcon then
        env.PetFrameHappiness = {alpha = 1, mouse = true, SetAlpha = function(self, alpha) self.alpha = alpha end,
            EnableMouse = function(self, on) self.mouse = on end,
            UpdateHappiness = function(self) self.mouse = true end}
    end
    env.UnitIsDead = function() return state.dead == true end
    env.UnitLevel = function() return 30 end
    env.GetTime = function() return 1 end
    env.C_Spell = {GetSpellName = function(id) return "Spell " .. id end, GetSpellTexture = function() return 1 end}
    env.C_UnitAuras = {GetAuraDataByIndex = function(_, index)
        return state.auras[index] and {spellId = state.auras[index]}
    end}
    env.C_Container = {GetContainerNumSlots = function() return 0 end}
    env.C_Item = {GetItemInfo = function() end, GetItemIconByID = function() return 1 end}
    env.UnitClass = function() return "", options.class or "HUNTER" end
    env.GetBuildInfo = function()
        if options.noBuild then return end
        return "", "", "", options.era and 11509 or 16001
    end
    env.UnitExists = function() return not options.noPet end
    env.UnitGUID = function() return state.guid end
    env.UnitName = function() return "Rex" end
    env.HasPetUI = function() return true, not options.otherPet end
    env.InCombatLockdown = function() return state.combat end
    env.strlenutf8 = function(text) return select(2, text:gsub("[^\128-\191]", "")) end
    local rename = function(name, extra)
        equal(extra, nil, "no pet number")
        state.renamed[#state.renamed + 1] = name
    end
    if not options.noRename then
        if options.era then
            env.PetRename = rename
            env.PetCanBeRenamed = function() return not options.used end
        else
            env.C_PetInfo = {PetRename = rename, CanPetEatItem = function(id) return id ~= 999 end}
        end
    end
    local happiness = function() return state.happiness, state.damage or 125, state.loyalty or 20 end
    if env.C_PetInfo then env.C_PetInfo.GetPetHappiness = happiness
        env.C_PetInfo.GetPetFoodTypes = function() return {"Meat", "Fish"} end else env.GetPetHappiness = happiness end
    env.StaticPopupDialogs = {}
    env.StaticPopup_Show = function(which, first, second, data)
        local box = {SetText = function(self, text) self.text = text end, SetFocus = function() end,
            GetText = function(self) return self.text end}
        local dialog = {GetEditBox = function() return box end}
        local spec = env.StaticPopupDialogs[which]
        if spec.OnShow then spec.OnShow(dialog, data) end
        state.popup = {which = which, text = spec.text:format(first, second), box = box,
            accept = function() spec.OnAccept(dialog, data) end}
    end
    local frames = {}
    env.CreateFrame = function(_, name, parent, template)
        local made = {events = {}, attributes = {}, scripts = {}, shown = true}
        if template == "SecureActionButtonTemplate" then parent.protected = true end
        function made:RegisterEvent(event) self.events[event] = true end
        function made:RegisterUnitEvent(event, unit) self.events[event] = unit end
        function made:UnregisterEvent(event) self.events[event] = nil end
        function made:UnregisterAllEvents() self.events = {} end
        function made:SetScript(kind, handler) self.scripts[kind] = handler; self.handler = handler end
        function made:SetAttribute(key, value)
            assert(not state.combat, "secure attribute changed in combat")
            self.attributes[key] = value
        end
        function made:GetEffectiveScale() return 1 end
        function made:GetLeft() return 0 end
        function made:GetRight() return 330 end
        function made:GetTop() return 1000 end
        function made:GetBottom() return 500 end
        function made:GetFrameLevel() return 1 end
        function made:SetFrameLevel() end
        for _, method in ipairs({"ClearAllPoints", "StartMoving", "StopMovingOrSizing"}) do made[method] = function() end end
        function made:SetEnabled(on) self.enabled = on == true end
        function made:SetText(text) self.text = text end
        function made:GetText() return self.text end
        function made:SetFrameStrata(strata) self.strata = strata end
        function made:SetValue(value) self.value = value end
        local function secured(frame)
            assert(not (state.combat and frame.protected), "protected frame shown or hidden in combat")
        end
        function made:Show() secured(self); self.shown = true end
        function made:Hide() secured(self); self.shown = false end
        function made:SetShown(shown) secured(self); self.shown = shown == true end
        function made:IsShown() return self.shown end
        function made:SetChecked(checked) self.checked = checked == true end
        function made:GetChecked() return self.checked end
        function made:CreateTexture()
            local texture = {}
            for key, method in pairs(made.texture) do texture[key] = method end
            return texture
        end
        for _, method in ipairs({"SetSize", "RegisterForClicks", "SetAllPoints", "SetTexture", "SetColorTexture",
            "SetStatusBarTexture", "SetStatusBarColor", "SetMinMaxValues",
            "SetAlpha", "SetMultiLine", "SetFontObject", "SetAutoFocus",
            "SetMaxLetters", "SetScrollChild", "SetFocus", "SetTexCoord", "SetHighlightTexture", "SetBackdrop", "SetBackdropColor", "SetClampedToScreen",
            "EnableMouse", "SetMovable", "RegisterForDrag", "SetHeight", "SetWidth"}) do
            made[method] = function() end
        end
        function made:SetPoint(...) if type(self) == "table" then self.place = select(select("#", ...), ...) end end
        made.texture = {SetAllPoints = made.SetAllPoints, SetTexture = made.SetTexture,
            SetColorTexture = made.SetColorTexture, SetTexCoord = made.SetTexCoord, SetSize = made.SetSize,
            SetPoint = made.SetPoint, SetDesaturated = made.SetPoint,
            SetShown = function(self, shown) self.shown = shown == true end,
            SetAtlas = function(self, atlas) self.atlas = atlas end, SetVertexColor = made.SetPoint}
        function made:SetBackdropBorderColor(...) self.color = {...} end
        function made:CreateAnimationGroup()
            local group = {}
            function group:CreateAnimation()
                return {SetFromAlpha = made.SetPoint, SetToAlpha = made.SetPoint, SetStartDelay = made.SetPoint,
                    SetDuration = made.SetPoint, SetTarget = made.SetPoint, SetFlipBookRows = made.SetPoint,
                    SetFlipBookColumns = made.SetPoint, SetFlipBookFrames = made.SetPoint,
                    SetFlipBookFrameWidth = made.SetPoint, SetFlipBookFrameHeight = made.SetPoint}
            end
            function group:SetScript(_, handler) self.finish = handler end
            function group:SetLooping() end
            function group:Play() self.playing = true; state.fader = self end
            function group:Stop() self.playing = false end
            function group:IsPlaying() return self.playing == true end
            return group
        end
        function made:CreateFontString()
            local line = {SetPoint = made.SetPoint, SetAllPoints = made.SetPoint,
                GetFont = function() return "Font" end, SetFont = made.SetPoint, SetShadowColor = made.SetPoint,
                SetShadowOffset = made.SetPoint,
                SetText = function(self, text) self.text = text end,
                SetWidth = made.SetWidth, SetJustifyH = made.SetWidth, SetWordWrap = made.SetWidth,
                SetTextColor = function(self, ...) self.color = {...} end, Show = made.SetWidth, Hide = made.SetWidth,
                SetFormattedText = function(self, _, value) self.text = value end}
            made.strings = made.strings or {}
            made.strings[#made.strings + 1] = line
            return line
        end
        frames[#frames + 1] = made
        if name then env[name] = made end
        return made
    end
    local namespace = {}
    for _, file in ipairs(files) do
        if file ~= options.skip then
            local chunk = assert(loadfile(file))
            setfenv(chunk, env)
            chunk("HunterToolsForever", namespace)
        end
    end
    local frame = frames[1]
    state.frames = frames
    equal(frame.events.PLAYER_LOGIN, true, "waits for login")
    frame.handler(frame, "PLAYER_LOGIN")
    function state.fire(event, ...)
        for _, made in ipairs(frames) do
            if made.events[event] and made.scripts.OnEvent then made.scripts.OnEvent(made, event, ...) end
        end
    end
    state.login = state.messages
    state.messages = {}
    function state.slash(text) env.SlashCmdList.HUNTERTOOLSFOREVER(text) end
    state.env = env
    state.htf = namespace
    return state
end

test("login: the banner names the version, and the slash commands are registered", function()
    local state = load()
    contains(state.login[1], "Hunter Tools Forever " .. state.env.C_AddOns.GetAddOnMetadata("", "Version") .. " by Dyre")
    equal(#state.login, 2)
    equal(state.env.SLASH_HUNTERTOOLSFOREVER1, "/htf")
end)

test("login: the Toolkit can hide the banner", function()
    equal(#load({toolkit = {ShowWelcome = function() return false end}}).login, 0)
end)

test("login: another class stays off, also when the banner is hidden", function()
    local state = load({class = "MAGE", toolkit = {ShowWelcome = function() return false end}})
    contains(state.login[1], "is for Hunters")
    state.slash("rename_pet Fluffy")
    contains(state.messages[1], "unavailable")
    equal(#state.renamed, 0)
end)

test("login: a missing file is reported", function()
    contains(load({skip = "Rename.lua"}).login[2], "missing RenamePet")
end)

test("login: another AddOn's /htf is reported", function()
    local state = load({slash = {OTHER = function() end}, globals = {SLASH_OTHER1 = "/HTF"}})
    contains(state.login[3], "Use /huntertools instead")
end)

test("commands: none or an unknown one gives the usage", function()
    local state = load()
    for index, text in ipairs({"help", "dance", "rename_petFluffy"}) do
        state.slash(text)
        contains(state.messages[index], "/htf rename_pet")
    end
end)

test("Forever: renames at once, keeps the name's case, in any case of the command", function()
    local state = load()
    state.slash("  Rename_Pet   McFluff  ")
    equal(state.renamed[1], "McFluff")
    equal(state.popup, nil)
    contains(state.messages[1], "Renaming your pet to McFluff.")
    state.slash("rename_pet Rex")
    equal(#state.renamed, 2, "as often as you like")
end)

test("rename: no name, too long, no pet, or another kind of pet renames nothing", function()
    local state = load()
    state.slash("rename_pet")
    contains(state.messages[1], "Type the new name")
    state.slash("rename_pet Abcdefghijklm")
    contains(state.messages[2], "at most 12 letters")
    equal(#state.renamed, 0)
    for _, options in ipairs({{noPet = true}, {otherPet = true}}) do
        local other = load(options)
        other.slash("rename_pet Fluffy")
        contains(other.messages[1], "Call your pet first")
        equal(#other.renamed, 0)
    end
end)

test("rename: a name with a space is refused on both clients, before any question", function()
    for _, era in ipairs({false, true}) do
        local state = load({era = era})
        state.slash("rename_pet Rex Smith")
        contains(state.messages[1], "can't have a space")
        equal(#state.renamed, 0)
        equal(state.popup, nil)
    end
end)

test("rename: accented letters count as one", function()
    local state = load()
    state.slash("rename_pet \195\169\195\169\195\169\195\169\195\169\195\169\195\169\195\169\195\169\195\169\195\169\195\169")
    equal(#state.renamed, 1)
end)

test("rename: a client without the function says so", function()
    local state = load({noRename = true})
    state.slash("rename_pet Fluffy")
    contains(state.messages[1], "no pet rename")
end)

test("Classic Era: asks first, then renames", function()
    local state = load({era = true})
    state.slash("rename_pet Fluffy")
    equal(#state.renamed, 0)
    contains(state.popup.text, "Rename Rex to Fluffy?")
    contains(state.popup.text, "only once")
    state.popup.accept()
    equal(state.renamed[1], "Fluffy")
end)

test("Classic Era: another pet called while the question is open is not renamed", function()
    local state = load({era = true})
    state.slash("rename_pet Fluffy")
    state.guid = "Pet-2"
    state.popup.accept()
    equal(#state.renamed, 0)
    contains(state.messages[1], "Your pet changed")
end)

test("Classic Era: a used rename, and combat, show no question", function()
    local used = load({era = true, used = true})
    used.slash("rename_pet Fluffy")
    equal(used.popup, nil)
    contains(used.messages[1], "only once")
    local fight = load({era = true})
    fight.combat = true
    fight.slash("rename_pet Fluffy")
    equal(fight.popup, nil)
    contains(fight.messages[1], "after combat")
end)

test("an unreadable client version asks first", function()
    local state = load({noBuild = true})
    state.slash("rename_pet Fluffy")
    equal(#state.renamed, 0)
    equal(state.popup ~= nil, true)
end)

-- items: {id, item level, count, quest}, one per bag slot. A level 30 pet.
local function foodLoad(items, options)
    options = options or {}
    local state = load(options)
    local env, byID = state.env, {}
    for _, item in ipairs(items) do byID[item[1]] = item end
    env.UnitLevel = function() return options.level or 30 end
    env.C_Container = {
        GetContainerNumSlots = function(bag) return bag == 1 and #items or 0 end,
        GetContainerItemInfo = function(_, slot)
            local item = items[slot]
            return item and {itemID = item[1], stackCount = item[3] or 1, iconFileID = 1, isLocked = item.locked}
        end,
        GetContainerItemQuestInfo = function(_, slot) return {isQuestItem = items[slot][4] == true} end,
    }
    env.C_Item = {GetItemInfo = function(id) return "Item " .. id, "", 1, byID[id] and byID[id][2] end,
        GetItemIconByID = function() return 1 end}
    if options.era then
        env.GetPetFoodTypes = function() return unpack(options.diet or {"Meat"}) end
    else
        env.C_PetInfo.CanPetEatItem = function(id) return id ~= 999 end
    end
    function state.pick()
        return state.htf.PickFood(state.htf.ScanFood())
    end
    return state
end

test("food: the gain drops at 10, 20, and 30 levels below the pet", function()
    local gain = load().htf.FoodGain
    for gap, expected in pairs({[-5] = 35, [0] = 35, [9] = 35, [10] = 17, [19] = 17, [20] = 8, [29] = 8, [30] = 0}) do
        equal(gain(40, 40 - gap), expected, "gap " .. gap)
    end
end)

test("food: the lowest level with the best gain, then the smallest stack", function()
    local state = foodLoad({{1, 30, 5}, {2, 21, 9}, {2, 21, 3}, {3, 20, 1}, {999, 21, 1}})
    local pick = state.pick()
    equal(pick.itemID, 2)
    equal(pick.slot, 3)
    equal(pick.bag, 1)
    equal(pick.count, 12)
    equal(foodLoad({{1, 25, 8}, {2, 25, 2}}).pick().itemID, 2, "equal foods")
end)

test("food: lower food is used when there is no better one, too low food never", function()
    equal(foodLoad({{3, 10}}).pick().gain, 8)
    equal(foodLoad({{3, 0}}).pick(), nil)
    equal(#foodLoad({{1, 30}}, {noPet = true}).htf.ScanFood(), 0)
end)

test("food: a locked stack is passed over", function()
    equal(foodLoad({{2, 21, 1, locked = true}, {2, 21, 5}}).pick().slot, 2)
    equal(foodLoad({{2, 21, 1, locked = true}}).pick(), nil)
end)

test("food: buff food and quest items need a mark", function()
    -- 724 is Goretusk Liver Pie, a Well Fed food on both clients.
    for _, items in ipairs({{{724, 25}}, {{5, 25, 1, true}}}) do
        local state = foodLoad(items)
        equal(state.pick(), nil)
        equal(state.htf.ScanFood()[1].special, true, "still listed")
        state.htf.SetPetFood(items[1][1], 25, true)
        equal(state.pick().itemID, items[1][1])
    end
end)

test("food: a mark for this pet means only marked food, also when it runs out", function()
    local items = {{1, 30}, {2, 12}}
    local state = foodLoad(items)
    state.htf.SetPetFood(2, 12, true)
    equal(state.pick().itemID, 2, "the mark wins over the better food")
    table.remove(items)
    equal(state.pick(), nil, "no food")
    state.htf.SetPetFood(2, 12, false)
    equal(state.pick().itemID, 1, "mark removed")
    state.htf.SetPetFood(999, 30, true)
    equal(state.pick().itemID, 1, "a mark this pet does not eat")
    state.htf.SetPetFood(2, 0, true)
    equal(state.pick().itemID, 1, "a mark this pet has outgrown")
end)

test("food: Classic Era reads the diet from the pet's food types, in any language", function()
    -- 117 Tough Jerky is meat, 4540 Tough Hunk of Bread is bread.
    local items = {{117, 25}, {4540, 24}, {2320, 25}}
    equal(foodLoad(items, {era = true}).pick().itemID, 117)
    equal(foodLoad(items, {era = true, diet = {"Brot", "Fisch"}}).pick().itemID, 4540)
    equal(foodLoad(items, {era = true, diet = {"Fruit"}}).pick(), nil)
end)

test("feed: without the Toolkit, feeding is off and renaming works", function()
    local state = load({toolkit = false})
    contains(state.login[3], "needs Dyre's Toolkit")
    state.slash("food")
    contains(state.messages[1], "needs Dyre's Toolkit")
    state.slash("rename_pet Fluffy")
    equal(state.renamed[1], "Fluffy")
end)

local function feedLoad(items, options)
    local state = foodLoad(items, options)
    state.happiness = 2
    state.fire("BAG_UPDATE_DELAYED")
    state.button, state.frame = state.env.HunterToolsForeverFeedPet, state.env.HunterToolsForeverFeed
    return state
end

test("feed: shown while not Happy, with the food, its count, and the state's color", function()
    local state = feedLoad({{2, 21, 9}, {2, 21, 3}})
    local button = state.button
    equal(state.frame.shown, true)
    equal(button.attributes["*type1"], "spell")
    equal(button.attributes["*spell1"], "Spell 6991")
    equal(state.frame.strata, nil, "under the settings window")
    equal(state.env.HunterToolsForeverMessage.strata, nil)
    equal(button.attributes["target-bag"], 1)
    equal(button.attributes["target-slot"], 2)
    equal(button.count.text, 12)
    equal(button.border.color[2], 0.82, "yellow for Content")
    state.happiness = 1
    state.fire("UNIT_HAPPINESS", "pet")
    equal(button.border.color[2], 0.1, "red for Unhappy")
    state.happiness = 3
    state.fire("UNIT_HAPPINESS", "pet")
    equal(state.frame.shown, true, "still shown while Happy")
    equal(button.border.color[2], 0.8, "green for Happy")
    equal(button.attributes["*type1"], "spell", "a Happy pet is fed too")
    state.page.rows[3].set(true)
    equal(state.page.rows[3].name, "Conserve food")
    equal(button.attributes["*type1"], nil, "not with Conserve food")
    state.happiness = 2
    state.fire("UNIT_HAPPINESS", "pet")
    equal(button.attributes["*type1"], "spell", "a hungry pet is always fed")
end)

test("feed: nothing is cast while the pet eats, or with no food", function()
    local state = feedLoad({{2, 21}})
    state.auras = {5, 1539}
    state.fire("UNIT_AURA", "pet")
    equal(state.button.attributes["*type1"], nil)
    equal(state.frame.shown, true)
    state.auras = {}
    state.fire("UNIT_AURA", "pet")
    equal(state.button.attributes["*type1"], "spell")
    local empty = feedLoad({})
    equal(empty.button.none.text, "No food")
    equal(empty.button.attributes["*type1"], nil)
end)

test("feed: hidden with no pet or a dead one, shown unlocked; only when hungry if set", function()
    equal(feedLoad({{2, 21}}, {noPet = true}).frame.shown, false)
    local state = feedLoad({{2, 21}})
    state.dead = true
    state.fire("UNIT_PET", "player")
    equal(state.frame.shown, false)
    state.locked = false
    state.joined.setLocked(false)
    equal(state.frame.shown, true, "unlocked, to move it")
    local hungry = feedLoad({{2, 21, 20}}, {db = {feed = {onlyHungry = true, conserve = true}}})
    equal(hungry.frame.shown, true)
    hungry.happiness = 3
    hungry.fire("UNIT_HAPPINESS", "pet")
    equal(hungry.frame.shown, false)
    equal(hungry.button.attributes["*type1"], nil, "its key binding feeds nothing either")
end)

test("feed: in combat only the picture changes; the rest follows after it", function()
    local state = feedLoad({{2, 21, 20}}, {db = {feed = {onlyHungry = true}}})
    state.combat, state.happiness = true, 1
    state.fire("UNIT_HAPPINESS", "pet")
    equal(state.button.border.color[2], 0.1)
    state.happiness = 3
    state.fire("UNIT_HAPPINESS", "pet")
    equal(state.frame.shown, true)
    state.combat = false
    state.fire("PLAYER_REGEN_ENABLED")
    equal(state.frame.shown, false)
end)

test("feed: a secret happiness shows nothing and raises no error", function()
    local secret = {}
    local state = feedLoad({{2, 21}}, {globals = {issecretvalue = function(value) return value == secret end}})
    state.happiness = secret
    state.fire("UNIT_HAPPINESS", "pet")
    equal(state.frame.shown, false)
end)

test("feed: damaged settings go back to their defaults", function()
    local state = load({db = {feed = 5, petFood = {a = 1, [2] = "x", [3] = 20}}})
    local db = state.env.HunterToolsForeverDB
    equal(db.feed.enabled, true)
    equal(db.feed.onlyHungry, false)
    equal(db.feed.conserve, false)
    equal(db.petFood.a == nil and db.petFood[2] == nil and db.petFood[3], 20)
end)

-- The list's rows are the secure buttons inside its window, in order.
local function listRows(state)
    local window, rows = state.env.HunterToolsForeverFoodList, {}
    for _, made in ipairs(state.frames) do
        if made.check and made.shown then rows[#rows + 1] = made end
    end
    return rows, window
end

test("list: right-click opens it, best food first, and each row feeds its own food", function()
    local state = feedLoad({{1, 12, 4}, {2, 21, 3}, {724, 25}})
    state.button.scripts.PostClick(state.button, "LeftButton", false)
    equal(state.env.HunterToolsForeverFoodList, nil)
    state.button.scripts.PostClick(state.button, "RightButton", true)
    equal(state.env.HunterToolsForeverFoodList, nil, "once per click, on release")
    state.button.scripts.PostClick(state.button, "RightButton", false)
    local rows, window = listRows(state)
    equal(window.shown, true)
    equal(#rows, 3)
    equal(rows[1].name.text, "Item 2 (3)")
    equal(rows[1].gain.text, "+350")
    equal(rows[2].food.itemID, 724, "buff food is listed")
    equal(rows[3].gain.text, "+170")
    equal(rows[3].attributes["target-slot"], 1)
    state.slash("food")
    equal(window.shown, false, "the command closes it again")
end)

test("list: the checkbox marks a food, and a marked food you ran out of can be unmarked", function()
    local items = {{1, 12, 4}, {2, 21, 3}}
    local state = feedLoad(items)
    state.slash("food")
    local function click(row, checked)
        row.check:SetChecked(checked)
        row.check.scripts.OnClick(row.check)
    end
    click(listRows(state)[2], true)
    equal(state.button.attributes["target-slot"], 1, "the button uses the marked food")
    table.remove(items, 1)
    state.fire("BAG_UPDATE_DELAYED")
    equal(state.button.none.text, "No food")
    local rows = listRows(state)
    equal(rows[2].name.text, "Item 1 (0)")
    equal(rows[2].attributes["*type1"], nil)
    click(rows[2], false)
    equal(#listRows(state), 1)
    equal(state.button.attributes["target-slot"], 1, "any food again")
end)

test("list: closes when combat starts and does not open in combat", function()
    local state = feedLoad({{2, 21}})
    state.slash("food")
    state.fire("PLAYER_REGEN_DISABLED")
    local _, window = listRows(state)
    equal(window.shown, false)
    state.combat = true
    state.slash("food")
    contains(state.messages[1], "after combat")
    equal(window.shown, false)
end)

test("list: no pet, or no food, says so", function()
    local none = feedLoad({}, {})
    none.slash("food")
    contains(none.env.HunterToolsForeverFoodList.empty.text, "no food your pet eats")
    local noPet = feedLoad({{2, 21}}, {noPet = true})
    noPet.slash("food")
    contains(noPet.env.HunterToolsForeverFoodList.empty.text, "Call your pet")
end)

local function pageButton(state, name)
    for _, row in ipairs(state.page.buttons) do
        if row.name == name then return row end
    end
end

test("settings: the page, its switches, and the Toolkit's menu entry", function()
    local state = feedLoad({{2, 21, 20}})
    equal(state.page.title, "Hunter Tools Forever")
    local enabled, hungry = state.page.rows[1], state.page.rows[2]
    equal(enabled.get(), true)
    equal(hungry.name, "Only show when hungry")
    equal(hungry.get(), false)
    equal(hungry.default, false)
    equal(hungry.active(), true)
    enabled.set(false)
    equal(state.frame.shown, false, "the button is off")
    equal(hungry.active(), false, "greyed")
    equal(hungry.watch, "HTF_FEED_ENABLED")
    enabled.set(true)
    state.happiness = 3
    state.fire("UNIT_HAPPINESS", "pet")
    equal(state.frame.shown, true)
    hungry.set(true)
    equal(state.frame.shown, false)
    pageButton(state, "Pet food").click()
    equal(state.env.HunterToolsForeverFoodList.shown, true)
    equal(state.sizes["Feeding button size"], state.frame)
    equal(state.sizes["Feeding message size"], state.env.HunterToolsForeverMessage)
    state.joined.openSettings()
    equal(state.opened, state.page)
    state.opened = nil
    state.slash("")
    equal(state.opened, state.page, "plain /htf")
end)

test("settings: a client without a settings page says so, and feeding works", function()
    local state = feedLoad({{2, 21}}, {noSettings = true})
    state.slash("")
    contains(state.messages[1], "settings page is unavailable")
    equal(state.frame.shown, true)
end)

test("settings: the key binding row, once the game knows the binding", function()
    local function bound(state)
        for _, row in ipairs(state.page.buttons) do
            if row.binding then return row.binding end
        end
    end
    equal(bound(load({binding = true})), 7)
    equal(bound(load()), nil, "no row before the game restarts")
    local file = assert(io.open("Bindings.xml")):read("*a")
    contains(file, 'name="' .. load().htf.FEED_BINDING .. '"')
end)

-- The client's lookup for a click with a modifier held: prefix-name-suffix,
-- then "*" for either part, then the bare name; never "name1".
local function lookup(button, prefix, name, suffix)
    local attributes = button.attributes
    return attributes[prefix .. name .. suffix] or attributes["*" .. name .. suffix]
        or attributes[prefix .. name .. "*"] or attributes["*" .. name .. "*"] or attributes[name]
end

test("feed: a key or click with a modifier feeds too, and right-click never does", function()
    local state = feedLoad({{2, 21}})
    state.slash("food")
    for _, button in ipairs({state.button, (listRows(state))[1]}) do
        for _, prefix in ipairs({"", "alt-", "ctrl-", "shift-"}) do
            equal(lookup(button, prefix, "type", "1"), "spell", prefix)
            equal(lookup(button, prefix, "spell", "1"), "Spell 6991", prefix)
            equal(lookup(button, prefix, "target-bag", "1"), 1, prefix)
            equal(lookup(button, prefix, "target-slot", "1"), 1, prefix)
            equal(lookup(button, prefix, "type", "2"), nil, prefix)
        end
    end
end)

-- The message's text while it shows. Its frame comes right after the widget's.
local function said(state)
    for index, made in ipairs(state.frames) do
        if made == state.env.HunterToolsForeverMessage then
            local content = state.frames[index + 1]
            return content.shown and content.strings[1].text or nil, content
        end
    end
end

test("feed: a click that feeds nothing says why in a message that fades", function()
    local state = feedLoad({{2, 21}})
    local function click()
        select(2, said(state)):Hide()
        state.button.scripts.PostClick(state.button, "LeftButton", true)
        equal(said(state), nil, "only on release")
        state.button.scripts.PostClick(state.button, "LeftButton", false)
        return (said(state))
    end
    equal(click(), nil, "it feeds")
    state.auras = {1539}
    state.fire("UNIT_AURA", "pet")
    contains(click(), "still eating")
    state.auras, state.happiness = {}, 3
    state.fire("UNIT_HAPPINESS", "pet")
    equal(click(), nil, "a Happy pet is fed")
    state.page.rows[3].set(true)
    local line = click()
    equal(line == "Hunter Tools Forever: Rex isn't hungry right now"
        or line == "Hunter Tools Forever: Conserving food because Rex is happy"
        or line == 'Rex says "Stop trying to make me fat!"', true, line)
    state.dead = true
    state.fire("UNIT_PET", "player")
    contains(click(), "Call your pet")
    state.fader.finish()
    equal(said(state), nil, "faded")
    local empty = feedLoad({})
    empty.button.scripts.PostClick(empty.button, "LeftButton", false)
    contains(said(empty), "no food")
end)

test("feed: the message has a sample to move while unlocked", function()
    local state = load()
    local unlock = state.widgets.message.onUnlock
    equal(said(state), nil)
    unlock(nil, true)
    equal(type(said(state)), "string")
    unlock(nil, false)
    equal(said(state), nil)
end)

local function macroRow(state, name)
    for _, row in ipairs(state.page.rows) do
        if row.name == '"' .. name .. '" macro' then return row end
    end
end

test("macros: off by default, written when switched on, deleted when switched off", function()
    local state = load()
    state.fire("PLAYER_ENTERING_WORLD")
    equal(next(state.macros), nil)
    local row = macroRow(state, "! Pet Heal")
    equal(row.default, false)
    row.set(true)
    equal(state.macros["! Pet Heal"], "#showtooltip\n/use [mod:shift][btn:2] Spell 982; [nopet] Spell 883; "
        .. "[@pet,dead] Spell 982; Spell 136")
    equal(state.macros["! Send Pet"], nil, "only the one switched on")
    row.set(false)
    equal(state.macros["! Pet Heal"], nil)
end)

test("macros: the others' text, all within the game's limits", function()
    local state = load()
    for _, macro in ipairs(state.htf.MACROS) do
        macroRow(state, macro.name).set(true)
        equal(#macro.name <= 16, true, macro.name)
        equal(#state.macros[macro.name] <= 255, true, macro.name)
    end
    contains(state.macros["! Send Pet"], "/petmoveto [mod:shift]")
    contains(state.macros["! Send Pet"], "/petassist [nomod:shift]\n/petattack")
    equal(state.macros["! Pet Back Off"],
        "/petfollow [nomod:shift]\n/petpassive [nomod:shift]\n/petstay [mod:shift]\n/petdefensive [mod:shift]")
    equal(state.icons["! Pet Back Off"], 136129, "its own picture")
    equal(state.icons["! Send Pet"], nil, "the others take their spell's")
    macroRow(state, "! Pet Back Off").set(false)
    equal(state.macros["! Pet Back Off"], nil)
    equal(state.macros["! Disengage"], "#showtooltip\n/stopcasting\n/stopattack\n/use Spell 781\n/petpassive")
    contains(state.macros["! Feed Pet"], "/stopmacro [combat][nopet][@pet,dead]\n/click HunterToolsForeverFeedPet")
    equal(state.env.HunterToolsForeverFeedPet ~= nil, true, "the button it clicks")
end)

test("macros: a change in combat waits, and a macro of yours with our name is not deleted", function()
    local state = load({macros = {["! Feed Pet"] = "mine"}})
    state.fire("PLAYER_ENTERING_WORLD")
    equal(state.macros["! Feed Pet"], "mine")
    state.combat = true
    macroRow(state, "! Disengage").set(true)
    equal(state.macros["! Disengage"], nil)
    state.combat = false
    state.waiting()
    equal(state.macros["! Disengage"] ~= nil, true)
end)

test("macros: kept ones are written again at login; an old Toolkit has no rows", function()
    local state = load({db = {macros = {heal = true, send = 5}}})
    state.fire("PLAYER_ENTERING_WORLD")
    equal(state.macros["! Pet Heal"] ~= nil, true)
    equal(state.macros["! Send Pet"], nil)
    equal(macroRow(load({oldToolkit = true}), "! Pet Heal"), nil)
end)

test("messages: the player's own list, one at random", function()
    local state = load()
    local row = pageButton(state, "Happy pet messages")
    equal(not row.active(), true, "greyed without Conserve food")
    state.page.rows[3].set(true)
    equal(row.active(), true)
    local function edit(text)
        row.click()
        local window = state.env.HunterToolsForeverMessages
        local before = window.edit.text
        window.edit:SetText(text)
        window.save.scripts.OnClick(window.save)
        equal(window.shown, false)
        return before
    end
    contains(edit("  Not now!  \n\nFull belly\n"), "%p isn't hungry right now\nHunter Tools Forever: Conserving")
    local seen = {}
    for _ = 1, 200 do seen[state.htf.HappyMessage()] = true end
    equal(seen["Not now!"] and seen["Full belly"], true, "both come up")
    seen["Not now!"], seen["Full belly"] = nil, nil
    equal(next(seen), nil, "and nothing else")
    equal(edit(" \n "), "Not now!\nFull belly")
    equal(state.env.HunterToolsForeverDB.happyMessages, nil, "an empty list is the defaults")
    edit("Mine")
    row.click()
    local window = state.env.HunterToolsForeverMessages
    window.defaults.scripts.OnClick(window.defaults)
    window.save.scripts.OnClick(window.save)
    equal(state.env.HunterToolsForeverDB.happyMessages, nil, "the defaults, saved unchanged")
end)

test("messages: a canceled edit changes nothing, and damaged ones are repaired", function()
    local state = load({db = {happyMessages = {"Burp", 5, " "}}})
    equal(state.htf.HappyMessage(), "Burp")
    state.htf.EditMessages()
    local window = state.env.HunterToolsForeverMessages
    window.edit:SetText("Other")
    window.cancel.scripts.OnClick(window.cancel)
    equal(state.htf.HappyMessage(), "Burp")
    equal(load({db = {happyMessages = "x"}}).env.HunterToolsForeverDB.happyMessages, nil)
end)

test("settings: the game's happiness icon can be hidden, while the feeding button is on", function()
    local state = load()
    local icon = state.env.PetFrameHappiness
    local row
    for _, entry in ipairs(state.page.rows) do
        if entry.name == "Hide the game's happiness icon" then row = entry end
    end
    equal(row.default, false)
    equal(icon.alpha, 1)
    row.set(true)
    equal(icon.alpha, 0)
    equal(icon.mouse, false, "it takes no clicks")
    icon.mouse, icon.alpha = true, 1
    state.fire("UNIT_HAPPINESS", "pet")
    equal(icon.mouse, false, "also after something switched it on again")
    icon:UpdateHappiness()
    equal(icon.mouse, false, "right after the game's own update, which turns it on")
    equal(icon.alpha, 0)
    state.page.rows[1].set(false)
    equal(icon.alpha, 1, "back while the feeding button is off")
    equal(icon.mouse, true)
    state.page.rows[1].set(true)
    equal(icon.alpha, 0)
    equal(load({db = {feed = {hideGameIcon = true}}}).env.PetFrameHappiness.alpha, 0, "kept at login")
    for _, entry in ipairs(load({noIcon = true}).page.rows) do
        equal(entry.name == "Hide the game's happiness icon", false, "no row without the icon")
    end
end)

test("messages: %p is the pet's name, also an odd one, and never a secret", function()
    local options = {db = {happyMessages = {"%p and %P: 100% full"}}, globals = {issecretvalue = function(value)
        return value == "secret"
    end}}
    local state = load(options)
    equal(state.htf.HappyMessage(), "Rex and Rex: 100% full")
    state.env.UnitName = function() return "%1" end
    equal(state.htf.HappyMessage(), "%1 and %1: 100% full")
    state.env.UnitName = function() return "secret" end
    equal(state.htf.HappyMessage(), "your pet and your pet: 100% full")
end)

test("feed: the tooltip has the game's pet info, then ours, and stays current", function()
    local state = feedLoad({{2, 21, 34}})
    state.button.scripts.OnEnter(state.button)
    local text = table.concat(state.tip, "\n")
    equal(text, "Content\nCauses 125% of normal damage\nGaining Loyalty\nDiet: Meat, Fish\n \nFood: Item 2 (34)\n"
        .. "Click to feed your pet. Right-click to choose its food.")
    state.happiness, state.loyalty = 1, -10
    state.fire("UNIT_HAPPINESS", "pet")
    equal(state.tip[1], "Unhappy", "redrawn while the mouse is on it")
    equal(state.tip[3], "Losing Loyalty")
    state.happiness = 3
    state.page.rows[3].set(true)
    contains(state.tip[#state.tip], "Conserve food is on")
    state.button.scripts.OnLeave(state.button)
    state.tip = {}
    state.fire("BAG_UPDATE_DELAYED")
    equal(#state.tip, 0, "not drawn without the mouse")
end)

-- Drags the food at one place of the open list to a gap (0 is above the first).
-- Rows are 26 high, below a 78 high heading, in a window whose top is at 1000.
local function drag(state, from, gap, x)
    local row = (listRows(state))[from]
    row.scripts.OnDragStart(row)
    state.x, state.y = x or 100, 1000 - 78 - gap * 26
    row.scripts.OnDragStop(row)
end

local function names(state)
    local found = {}
    for index, row in ipairs((listRows(state))) do found[index] = row.food.itemID end
    return table.concat(found, " ")
end

test("order: dragging a food changes what the button feeds", function()
    local state = feedLoad({{1, 12}, {2, 21}, {3, 25}, {4, 30}})
    state.slash("food")
    local window = state.env.HunterToolsForeverFoodList
    equal(names(state), "2 3 4 1")
    equal(window.reset.enabled, false)
    drag(state, 4, 0)
    equal(names(state), "1 2 3 4", "up")
    equal(state.button.attributes["target-slot"], 1, "the button feeds it first")
    equal((listRows(state))[1].name.color[2], 0.82, "gold is next")
    drag(state, 1, 3)
    equal(names(state), "2 3 1 4", "down")
    drag(state, 1, 60)
    equal(names(state), "3 1 4 2", "far below the window is last")
    drag(state, 3, -20)
    equal(names(state), "4 3 1 2", "far above the window is first")
    drag(state, 1, 2.4)
    equal(names(state), "3 4 1 2", "the nearest gap")
    drag(state, 1, 3, 900)
    equal(names(state), "3 4 1 2", "beside the window changes nothing")
    drag(state, 2, 1)
    drag(state, 2, 2)
    equal(names(state), "3 4 1 2", "nor does a gap beside the food itself")
    equal(window.reset.enabled, true)
    window.reset.scripts.OnClick(window.reset)
    equal(names(state), "2 3 4 1", "automatic again")
end)

test("order: kept for foods you run out of; new foods come last", function()
    local items = {{1, 12}, {2, 21}, {3, 25}}
    local state = feedLoad(items)
    state.slash("food")
    drag(state, 3, 0)
    equal(names(state), "1 2 3")
    table.remove(items, 1)
    state.fire("BAG_UPDATE_DELAYED")
    equal(names(state), "2 3")
    drag(state, 2, 0)
    equal(names(state), "3 2")
    items[#items + 1] = {1, 12}
    items[#items + 1] = {4, 22}
    state.env.C_Item.GetItemInfo = function(id) return "Item " .. id, "", 1, ({12, 21, 25, 22})[id] end
    state.fire("BAG_UPDATE_DELAYED")
    equal(names(state), "1 3 2 4")
end)

test("order: marks still decide which foods are used, and the order among them", function()
    local state = feedLoad({{1, 12}, {2, 21}, {724, 25}})
    state.slash("food")
    drag(state, 2, 0)
    equal(names(state), "724 2 1")
    equal(state.htf.FeedState().food.itemID, 2, "buff food still needs a mark")
    state.htf.SetPetFood(1, 12, true)
    state.htf.SetPetFood(724, 25, true)
    state.fire("BAG_UPDATE_DELAYED")
    equal(state.htf.FeedState().food.itemID, 724)
end)

test("order: combat or a bag change ends a drag, and damaged orders are repaired", function()
    local state = feedLoad({{1, 12}, {2, 21}})
    state.slash("food")
    local row = (listRows(state))[2]
    row.scripts.OnDragStart(row)
    state.fire("BAG_UPDATE_DELAYED")
    state.y = 1000 - 78 - 13
    row.scripts.OnDragStop(row)
    equal(names(state), "2 1")
    local order = load({db = {foodOrder = {5, "x", 5, 7}}}).env.HunterToolsForeverDB.foodOrder
    equal(table.concat(order, " "), "5 7")
end)

test("order: a line shows where the food drops, only while it is dragged", function()
    local state = feedLoad({{1, 12}, {2, 21}})
    state.slash("food")
    local row = (listRows(state))[1]
    state.x, state.y = 100, 1000 - 78 - 52
    row.scripts.OnDragStart(row)
    local ghost, line = state.frames[#state.frames - 1], state.frames[#state.frames]
    equal(ghost.shown, true)
    equal(line.shown, true)
    equal(line.place, -78 - 52 + 1.5)
    state.y = 5000
    ghost.scripts.OnUpdate(ghost)
    equal(line.place, -78 + 1.5, "the top, from far above")
    state.x = 900
    ghost.scripts.OnUpdate(ghost)
    equal(line.shown, false, "no line where a drop cancels")
    row.scripts.OnDragStop(row)
    equal(ghost.shown, false, "nothing runs after the drag")
end)

test("companions: each Hunter feature has its page, its top switch on the main page", function()
    local state = load()
    local masters, rest = {}, {}
    for _, call in ipairs(state.sections) do
        equal(call.host, "HunterToolsForever")
        equal(#(call.primer or "") <= 400, true, "the Toolkit's limit")
        contains(call.link.missing, "from CurseForge")
        local list = call.part == "master" and masters or rest
        equal(call.part == "master", call.page == "Hunter Tools Forever")
        list[#list + 1] = call.part == "master" and call.key or call.page .. "=" .. call.addon .. "." .. call.key
        -- Dyre, 2026-12-17: the low warnings keep their switch on their own page.
        local whole = call.key == "lowMana" or call.key == "lowHealth"
        equal(call.part ~= nil, not whole, call.key .. ": a part only for the others")
    end
    equal(table.concat(masters, " "), "reminders petTaunt aspectBar consumables chimes procs tracker dots control swing")
    equal(table.concat(rest, " "), "Reminders=DyresBuffReminders.reminders Reminders=DyresCombatTools.petTaunt "
        .. "Aspect bar=DyresBuffReminders.aspectBar Consumables=DyresBuffReminders.consumables "
        .. "Low mana warning=DyresBuffReminders.lowMana Low health warning=DyresBuffReminders.lowHealth Chimes=DyresBuffReminders.chimes Procs=DyresBuffReminders.procs "
        .. "DoT Tracker=DyresDebuffTracker.tracker DoTs=DyresDebuffTracker.dots "
        .. "Owner's name=DyresDebuffTracker.control Swing Timer=DyresCombatTools.swing")
    for _, call in ipairs(load({reminderSections = {"petTaunt", "reminders"}}).sections) do
        equal(call.key == "petTaunt", false, "one pet taunt switch when Buff Reminders' own works")
    end
    for _, call in ipairs(load({sectionsVersion = 2}).sections) do
        equal(call.part, nil, "an older Toolkit shows each section whole, on its own page")
    end
end)

test("low food: the button glows at Warn at, over all the food it may use", function()
    local items = {{1, 12, 4}, {2, 21, 3}}
    local state = feedLoad(items)
    local button = state.button
    equal(button.glow.playing == true, false, "7 left")
    state.htf.SetPetFood(1, 12, true)
    state.fire("BAG_UPDATE_DELAYED")
    equal(button.glow.playing, true, "only 4 marked")
    state.button.scripts.OnEnter(state.button)
    contains(table.concat(state.tip, "\n"), "Running low: 4 left for your pet.")
    local slider
    for _, row in ipairs(state.page.rows) do
        if row.name == "Low pet food warning at" then slider = row end
    end
    equal(slider.default, 5)
    slider.set(3)
    equal(button.glow.playing, false)
    slider.set(4)
    equal(button.glow.playing, true)
    slider.set(0)
    equal(button.glow.playing, false, "0 is off")
end)

test("low food: shows the button of a Happy pet also with Only show when hungry", function()
    local items = {{2, 21, 3}}
    local state = feedLoad(items, {db = {feed = {onlyHungry = true}}})
    state.happiness = 3
    state.fire("UNIT_HAPPINESS", "pet")
    equal(state.frame.shown, true)
    items[1][3] = 20
    state.fire("BAG_UPDATE_DELAYED")
    equal(state.frame.shown, false)
    equal(load({db = {feed = {warnAt = 99}}}).env.HunterToolsForeverDB.feed.warnAt, 40)
    equal(load({db = {feed = {warnAt = "x"}}}).env.HunterToolsForeverDB.feed.warnAt, 5)
end)

test("warnings: mood and low food show at the same time, each its own way", function()
    local items = {{2, 21, 3}}
    local state = feedLoad(items)
    local button = state.button
    state.happiness = 1
    state.fire("UNIT_HAPPINESS", "pet")
    equal(button.face.atlas, "UI-PetMad", "hungry: the mad face")
    equal(button.border.color[2], 0.1, "and the red border")
    equal(button.alert.shown, true, "low on food: the glow")
    items[1][3] = 30
    state.fire("BAG_UPDATE_DELAYED")
    equal(button.alert.shown, true, "an Unhappy pet glows with plenty of food")
    equal(button.glow.playing, true)
    equal(button.face.atlas, "UI-PetMad", "the mood stays")
    state.auras = {1539}
    state.fire("UNIT_AURA", "pet")
    equal(button.alert.shown, false, "not while it eats")
    state.auras, state.happiness = {}, 2
    state.fire("UNIT_AURA", "pet")
    equal(button.alert.shown, false, "nor for a Content one")
    equal(button.glow.playing, false)
    items[1][3] = 3
    state.happiness = 3
    state.fire("BAG_UPDATE_DELAYED")
    equal(button.face.atlas, "UI-PetHappiness")
    equal(button.border.color[2], 0.8, "a Happy pet stays green")
    equal(button.alert.shown, true, "while low on food")
    state.dead = true
    state.fire("UNIT_PET", "player")
    equal(button.face.shown, false, "no face without a living pet")
    local era = feedLoad({{117, 25}}, {era = true})
    equal(era.button.face.atlas, nil, "Classic Era has no atlas")
    equal(era.button.face.shown, true)
end)

test("rename button: asks for the name and renames at once on Forever", function()
    local state = load()
    local row = pageButton(state, "Pet name")
    equal(row.label, "Rename my pet")
    equal(row.active(), true)
    row.click()
    contains(state.popup.text, "What should Rex be called?")
    state.popup.box:SetText(" Fluffy ")
    state.popup.accept()
    equal(state.renamed[1], "Fluffy")
    row.click()
    state.popup.box:SetText("Two Words")
    state.popup.accept()
    equal(#state.renamed, 1, "the command's checks")
    contains(state.messages[#state.messages], "can't have a space")
    row.click()
    state.popup.box:SetText("Other")
    state.guid = "Pet-2"
    state.popup.accept()
    equal(#state.renamed, 1, "another pet is out now")
    equal(pageButton(load({noPet = true}), "Pet name").active(), false, "greyed with no pet")
end)

test("rename button: Classic Era says Name my pet, asks once more, and greys it once used", function()
    local state = load({era = true})
    local row = pageButton(state, "Pet name")
    equal(row.label, "Name my pet")
    equal(row.active(), true)
    row.click()
    state.popup.box:SetText("Fluffy")
    state.popup.accept()
    equal(#state.renamed, 0)
    contains(state.popup.text, "only once")
    state.popup.accept()
    equal(state.renamed[1], "Fluffy")
    equal(pageButton(load({era = true, used = true}), "Pet name").active(), false)
end)

test("profile: HTF's settings are a part of it, without this character's foods and macros", function()
    local state = feedLoad({{2, 21}})
    equal(state.framesBefore, nil, "registered before the frames")
    equal(state.profile.current(), state.htf.db)
    equal(table.concat(state.profile.characterKeys, " "), "petFood foodOrder ownedMacros")
    local fresh = state.profile.sanitize({feed = {warnAt = 99}, macros = {heal = true}})
    equal(fresh.feed.warnAt, 40)
    equal(fresh.feed.enabled, true)
    equal(state.htf.db.feed.warnAt, 5, "a copy is repaired without touching the live settings")
    state.htf.db.macros.heal, state.htf.db.feed.enabled = true, false
    state.profile.refresh()
    equal(state.reapplied, true)
    equal(state.macros["! Pet Heal"] ~= nil, true)
    equal(state.frame.shown, false)
end)

local failed = 0
for index, entry in ipairs(tests) do
    local ok, message = xpcall(entry.body, debug.traceback)
    if not ok then failed = failed + 1 end
    io.write(ok and "ok " or "not ok ", index, " - ", entry.name, "\n", ok and "" or tostring(message) .. "\n")
end
io.write(string.format("\n%d tests: %d passed, %d failed\n", #tests, #tests - failed, failed))
os.exit(failed == 0 and 0 or 1)
