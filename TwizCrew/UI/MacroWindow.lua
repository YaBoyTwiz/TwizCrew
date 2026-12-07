-- The Macro maker window ("TwizCrewMacros", module "macros"; opened from the wrench menu and /tc macro). Left: "My
-- macros", this character's and the account's, each with an icon to drag to a bar (click or drag = the macro on the
-- cursor), Edit, Send and Delete (asks first), and the macros friends sent (From friends). Right: step 1, a recipe
-- (Tools/MacroRecipes.lua); step 2, its form (UI/MacroForms.lua: the recipe's fields, the paste box or the "Build my
-- own" line editor); always below: the name, "For this character / For all my characters", the macro's text, the
-- plain explanation, "143 of 255", the problems and Create macro / Save changes.
-- Nothing touches the action bars. A macro is made, changed or deleted only by a click on its own button, never in a
-- fight (the click is refused and the window says so; the player clicks again after the fight). A plain frame: fine
-- to show in a fight. Escape closes it. Shared names for UI/MacroForms.lua live on MacroWindow._ (P).
local _, ns = ...

local MacroWindow = {}
ns.MacroWindow = MacroWindow
local P = {}
MacroWindow._ = P

local FEATURE = "macros"
local T, Widgets = ns.Theme, ns.Widgets
local C = T.COLOR
local L, R = ns.MacroLogic, ns.MacroRecipes

local WIDTH, HEIGHT, PAD = 780, 560, 12
local LEFT_W = 250
local RIGHT_X = PAD + LEFT_W + 14
local RIGHT_W = WIDTH - RIGHT_X - PAD
local ROW_H, LIST_TOP, LIST_ROWS = 24, 64, 17
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local RED, GOLD, YELLOW = "ff6060", "ffd100", "ffcc66"
P.WIDTH, P.HEIGHT, P.PAD, P.RIGHT_X, P.RIGHT_W = WIDTH, HEIGHT, PAD, RIGHT_X, RIGHT_W
P.FORM_TOP, P.FORM_ROWS, P.FORM_ROW = 104, 7, 26
P.RED, P.GOLD, P.YELLOW = RED, GOLD, YELLOW

local frame, title, listRows, listHint, newButton
local nameBox, scopeButton, textBox, textFs, countFs, explainFs, problemsFs, statusFs, mainButton, detailsButton
local stepLabel, recipeButton, recipeDesc, fromFs, noThanks
local confirmBox
local listOffset = 0
local isOpen = false

-- What the window is working on (see MacroWindow.state below).
local S = { mode = "new", recipe = "enemy", values = nil, spec = nil, name = "", nameTouched = false, scope = "char",
  paste = "", status = "", statusColor = nil }
P.S = S

local function safe(s) return ns.Util.safeText(tostring(s or "")) end
P.safe = safe
local function script(f, name, fn) Widgets.script(f, name, fn, FEATURE) end
P.script = script

local function plain(s)
  return (tostring(s or ""):gsub("||", "\1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\1", "||"))
end
P.plain = plain

function P.say(text, color)
  S.status, S.statusColor = text or "", color
  if statusFs then
    statusFs:SetText(safe(S.status))
    T.textColor(statusFs, S.statusColor or C.muted)
  end
end

function P.formName(n) return ns.Macros.formName(n) end

------------------------------------------------------------------------------------------------------- the spec
-- The spec the window shows now, with the name box and the scope.
function P.currentSpec()
  local spec
  if S.mode == "incoming" then
    local item = ns.MacroShare.get(S.incoming)
    spec = L.parse(item and item.body or "")
    spec.scope = "char"
  else
    local recipe = R.get(S.recipe)
    if S.custom then
      spec = S.spec or { lines = {} }
    elseif recipe and recipe.paste then
      local cleaned = L.clean(S.paste)
      spec = L.parse(cleaned)
    elseif recipe then
      spec = R.build(recipe, S.values or {})
    else
      spec = { lines = {} }
    end
    spec.scope = S.scope
  end
  if S.nameTouched or S.mode ~= "new" or S.custom or (R.get(S.recipe) or {}).paste then
    spec.name = S.name
  else
    S.name = spec.name or ""
  end
  return spec
end

------------------------------------------------------------------------------------------------------- left list
local function sideLabel(scope) return scope == "account" and "all my characters" or "this character" end

-- The left list's lines: { kind = "head", text } | { kind = "macro", entry } | { kind = "incoming", item } |
-- { kind = "note", text }.
function MacroWindow.listEntries()
  local out = {}
  local inbox = ns.MacroShare.inbox()
  if #inbox > 0 then
    out[#out + 1] = { kind = "head", text = "From friends" }
    for _, item in ipairs(inbox) do out[#out + 1] = { kind = "incoming", item = item } end
  end
  local list = ns.Macros.list()
  if not list.ok then
    out[#out + 1] = { kind = "note", text = select(2, ns.Macros.available()) or "Your macros can't be read." }
    return out
  end
  out[#out + 1] = { kind = "head", text = "This character (" .. #list.char .. " of " .. ns.Macros.maxChar() .. ")" }
  for _, e in ipairs(list.char) do out[#out + 1] = { kind = "macro", entry = e } end
  if #list.char == 0 then out[#out + 1] = { kind = "note", text = "No macros yet." } end
  out[#out + 1] = { kind = "head", text = "All my characters (" .. #list.account .. " of " .. ns.Macros.maxAccount()
    .. ")" }
  for _, e in ipairs(list.account) do out[#out + 1] = { kind = "macro", entry = e } end
  if #list.account == 0 then out[#out + 1] = { kind = "note", text = "No macros yet." } end
  return out
end

local function newListRow(i)
  local r = CreateFrame("Frame", nil, frame)
  r:SetSize(LEFT_W, ROW_H)
  r:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(LIST_TOP + (i - 1) * ROW_H))
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints(r)
  T.color(r.bg, C.row, 0)
  r.drag = CreateFrame("Button", nil, r)
  r.drag:SetSize(20, 20)
  r.drag:SetPoint("LEFT", r, "LEFT", 2, 0)
  r.icon = r.drag:CreateTexture(nil, "ARTWORK")
  r.icon:SetAllPoints(r.drag)
  T.setCoords(r.icon, 0.08, 0.92, 0.08, 0.92)
  if r.drag.RegisterForDrag then r.drag:RegisterForDrag("LeftButton") end
  local function pick()
    local e = rawget(r, "tcEntry")
    if e and e.kind == "macro" then MacroWindow.pickup(e.entry) end
  end
  script(r.drag, "OnClick", pick)
  script(r.drag, "OnDragStart", pick)
  Widgets.helpTip(r.drag, "macroDrag", FEATURE)
  r.text = T.text(r, T.FONT.small, C.text)
  r.text:SetJustifyH("LEFT")
  if r.text.SetWordWrap then r.text:SetWordWrap(false) end
  r.del = Widgets.button(r, "X", function()
    local e = rawget(r, "tcEntry")
    if e and e.kind == "macro" then MacroWindow.askDelete(e.entry) end
  end, "danger", FEATURE, "macroDelete")
  r.del:SetSize(22, 18)
  r.del:SetPoint("RIGHT", r, "RIGHT", -2, 0)
  r.send = Widgets.button(r, "Send", function()
    local e = rawget(r, "tcEntry")
    if e and e.kind == "macro" then MacroWindow.chooseFriend(r.send, e.entry) end
  end, nil, FEATURE, "macroSend")
  r.send:SetSize(42, 18)
  r.send:SetPoint("RIGHT", r.del, "LEFT", -2, 0)
  r.edit = Widgets.button(r, "Edit", function()
    local e = rawget(r, "tcEntry")
    if e and e.kind == "macro" then MacroWindow.edit(e.entry)
    elseif e and e.kind == "incoming" then MacroWindow.openIncoming(e.item.id) end
  end, nil, FEATURE)
  r.edit:SetSize(40, 18)
  r.edit:SetPoint("RIGHT", r.send, "LEFT", -2, 0)
  Widgets.addTip(r, function(self)
    local e = rawget(self, "tcEntry")
    if not e or (e.kind ~= "macro" and e.kind ~= "incoming") then return nil end
    return e.kind == "macro" and safe(e.entry.name) or ("From " .. safe(e.item.from))
  end, function(self)
    local e = rawget(self, "tcEntry")
    local body = e and (e.kind == "macro" and e.entry.body or e.kind == "incoming" and e.item.body)
    return body and safe(body) or nil
  end, FEATURE)
  if r.EnableMouseWheel then r:EnableMouseWheel(true) end
  script(r, "OnMouseWheel", function(_, delta) MacroWindow.scrollList(delta) end)
  return r
end

local function isEditing(e)
  return S.mode == "edit" and S.orig and S.orig.index == e.index and S.orig.name == e.name
end

local function fillListRow(r, e)
  r.tcEntry = e
  r.drag:Hide(); r.del:Hide(); r.send:Hide(); r.edit:Hide()
  T.color(r.bg, C.row, 0)
  r.text:ClearAllPoints()
  r.text:SetPoint("RIGHT", r, "RIGHT", -2, 0)
  if e.kind == "head" then
    r.text:SetPoint("LEFT", r, "LEFT", 2, 0)
    T.textColor(r.text, C.title)
    r.text:SetText(e.text)
  elseif e.kind == "note" then
    r.text:SetPoint("LEFT", r, "LEFT", 8, 0)
    T.textColor(r.text, C.muted)
    r.text:SetText(e.text)
  elseif e.kind == "incoming" then
    r.edit.text:SetText("Look")
    r.edit:ClearAllPoints()
    r.edit:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.edit:Show()
    r.text:SetPoint("LEFT", r, "LEFT", 8, 0)
    r.text:SetPoint("RIGHT", r.edit, "LEFT", -4, 0)
    T.textColor(r.text, C.questCan)
    r.text:SetText(safe(e.item.from) .. ": " .. safe(e.item.name))
    if S.mode == "incoming" and S.incoming == e.item.id then T.color(r.bg, C.title, 0.15) end
  else
    local m = e.entry
    if T.setTexture(r.icon, m.icon or QUESTION) == "failed" then T.setTexture(r.icon, QUESTION) end
    r.drag:Show()
    r.edit.text:SetText("Edit")
    r.edit:ClearAllPoints()
    r.edit:SetPoint("RIGHT", r.send, "LEFT", -2, 0)
    r.edit:Show(); r.send:Show(); r.del:Show()
    r.text:SetPoint("LEFT", r.drag, "RIGHT", 4, 0)
    r.text:SetPoint("RIGHT", r.edit, "LEFT", -4, 0)
    T.textColor(r.text, C.text)
    r.text:SetText(safe(m.name))
    if isEditing(m) then T.color(r.bg, C.title, 0.15) end
  end
  r:Show()
end

local function drawList()
  local list = MacroWindow.listEntries()
  local first, last = ns.PanelLogic.window(#list, listOffset, LIST_ROWS)
  listOffset = first - 1
  for i = 1, LIST_ROWS do
    local r, e = listRows[i], list[first + i - 1]
    if e and first + i - 1 <= last then fillListRow(r, e) else r.tcEntry = nil; r:Hide() end
  end
  listHint:SetText(#list > LIST_ROWS and ("Scroll for more (" .. first .. "-" .. last .. " of " .. #list .. ")") or "")
end

function MacroWindow.scrollList(delta)
  listOffset = listOffset - (tonumber(delta) or 0)
  if frame then drawList() end
end

------------------------------------------------------------------------------------------------------- preview
-- The bottom part: name, scope, text, explanation, count, problems, buttons. Drawn on every change.
local function drawPreview()
  if not frame then return end
  local spec = P.currentSpec()
  if not (nameBox.HasFocus and nameBox:HasFocus()) and nameBox:GetText() ~= S.name then nameBox:SetText(S.name) end
  local recipe = R.get(S.recipe)
  if S.mode == "incoming" then
    scopeButton:Hide()
  else
    scopeButton.text:SetText(S.scope == "account" and "For all my characters" or "For this character")
    scopeButton:SetAlpha(S.mode == "edit" and 0.5 or 1)
    scopeButton:Show()
  end
  local text = L.text(spec)
  textFs:SetText(text == "" and "|cff9a8f70(empty)|r" or safe(text))
  local n = #text
  countFs:SetText(n .. " of " .. L.MAX_BODY)
  T.textColor(countFs, n > L.MAX_BODY and RED or C.muted)
  explainFs:SetText(safe(table.concat(L.explain(spec, { formName = P.formName }), " ")))
  local lines = {}
  local problems = L.check(spec)
  for _, p in ipairs(problems) do
    lines[#lines + 1] = (p.block and "|cffff6060" or "|cffffcc66") .. safe(p.text) .. "|r"
  end
  if S.mode == "incoming" then
    local unknown = ns.Macros.unknownSpells(spec)
    for _, name in ipairs(unknown or {}) do
      lines[#lines + 1] = "|cffffcc66This character doesn't know " .. safe(name) .. " (or it's an item).|r"
    end
  elseif recipe and recipe.paste and not S.custom then
    local _, fixes, warnings = L.clean(S.paste)
    for _, f in ipairs(fixes) do lines[#lines + 1] = "|cff40e060Fixed: " .. safe(f) .. "|r" end
    for _, w in ipairs(warnings) do -- ("does not start with / or #" is already in the problems above)
      if not w:find("does not start with / or #", 1, true) then lines[#lines + 1] = "|cffffcc66" .. safe(w) .. "|r" end
    end
  end
  problemsFs:SetText(table.concat(lines, "\n"))
  local label = S.mode == "incoming" and "Add it" or S.mode == "edit" and "Save changes" or "Create macro"
  mainButton.text:SetText(label)
  local blocked = L.blocking(problems)
  mainButton:SetEnabled(not blocked)
  mainButton:SetAlpha(blocked and 0.5 or 1)
  if S.mode == "incoming" then noThanks:Show(); detailsButton:Hide()
  else
    noThanks:Hide()
    if S.custom then detailsButton:Hide() else detailsButton:Show() end
  end
  if ns.Macros.inFight() and S.status == "" then
    statusFs:SetText("You are in a fight: macros can be made or changed after it.")
    T.textColor(statusFs, YELLOW)
  else
    statusFs:SetText(safe(S.status))
    T.textColor(statusFs, S.statusColor or C.muted)
  end
end
P.drawPreview = drawPreview

local function drawTop()
  local recipe = R.get(S.recipe)
  if S.mode == "incoming" then
    local item = ns.MacroShare.get(S.incoming)
    stepLabel:Hide(); recipeButton:Hide(); recipeDesc:Hide()
    fromFs:SetText(item and ("From " .. safe(item.from) .. ": " .. safe(item.name)) or "")
    fromFs:Show()
    title:SetText("Macro maker: a macro from a friend")
    return
  end
  fromFs:Hide()
  stepLabel:Show(); recipeButton:Show(); recipeDesc:Show()
  if S.custom then
    recipeButton.text:SetText("Build my own")
    recipeDesc:SetText(S.mode == "edit" and "Change it line by line. Every choice is from a list."
      or R.get("custom").desc)
  else
    recipeButton.text:SetText((recipe and recipe.label or "?") .. "  (change)")
    recipeDesc:SetText(recipe and recipe.desc or "")
  end
  if S.mode == "edit" and S.orig then title:SetText("Macro maker: changing " .. safe(S.orig.name))
  else title:SetText("Macro maker: a new macro") end
end

local function draw()
  if not frame then return end
  drawTop()
  drawList()
  if P.drawForm then P.drawForm() end
  drawPreview()
end
P.draw = draw

------------------------------------------------------------------------------------------------------- frame
local function build()
  frame = T.frame("Frame", "TwizCrewMacros", UIParent)
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
  frame:SetFrameStrata("DIALOG")
  frame:SetMovable(true)
  frame:EnableMouse(true)
  if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
  if frame.RegisterForDrag then frame:RegisterForDrag("LeftButton") end
  script(frame, "OnDragStart", function(self) self:StartMoving() end)
  script(frame, "OnDragStop", function(self) self:StopMovingOrSizing() end)
  T.skin(frame, "window", { alpha = 0.97 })
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "TwizCrewMacros") end -- Escape closes it
  script(frame, "OnHide", function()
    isOpen = false
    if P.closePopovers then P.closePopovers() end
    if confirmBox then confirmBox:Hide() end
  end)
  P.frame = frame

  title = T.readable(T.text(frame, T.FONT.normal, C.title), 2)
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -12)
  local close = Widgets.button(frame, "Close", function() MacroWindow.close() end, nil, FEATURE)
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -10)

  -- left: my macros
  local mine = T.text(frame, T.FONT.normal, C.title)
  mine:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -40)
  mine:SetText("My macros")
  newButton = Widgets.button(frame, "New macro", function() MacroWindow.new() end, nil, FEATURE, "macroNew")
  newButton:SetSize(96, 20)
  newButton:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + LEFT_W - 96, -38)
  listRows = {}
  for i = 1, LIST_ROWS do listRows[i] = newListRow(i) end
  listHint = T.text(frame, T.FONT.small, C.muted)
  listHint:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(LIST_TOP + LIST_ROWS * ROW_H + 4))
  local drag = T.text(frame, T.FONT.small, C.muted)
  drag:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, 14)
  drag:SetWidth(LEFT_W)
  drag:SetJustifyH("LEFT")
  drag:SetText("Drag an icon to your bars. TwizCrew never puts anything there itself.")
  local line = frame:CreateTexture(nil, "ARTWORK")
  line:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_X - 8, -38)
  line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", RIGHT_X - 8, 12)
  line:SetWidth(1)
  T.color(line, C.line, 1)

  -- right, top: the recipe
  stepLabel = T.text(frame, T.FONT.normal, C.title)
  stepLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_X, -40)
  stepLabel:SetText("1. Pick a recipe")
  recipeButton = Widgets.button(frame, "Smart enemy spell", function() P.openRecipes() end, nil, FEATURE,
    "macroRecipe")
  recipeButton:SetSize(260, 22)
  recipeButton:SetPoint("LEFT", stepLabel, "RIGHT", 10, 0)
  recipeDesc = T.text(frame, T.FONT.small, C.muted)
  recipeDesc:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_X, -66)
  recipeDesc:SetWidth(RIGHT_W)
  recipeDesc:SetJustifyH("LEFT")
  fromFs = T.text(frame, T.FONT.normal, C.questCan)
  fromFs:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_X, -40)
  fromFs:SetWidth(RIGHT_W)
  fromFs:SetJustifyH("LEFT")
  fromFs:Hide()

  -- step 2 (the form): UI/MacroForms.lua, between FORM_TOP and the preview
  if P.buildForm then P.buildForm(frame) end

  -- right, bottom: the macro
  local y = -(P.FORM_TOP + P.FORM_ROWS * P.FORM_ROW + 10)
  local nameLabel = T.text(frame, T.FONT.small, C.title)
  nameLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_X, y - 4)
  nameLabel:SetText("Name")
  nameBox = T.frame("EditBox", nil, frame)
  nameBox:SetSize(150, 22)
  nameBox:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_X + 44, y)
  T.paint(nameBox, C.row, 1, C.buttonBorder, 1)
  nameBox:SetAutoFocus(false)
  if nameBox.SetFontObject then nameBox:SetFontObject(T.FONT.small) end
  if nameBox.SetTextInsets then nameBox:SetTextInsets(5, 5, 0, 0) end
  if nameBox.SetMaxLetters then nameBox:SetMaxLetters(L.MAX_NAME) end
  script(nameBox, "OnTextChanged", function(self, userInput)
    if not userInput then return end
    S.name, S.nameTouched = self:GetText() or "", true
    drawPreview()
  end)
  script(nameBox, "OnEnterPressed", function(self) self:ClearFocus() end)
  script(nameBox, "OnEscapePressed", function(self) self:ClearFocus() end)
  Widgets.helpTip(nameBox, "macroName", FEATURE)
  scopeButton = Widgets.button(frame, "For this character", function() MacroWindow.toggleScope() end, nil, FEATURE,
    "macroScope")
  scopeButton:SetSize(160, 22)
  scopeButton:SetPoint("LEFT", nameBox, "RIGHT", 10, 0)
  countFs = T.text(frame, T.FONT.small, C.muted)
  countFs:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, y - 4)
  local countHover = CreateFrame("Frame", nil, frame)
  countHover:SetSize(90, 18)
  countHover:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, y - 2)
  Widgets.helpTip(countHover, "macroCount", FEATURE)

  textBox = T.frame("Frame", nil, frame)
  textBox:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_X, y - 28)
  textBox:SetSize(RIGHT_W, 96)
  T.paint(textBox, C.backdrop, 0.9, C.rowBorder, 1)
  textFs = T.text(textBox, T.FONT.small, C.white)
  textFs:SetPoint("TOPLEFT", textBox, "TOPLEFT", 6, -5)
  textFs:SetPoint("BOTTOMRIGHT", textBox, "BOTTOMRIGHT", -6, 5)
  textFs:SetJustifyH("LEFT")
  if textFs.SetJustifyV then textFs:SetJustifyV("TOP") end
  if textFs.SetNonSpaceWrap then textFs:SetNonSpaceWrap(true) end

  explainFs = T.text(frame, T.FONT.small, C.text)
  explainFs:SetPoint("TOPLEFT", textBox, "BOTTOMLEFT", 0, -6)
  explainFs:SetSize(RIGHT_W, 54)
  explainFs:SetJustifyH("LEFT")
  if explainFs.SetJustifyV then explainFs:SetJustifyV("TOP") end
  local explainHover = CreateFrame("Frame", nil, frame)
  explainHover:SetAllPoints(explainFs)
  Widgets.addTip(explainHover, "What it does", function() return explainFs:GetText() end, FEATURE)

  problemsFs = T.text(frame, T.FONT.small, C.text)
  problemsFs:SetPoint("TOPLEFT", explainFs, "BOTTOMLEFT", 0, -4)
  problemsFs:SetSize(RIGHT_W, 38)
  problemsFs:SetJustifyH("LEFT")
  if problemsFs.SetJustifyV then problemsFs:SetJustifyV("TOP") end
  local problemsHover = CreateFrame("Frame", nil, frame)
  problemsHover:SetAllPoints(problemsFs)
  Widgets.addTip(problemsHover, function() return problemsFs:GetText() ~= "" and "Check" or nil end,
    function() return problemsFs:GetText() end, FEATURE)

  mainButton = Widgets.button(frame, "Create macro", function() MacroWindow.press() end, nil, FEATURE)
  mainButton:SetSize(130, 22)
  mainButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, 10)
  detailsButton = Widgets.button(frame, "Change the details", function() MacroWindow.changeDetails() end, nil, FEATURE,
    "macroDetails")
  detailsButton:SetSize(140, 22)
  detailsButton:SetPoint("RIGHT", mainButton, "LEFT", -6, 0)
  noThanks = Widgets.button(frame, "No thanks", function() MacroWindow.noThanks() end, nil, FEATURE)
  noThanks:SetSize(90, 22)
  noThanks:SetPoint("RIGHT", mainButton, "LEFT", -6, 0)
  noThanks:Hide()
  statusFs = T.text(frame, T.FONT.small, C.muted)
  statusFs:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", RIGHT_X, 14)
  statusFs:SetPoint("RIGHT", detailsButton, "LEFT", -8, 0)
  statusFs:SetJustifyH("LEFT")
  if statusFs.SetWordWrap then statusFs:SetWordWrap(false) end
  local statusHover = CreateFrame("Frame", nil, frame)
  statusHover:SetAllPoints(statusFs)
  Widgets.addTip(statusHover, function() return S.status ~= "" and "Macro maker" or nil end,
    function() return safe(S.status) end, FEATURE)
  frame:Hide()
end

------------------------------------------------------------------------------------------------------- Escape
-- The game's Escape hides every shown frame named in UISpecialFrames at once. So while a small window of ours is open
-- over this one (the spell picker, the recipe list, "Delete the macro?"), this window is taken off that list: one
-- Escape closes the small one, the next closes this one. It goes back on the list a moment after the small one closed
-- (not at once: the game may be walking the list right then).
local popovers = {}
local function specialIndex(name)
  if type(UISpecialFrames) ~= "table" then return nil end
  for i, n in ipairs(UISpecialFrames) do if n == name then return i end end
end
function P.popoverShown()
  for _, f in ipairs(popovers) do if f:IsShown() then return true end end
  return false
end
function P.popoversChanged()
  if type(UISpecialFrames) ~= "table" then return end
  if P.popoverShown() then
    local i = specialIndex("TwizCrewMacros")
    if i then table.remove(UISpecialFrames, i) end
    return
  end
  local function back()
    if not P.popoverShown() and not specialIndex("TwizCrewMacros") then table.insert(UISpecialFrames, "TwizCrewMacros") end
  end
  if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Log.safe(FEATURE, back) end) else back() end
end
-- A small window over this one (it must be named in UISpecialFrames itself).
function P.addPopover(f)
  popovers[#popovers + 1] = f
  script(f, "OnShow", P.popoversChanged)
  script(f, "OnHide", P.popoversChanged)
end

------------------------------------------------------------------------------------------------------- confirm
local function buildConfirm()
  confirmBox = T.frame("Frame", "TwizCrewMacroConfirm", UIParent)
  confirmBox:SetSize(320, 96)
  confirmBox:SetPoint("CENTER", frame, "CENTER", 0, 40)
  confirmBox:SetFrameStrata("FULLSCREEN_DIALOG")
  confirmBox:EnableMouse(true)
  T.skin(confirmBox, "window", { alpha = 0.98 })
  confirmBox.text = T.text(confirmBox, T.FONT.small, C.text)
  confirmBox.text:SetPoint("TOPLEFT", confirmBox, "TOPLEFT", 14, -14)
  confirmBox.text:SetWidth(292)
  confirmBox.text:SetJustifyH("LEFT")
  local yes = Widgets.button(confirmBox, "Delete", function() MacroWindow.confirmDelete() end, "danger", FEATURE)
  yes:SetSize(90, 22)
  yes:SetPoint("BOTTOMRIGHT", confirmBox, "BOTTOMRIGHT", -14, 12)
  local no = Widgets.button(confirmBox, "Keep it", function() confirmBox:Hide() end, nil, FEATURE)
  no:SetSize(90, 22)
  no:SetPoint("RIGHT", yes, "LEFT", -6, 0)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "TwizCrewMacroConfirm") end
  confirmBox:Hide()
  P.addPopover(confirmBox)
end

------------------------------------------------------------------------------------------------------- actions
-- A fresh new macro on this recipe (the values start over).
function MacroWindow.pickRecipe(id)
  local recipe = R.get(id)
  if not recipe then return false end
  if S.mode == "incoming" then S.mode, S.incoming = "new", nil end
  if recipe.custom then
    -- (changing a macro: the line editor takes what the window shows; a new one starts empty)
    if S.mode == "edit" then
      if not S.custom then
        local spec = P.currentSpec()
        spec.recipe, spec.values = nil, nil
        S.spec = L.copy(spec)
      end
    else
      S.spec = { tooltip = "auto", lines = {} }
    end
    S.custom = true
  else
    S.custom, S.spec = false, nil
  end
  S.recipe, S.values = id, R.defaults(recipe)
  if recipe.paste then S.paste = "" end
  if S.mode ~= "edit" then S.nameTouched = false; S.name = "" end
  if P.resetForm then P.resetForm() end
  P.say("")
  draw()
  return true
end

function MacroWindow.new()
  S.mode, S.orig, S.incoming = "new", nil, nil
  S.scope = "char"
  S.custom, S.spec = false, nil
  MacroWindow.pickRecipe(S.recipe ~= "custom" and S.recipe or "enemy")
end

-- One answer of the recipe's form.
function MacroWindow.setValue(key, value)
  S.values = S.values or {}
  S.values[key] = value
  draw()
end

function MacroWindow.setName(text)
  S.name, S.nameTouched = tostring(text or ""), true
  draw()
end

function MacroWindow.toggleScope()
  if S.mode == "edit" then
    P.say("A macro can't move between this character and all characters. Make a new one instead.", YELLOW)
    return false
  end
  S.scope = S.scope == "account" and "char" or "account"
  drawPreview()
  return true
end

function MacroWindow.setPaste(text)
  S.paste = tostring(text or "")
  drawPreview()
end

-- "Change the details": the same macro in the line editor.
function MacroWindow.changeDetails()
  local spec = P.currentSpec()
  spec.recipe, spec.values = nil, nil
  S.custom, S.spec = true, L.copy(spec)
  S.name, S.nameTouched = spec.name or "", true
  if P.resetForm then P.resetForm() end
  draw()
end

-- The game keeps each list in name order, so the macro the window is changing can move to another slot when another
-- macro is made, renamed or deleted: follow it when exactly one macro still has its name and text (else Save refuses
-- with "Your macro list changed").
function P.followOrig()
  local o = S.mode == "edit" and S.orig
  if not o or ns.Macros.confirm(o) then return end
  local found
  for _, e in ipairs(ns.Macros.list()[o.scope == "account" and "account" or "char"]) do
    if e.name == o.name and e.body == o.body then
      if found then return end -- (two the same: can't tell which)
      found = e
    end
  end
  if found then S.orig = ns.Macros.ref(found) end
end

-- The action a row's macro was clicked for: its slot must still hold what the row showed (several macros may share a
-- name). Else the line "Your macro list changed. Look again." and a fresh list.
local function checked(ref)
  local e, why = ns.Macros.confirm(ref)
  if not e then P.say(why, RED); draw() end
  return e
end

-- Opens an existing macro (a row's entry, or { scope, name, index, body }): its spec when the builder made it and
-- nobody changed its text, else its text read back.
function MacroWindow.edit(ref)
  local e = checked(ref)
  if not e then return false end
  local spec = ns.Macros.specFor(e)
  S.mode, S.orig, S.incoming = "edit", ns.Macros.ref(e), nil
  S.scope, S.name, S.nameTouched = e.scope, e.name, true
  local recipe = spec.recipe and R.get(spec.recipe)
  if recipe and not recipe.custom and not recipe.paste and type(spec.values) == "table" then
    S.custom, S.spec, S.recipe, S.values = false, nil, recipe.id, L.copy(spec.values)
  else
    S.custom, S.spec, S.recipe = true, spec, "custom"
  end
  if P.resetForm then P.resetForm() end
  P.say("")
  draw()
  return true
end

-- A free name like "Name 2" when "Name" is taken (for a friend's macro).
local function freeName(scope, name)
  if not name:find("%S") or not ns.Macros.find(scope, name) then return name end
  for n = 2, 9 do
    local try = ns.Util.truncateUTF8(name, L.MAX_NAME - 2) .. " " .. n
    if not ns.Macros.find(scope, try) then return try end
  end
  return name
end

-- The main button: Create macro, Save changes or (a friend's macro) Add it.
function MacroWindow.press()
  local spec = P.currentSpec()
  if S.mode == "incoming" then
    local id = S.incoming
    spec.name = freeName("char", L.cleanName(spec.name))
    local ok, made = ns.Macros.create(spec)
    if not ok then P.say(made, RED); drawPreview(); return false end
    ns.MacroShare.drop(id)
    S.mode, S.orig, S.incoming = "edit", ns.Macros.ref(made), nil
    S.custom, S.spec, S.recipe, S.name, S.nameTouched = true, L.copy(spec), "custom", spec.name, true
    if P.resetForm then P.resetForm() end
    P.say("Added " .. spec.name .. ". Drag its icon (left) to a bar.", GOLD)
    draw()
    return true
  end
  if S.mode == "edit" then
    local ok, now = ns.Macros.save(S.orig, spec)
    if not ok then
      P.say(now, RED)
      if now == ns.Macros.CHANGED then draw() else drawPreview() end
      return false
    end
    S.orig, S.name = ns.Macros.ref(now), spec.name
    P.say("Saved. It stays where it is on your bars.", GOLD)
    draw()
    return true
  end
  local ok, made = ns.Macros.create(spec)
  if not ok then P.say(made, RED); drawPreview(); return false end
  S.mode, S.orig = "edit", ns.Macros.ref(made)
  S.name, S.nameTouched = spec.name, true
  if S.custom then S.spec = L.copy(spec) end
  P.say("Made " .. spec.name .. ". Drag its icon (left) to a bar.", GOLD)
  draw()
  return true
end

function MacroWindow.noThanks()
  if S.incoming then ns.MacroShare.drop(S.incoming) end
  MacroWindow.new()
  P.say("Left it out. Nothing was made.")
  drawPreview()
end

function MacroWindow.pickup(ref)
  local ok, why = ns.Macros.pickup(ref)
  if not ok then
    P.say(why, RED)
    if why == ns.Macros.CHANGED then draw() else drawPreview() end
    return false
  end
  P.say("Now drop it on a bar.", GOLD)
  drawPreview()
  return true
end

local pendingDelete
function MacroWindow.askDelete(ref)
  if ns.Macros.inFight() then P.say(ns.Macros.FIGHT, RED); drawPreview(); return false end
  local e = checked(ref)
  if not e then return false end
  if not confirmBox then buildConfirm() end
  pendingDelete = ns.Macros.ref(e)
  local shown = e.name:find("%S") and e.name or "with no name"
  confirmBox.text:SetText("Delete the macro " .. safe(shown) .. " (" .. sideLabel(e.scope) .. ")? It also goes "
    .. "from your bars.")
  confirmBox:Show()
  P.popoversChanged()
  if confirmBox.Raise then confirmBox:Raise() end
  return true
end

function MacroWindow.confirmDelete()
  if confirmBox then confirmBox:Hide(); P.popoversChanged() end
  local d = pendingDelete
  pendingDelete = nil
  if not d then return false end
  local ok, why = ns.Macros.delete(d)
  if not ok then P.say(why, RED); draw(); return false end
  if S.mode == "edit" and S.orig and S.orig.index == d.index and S.orig.name == d.name then
    MacroWindow.new()
  else
    P.followOrig()
  end
  P.say("Deleted " .. d.name .. ".", GOLD)
  draw()
  return true
end

-- Send: a menu of guild mates online with TwizCrew.
function MacroWindow.chooseFriend(anchor, ref)
  local friends = ns.MacroShare.friends()
  if #friends == 0 then
    P.say("Nobody in your guild with TwizCrew is online right now.", YELLOW)
    drawPreview()
    return
  end
  local items = {}
  for i = 1, math.min(#friends, 15) do
    local friend = friends[i]
    items[#items + 1] = { label = "Send to " .. friend, onClick = function() MacroWindow.send(ref, friend) end }
  end
  Widgets.menu(anchor, items)
end

function MacroWindow.send(ref, friend)
  local e = checked(ref)
  if not e then return false end
  local ok, why = ns.MacroShare.send(friend, e.name, e.body)
  if ok then P.say("Sent " .. e.name .. " to " .. friend .. ". They see it first and choose.", GOLD)
  else P.say(why, RED) end
  drawPreview()
  return ok
end

-- A friend's macro (the pop-up's click, or Look in the list).
function MacroWindow.openIncoming(id)
  if not ns.Modules.isEnabled(FEATURE) then return false end
  local item = ns.MacroShare.get(id)
  if not item then print("TwizCrew: that macro is no longer waiting."); return false end
  if not frame then build() end
  S.mode, S.incoming, S.orig = "incoming", id, nil
  S.custom, S.spec = false, nil
  S.name, S.nameTouched, S.scope = item.name, true, "char"
  if P.resetForm then P.resetForm() end
  P.say("Nothing is made until you click Add it.")
  isOpen = true
  draw()
  frame:Show()
  if frame.Raise then frame:Raise() end
  return true
end

function MacroWindow.open()
  if not frame then build() end
  ns.Macros.prune() -- (specs of macros renamed or deleted outside TwizCrew)
  if not S.values and not S.custom then
    S.values = R.defaults(R.get(S.recipe))
  end
  isOpen = true
  draw()
  frame:Show()
  if frame.Raise then frame:Raise() end
  return true
end

function MacroWindow.close()
  isOpen = false
  if frame then frame:Hide() end
end

function MacroWindow.toggle()
  if isOpen then MacroWindow.close() else ns.Macros.open() end
end

function MacroWindow.isShown() return isOpen end

-- Something changed (the game's macro list, a fight began or ended, a friend's macro came): redraw when open.
function MacroWindow.refresh()
  if isOpen and frame then
    P.followOrig()
    draw()
  end
end

-- What the window is working on: mode "new" | "edit" | "incoming"; orig = { scope, name } (edit); incoming (an
-- inbox id); recipe; values (the recipe's answers); custom (the line editor) with spec; name; scope; paste.
MacroWindow.state = S

-- Test hooks.
function MacroWindow.previewForTest()
  if not frame then return nil end
  return { text = L.text(P.currentSpec()), shown = plain(textFs:GetText()), explain = explainFs:GetText(),
    count = countFs:GetText(), problems = plain(problemsFs:GetText()), status = plain(statusFs:GetText()),
    button = mainButton.text:GetText(), enabled = mainButton:IsEnabled(), title = title:GetText(),
    scope = scopeButton.text:GetText(), name = nameBox:GetText() }
end
function MacroWindow.listForTest()
  local out = {}
  if not listRows then return out end
  for i = 1, LIST_ROWS do
    local r = listRows[i]
    if r:IsShown() and rawget(r, "tcEntry") then out[#out + 1] = plain(r.text:GetText()) end
  end
  return out
end
function MacroWindow.listRowForTest(i) return listRows and listRows[i] end
function MacroWindow.confirmForTest() return confirmBox end
function MacroWindow.frameForTest() return frame end
function MacroWindow.nameBoxForTest() return nameBox end
