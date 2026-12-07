-- The Macro maker window's step 2 (part of UI/MacroWindow.lua, shared names on ns.MacroWindow._): the recipe's form
-- (Tools/MacroRecipes.lua fields), the paste box, and "Build my own", the line editor: one row per line (its kind,
-- Up, Down, X), a cast line's rules ("If [who] [conditions] cast [spell]"), Add a rule, Add a line. Every choice is
-- from a menu or a tick box; "My own text" is the only typing (besides the name and the spell search). Also the
-- recipe list and the spell picker (the character's spells, the pet's while it is out, a typed name, the trinkets).
local _, ns = ...

local MacroWindow = ns.MacroWindow
local P = MacroWindow._
local S = P.S

local FEATURE = "macros"
local T, Widgets = ns.Theme, ns.Widgets
local C = T.COLOR
local L, R = ns.MacroLogic, ns.MacroRecipes
local safe, script = P.safe, P.script

local CHECK = "Interface\\Buttons\\UI-CheckBox-"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local BUTTONS = 5 -- buttons per form row

local area, rows, hint, pasteBox, pasteLabel
local formOffset = 0
local picker, recipeList

local function checkBox(parent)
  local b = CreateFrame("CheckButton", nil, parent)
  b:SetSize(20, 20)
  b:SetNormalTexture(CHECK .. "Up")
  b:SetPushedTexture(CHECK .. "Down")
  b:SetHighlightTexture(CHECK .. "Highlight", "ADD")
  b:SetCheckedTexture(CHECK .. "Check")
  return b
end

-------------------------------------------------------------------------------------------------------- words
local ARG_LABEL = { stance = { "I'm in %s", "I'm not in %s" }, mod = { "I hold %s", "I don't hold %s" },
  worn = { "I'm wearing %s", "I'm not wearing %s" } }

local function argName(row, arg)
  if row.arg == "form" then
    if arg == "0" then return "no form" end
    return P.formName(tonumber(arg)) or ("form " .. tostring(arg))
  elseif row.arg == "key" then
    for _, k in ipairs(L.KEYS) do if k.id == arg then return k.label end end
  end
  return tostring(arg)
end

-- A condition in the menus' words ("is an enemy", "I'm in Cat Form").
function P.condLabel(c)
  local row = c and L.COND[c.id]
  if not row then return "?" end
  if row.arg and c.arg and ARG_LABEL[row.id] then
    return ARG_LABEL[row.id][c.no and 2 or 1]:format(argName(row, c.arg))
  end
  return c.no and row.notLabel or row.label
end

local function condsLabel(conds)
  if not conds or #conds == 0 then return "always" end
  local out = {}
  for _, c in ipairs(conds) do out[#out + 1] = P.condLabel(c) end
  return table.concat(out, ", ")
end

local function unitLabel(u) return u and L.UNIT[u] and L.UNIT[u].label or L.NORMAL_LABEL end

local function spellLabel(s, empty)
  if s == nil or s == "" then return empty or "Pick a spell..." end
  if s == "13" then return "Top trinket" end
  if s == "14" then return "Bottom trinket" end
  local name, rank = L.splitRank(s)
  return safe(name) .. (rank and (" (Rank " .. rank .. ")") or "")
end

-------------------------------------------------------------------------------------------------------- menus
local function menu(anchor, items) Widgets.menu(anchor, items) end

-- The arg of a condition: a form, a key, an item type. onPick(arg).
local function argMenu(anchor, row, onPick)
  local items = {}
  if row.arg == "form" then
    for _, f in ipairs(ns.Macros.forms()) do
      items[#items + 1] = { label = f.name, icon = type(f.icon) == "string" and f.icon or nil,
        onClick = function() onPick(tostring(f.index)) end }
    end
    if #items == 0 then
      for i = 1, 6 do items[#items + 1] = { label = "Form " .. i, onClick = function() onPick(tostring(i)) end } end
    end
    items[#items + 1] = { label = "No form", onClick = function() onPick("0") end }
  elseif row.arg == "key" then
    items[1] = { label = "Any key (Shift, Ctrl or Alt)", onClick = function() onPick(nil) end }
    for _, k in ipairs(L.KEYS) do items[#items + 1] = { label = k.label, onClick = function() onPick(k.id) end } end
  else
    for _, t in ipairs(L.ITEM_TYPES) do items[#items + 1] = { label = t, onClick = function() onPick(t) end } end
  end
  menu(anchor, items)
end

-- Every condition to add. unit: the ones about the rule's "who" too. onPick(cond).
function P.addCondMenu(anchor, unit, onPick)
  local items = {}
  for _, row in ipairs(L.CONDITIONS) do
    if unit or not row.unit then
      items[#items + 1] = { label = row.label, onClick = function()
        if row.arg then
          argMenu(anchor, row, function(arg) onPick(L.cond(row.id, false, arg)) end)
        else
          onPick(L.cond(row.id))
        end
      end }
    end
  end
  menu(anchor, items)
end

-- One condition: turn it around or remove it. onChange(cond | nil).
local function oneCondMenu(anchor, c, onChange, canRemove)
  local flipped = L.copy(c)
  flipped.no = (not c.no) or nil
  local items = { { label = "Turn it around: " .. P.condLabel(flipped), onClick = function() onChange(flipped) end } }
  local row = L.COND[c.id]
  if row and row.arg then
    items[#items + 1] = { label = "Pick another", onClick = function()
      argMenu(anchor, row, function(arg) local n = L.copy(c); n.arg = arg; onChange(n) end)
    end }
  end
  if canRemove ~= false then items[#items + 1] = { label = "Remove it", onClick = function() onChange(nil) end } end
  menu(anchor, items)
end

-------------------------------------------------------------------------------------------------- spell picker
local PICK_ROWS = 12
local pickFn, pickOffset, pickRank = nil, 0, false
local pickList = {}

local function filtered()
  local q = picker and picker.search:GetText() or ""
  q = q:lower()
  local out = {}
  for _, s in ipairs(pickList) do
    if q == "" or s.name:lower():find(q, 1, true) then out[#out + 1] = s end
  end
  return out
end

local function drawPicker()
  local list = filtered()
  local first, last = ns.PanelLogic.window(#list, pickOffset, PICK_ROWS)
  pickOffset = first - 1
  for i = 1, PICK_ROWS do
    local r, s = picker.rows[i], list[first + i - 1]
    if s and first + i - 1 <= last then
      r.tcSpell = s
      if T.setTexture(r.icon, s.icon or QUESTION) == "failed" then T.setTexture(r.icon, QUESTION) end
      r.text:SetText(safe(s.name) .. (s.pet and " |cff9a8f70(pet)|r" or "")
        .. (s.rank and ("  |cff9a8f70Rank " .. s.rank .. "|r") or ""))
      r:Show()
    else
      r.tcSpell = nil
      r:Hide()
    end
  end
  if #pickList == 0 then picker.note:SetText("Your spellbook can't be read here. Type a name below.")
  elseif #list == 0 then picker.note:SetText("No spell has those letters.")
  else picker.note:SetText(#list > PICK_ROWS and ("Scroll for more (" .. first .. "-" .. last .. " of " .. #list
    .. ")") or "") end
  picker.rankBox:SetChecked(pickRank)
end

local function pickValue(value, item)
  local fn = pickFn
  picker:Hide()
  P.popoversChanged()
  if fn and value and value ~= "" then fn(value, item and true or nil) end
end

local function pickSpellRow(r)
  local s = rawget(r, "tcSpell")
  if not s then return end
  if pickRank and s.rank and s.rank > 1 then
    local items = { { label = s.name .. " (the best rank)", onClick = function() pickValue(s.name) end } }
    for n = s.rank, 1, -1 do
      items[#items + 1] = { label = "Rank " .. n, onClick = function() pickValue(L.spellText(s.name, n)) end }
    end
    menu(r, items)
    return
  end
  pickValue(s.name)
end

local function buildPicker()
  picker = T.frame("Frame", "TwizCrewMacroPicker", UIParent)
  picker:SetSize(300, 470)
  picker:SetPoint("TOPLEFT", P.frame, "TOPLEFT", 6, -34)
  picker:SetFrameStrata("FULLSCREEN_DIALOG")
  picker:EnableMouse(true)
  T.skin(picker, "window", { alpha = 0.99 })
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "TwizCrewMacroPicker") end
  local title = T.text(picker, T.FONT.normal, C.title)
  title:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -12)
  title:SetText("Pick a spell")
  local close = Widgets.button(picker, "Close", function() picker:Hide() end, nil, FEATURE)
  close:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -10, -8)
  local find = T.text(picker, T.FONT.small, C.text)
  find:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -42)
  find:SetText("Find:")
  picker.search = T.frame("EditBox", nil, picker)
  picker.search:SetSize(230, 20)
  picker.search:SetPoint("TOPLEFT", picker, "TOPLEFT", 52, -38)
  T.paint(picker.search, C.row, 1, C.buttonBorder, 1)
  picker.search:SetAutoFocus(false)
  if picker.search.SetFontObject then picker.search:SetFontObject(T.FONT.small) end
  if picker.search.SetTextInsets then picker.search:SetTextInsets(5, 5, 0, 0) end
  script(picker.search, "OnTextChanged", function() pickOffset = 0; drawPicker() end)
  script(picker.search, "OnEscapePressed", function(self) self:ClearFocus() end)
  picker.rankBox = checkBox(picker)
  picker.rankBox:SetPoint("TOPLEFT", picker, "TOPLEFT", 10, -62)
  script(picker.rankBox, "OnClick", function() pickRank = not pickRank; drawPicker() end)
  local rankText = T.text(picker, T.FONT.small, C.text)
  rankText:SetPoint("LEFT", picker.rankBox, "RIGHT", 2, 0)
  rankText:SetText("Pick a rank (else it always casts your best one)")
  picker.rows = {}
  for i = 1, PICK_ROWS do
    local r = CreateFrame("Button", nil, picker)
    r:SetSize(276, 22)
    r:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -(86 + (i - 1) * 22))
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(r)
    T.color(hl, C.white, 0.08)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
    T.setCoords(r.icon, 0.08, 0.92, 0.08, 0.92)
    r.text = T.text(r, T.FONT.small, C.text)
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.text:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.text:SetJustifyH("LEFT")
    script(r, "OnClick", function(self) pickSpellRow(self) end)
    if r.EnableMouseWheel then r:EnableMouseWheel(true) end
    script(r, "OnMouseWheel", function(_, delta) pickOffset = pickOffset - (tonumber(delta) or 0); drawPicker() end)
    picker.rows[i] = r
  end
  if picker.EnableMouseWheel then picker:EnableMouseWheel(true) end
  script(picker, "OnMouseWheel", function(_, delta) pickOffset = pickOffset - (tonumber(delta) or 0); drawPicker() end)
  local bottom = 86 + PICK_ROWS * 22
  picker.note = T.text(picker, T.FONT.small, C.muted)
  picker.note:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -(bottom + 2))
  local typeText = T.text(picker, T.FONT.small, C.text)
  typeText:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -(bottom + 24))
  typeText:SetText("Or type a name:")
  picker.typed = T.frame("EditBox", nil, picker)
  picker.typed:SetSize(170, 20)
  picker.typed:SetPoint("TOPLEFT", picker, "TOPLEFT", 112, -(bottom + 20))
  T.paint(picker.typed, C.row, 1, C.buttonBorder, 1)
  picker.typed:SetAutoFocus(false)
  if picker.typed.SetFontObject then picker.typed:SetFontObject(T.FONT.small) end
  if picker.typed.SetTextInsets then picker.typed:SetTextInsets(5, 5, 0, 0) end
  script(picker.typed, "OnEscapePressed", function(self) self:ClearFocus() end)
  local function typed() return ns.Util.trim(picker.typed:GetText() or "") end
  local asSpell = Widgets.button(picker, "It's a spell", function() pickValue(typed()) end, nil, FEATURE)
  asSpell:SetSize(96, 20)
  asSpell:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -(bottom + 46))
  local asItem = Widgets.button(picker, "It's an item", function() pickValue(typed(), true) end, nil, FEATURE,
    "macroItem")
  asItem:SetSize(96, 20)
  asItem:SetPoint("LEFT", asSpell, "RIGHT", 6, 0)
  local top = Widgets.button(picker, "Top trinket", function() pickValue("13", true) end, nil, FEATURE)
  top:SetSize(96, 20)
  top:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -(bottom + 72))
  local bot = Widgets.button(picker, "Bottom trinket", function() pickValue("14", true) end, nil, FEATURE)
  bot:SetSize(110, 20)
  bot:SetPoint("LEFT", top, "RIGHT", 6, 0)
  picker:Hide()
  P.addPopover(picker)
end

-- Opens the spell picker. fn(value, isItem): value as the macro writes it ("Frostbolt", "Frostbolt(Rank 3)", "13").
function P.pickSpell(fn)
  if not picker then buildPicker() end
  if recipeList then recipeList:Hide() end
  pickFn, pickOffset = fn, 0
  pickList = ns.Macros.spells()
  picker.search:SetText("")
  picker.typed:SetText("")
  drawPicker()
  picker:Show()
  P.popoversChanged()
  if picker.Raise then picker:Raise() end
end

-------------------------------------------------------------------------------------------------- recipe list
local RECIPE_ROW = 32

local function buildRecipes()
  recipeList = T.frame("Frame", "TwizCrewMacroRecipes", UIParent)
  recipeList:SetSize(P.RIGHT_W + 10, 40 + #R.LIST * RECIPE_ROW)
  recipeList:SetPoint("TOPLEFT", P.frame, "TOPLEFT", P.RIGHT_X - 5, -34)
  recipeList:SetFrameStrata("FULLSCREEN_DIALOG")
  recipeList:EnableMouse(true)
  T.skin(recipeList, "window", { alpha = 0.99 })
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "TwizCrewMacroRecipes") end
  local title = T.text(recipeList, T.FONT.normal, C.title)
  title:SetPoint("TOPLEFT", recipeList, "TOPLEFT", 12, -12)
  title:SetText("Pick a recipe")
  local close = Widgets.button(recipeList, "Close", function() recipeList:Hide() end, nil, FEATURE)
  close:SetPoint("TOPRIGHT", recipeList, "TOPRIGHT", -10, -8)
  recipeList.rows = {}
  for i, recipe in ipairs(R.LIST) do
    local r = CreateFrame("Button", nil, recipeList)
    r:SetSize(P.RIGHT_W - 14, RECIPE_ROW)
    r:SetPoint("TOPLEFT", recipeList, "TOPLEFT", 12, -(36 + (i - 1) * RECIPE_ROW))
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(r)
    T.color(hl, C.white, 0.08)
    r.label = T.text(r, T.FONT.small, C.title)
    r.label:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -2)
    r.label:SetText(recipe.label)
    r.desc = T.text(r, T.FONT.small, C.muted)
    r.desc:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -16)
    r.desc:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r.desc:SetJustifyH("LEFT")
    if r.desc.SetWordWrap then r.desc:SetWordWrap(false) end
    r.desc:SetText(recipe.desc)
    script(r, "OnClick", function()
      recipeList:Hide()
      P.popoversChanged()
      MacroWindow.pickRecipe(recipe.id)
    end)
    recipeList.rows[i] = r
  end
  recipeList:Hide()
  P.addPopover(recipeList)
end

function P.openRecipes()
  if not recipeList then buildRecipes() end
  if picker then picker:Hide() end
  recipeList:Show()
  P.popoversChanged()
  if recipeList.Raise then recipeList:Raise() end
end

function P.closePopovers()
  if picker then picker:Hide() end
  if recipeList then recipeList:Hide() end
  P.popoversChanged()
  if Widgets.closeMenu then Widgets.closeMenu() end
end

---------------------------------------------------------------------------------------------------- the editor
-- The line editor's actions (also on MacroWindow.editor for tests). i = line number, j = rule number, k = condition.
local E = {}
MacroWindow.editor = E

local function spec() return S.spec end
local function line(i) return S.spec and S.spec.lines[i] end
local function changed() P.draw() end

-- A new line of this kind (from the kind menu); old: the line it replaces (its rules or its text are kept).
local function newLine(kind, old)
  if kind == "cast" or kind == "use" then
    local rules = { L.newRule(nil, {}, "") }
    if old and old.kind == "cast" then rules = old.rules
    elseif old and old.rules and #old.rules > 0 then -- (another kind's rules keep their who and conditions)
      rules = {}
      for _, r in ipairs(old.rules) do rules[#rules + 1] = L.newRule(r.unit, r.conds, "") end
    end
    return { kind = "cast", use = kind == "use" or nil, rules = rules }
  elseif kind == "castsequence" then
    return { kind = "castsequence", reset = { "target", "combat" }, spells = {} }
  elseif kind == "raw" then
    return { kind = "raw", text = old and L.lineText(old) or "/" }
  end
  local rules = {}
  if old and old.rules then
    for _, r in ipairs(old.rules) do rules[#rules + 1] = { unit = r.unit, conds = r.conds } end
  end
  if kind == "stopmacro" and #rules == 0 then rules[1] = L.newRule(nil, { L.cond("combat") }) end
  return { kind = kind, rules = rules }
end

function E.addLine(kind)
  if not spec() then return end
  S.spec.lines[#S.spec.lines + 1] = newLine(kind)
  changed()
end
function E.setKind(i, kind)
  local l = line(i)
  if not l then return end
  S.spec.lines[i] = newLine(kind, l)
  changed()
end
function E.removeLine(i)
  if not line(i) then return end
  table.remove(S.spec.lines, i)
  changed()
end
function E.moveLine(i, d)
  local j = i + d
  if not line(i) or not line(j) then return end
  S.spec.lines[i], S.spec.lines[j] = S.spec.lines[j], S.spec.lines[i]
  changed()
end
function E.addRule(i)
  local l = line(i)
  if not l or not l.rules then return end
  local last = l.rules[#l.rules]
  l.rules[#l.rules + 1] = L.newRule(nil, {}, l.kind == "cast" and (last and last.spell or "") or nil)
  changed()
end
function E.removeRule(i, j)
  local l = line(i)
  if not l or not l.rules or not l.rules[j] then return end
  table.remove(l.rules, j)
  changed()
end
function E.setUnit(i, j, unit)
  local r = line(i) and line(i).rules and line(i).rules[j]
  if not r then return end
  r.unit = unit
  changed()
end
function E.addCond(i, j, c)
  local r = line(i) and line(i).rules and line(i).rules[j]
  if not r or not c then return end
  r.conds = r.conds or {}
  r.conds[#r.conds + 1] = c
  changed()
end
function E.setCond(i, j, k, c)
  local r = line(i) and line(i).rules and line(i).rules[j]
  if not r or not r.conds[k] then return end
  if c then r.conds[k] = c else table.remove(r.conds, k) end
  changed()
end
function E.setSpell(i, j, value, item)
  local l = line(i)
  local r = l and l.rules and l.rules[j]
  if not r then return end
  r.spell, r.rank = L.splitRank(value)
  if item or L.isSlot(value) then l.use = true end
  changed()
end
function E.setRaw(i, text)
  local l = line(i)
  if not l or l.kind ~= "raw" then return end
  l.text = tostring(text or "")
  P.drawPreview()
end
function E.setTooltip(mode, text)
  if not spec() then return end
  S.spec.tooltip, S.spec.tooltipText = mode, mode == "text" and text or nil
  changed()
end
function E.addSequenceSpell(i, value)
  local l = line(i)
  if not l or l.kind ~= "castsequence" or #l.spells >= R.MAX_SEQUENCE then return end
  l.spells[#l.spells + 1] = value
  changed()
end
function E.dropSequenceSpell(i)
  local l = line(i)
  if not l or l.kind ~= "castsequence" then return end
  table.remove(l.spells)
  changed()
end
function E.toggleReset(i, id)
  local l = line(i)
  if not l or l.kind ~= "castsequence" then return end
  local out, found = {}, false
  for _, r in ipairs(l.reset) do
    if r == id or (id == "seconds" and r:match("^%d+$")) then found = true else out[#out + 1] = r end
  end
  if not found then out[#out + 1] = id == "seconds" and "10" or id end
  l.reset = out
  changed()
end

------------------------------------------------------------------------------------------------------- entries
-- The form's rows for what the window shows now: { kind, ... } (see fillRow).
function P.formEntries()
  local out = {}
  if S.mode == "incoming" then
    out[1] = { kind = "note", text = "A guild mate sent you this macro. Read what it does below." }
    out[2] = { kind = "note", text = "Add it puts it on this character only. Nothing is made before you click." }
    return out
  end
  local recipe = R.get(S.recipe)
  if S.custom then
    local sp = S.spec or { lines = {} }
    out[#out + 1] = { kind = "tip" }
    for i, l in ipairs(sp.lines) do
      out[#out + 1] = { kind = "line", i = i }
      if l.kind == "cast" or L.SIMPLE[l.kind] then
        for j in ipairs(l.rules or {}) do out[#out + 1] = { kind = "rule", i = i, j = j } end
        out[#out + 1] = { kind = "addrule", i = i }
      elseif l.kind == "castsequence" then
        out[#out + 1] = { kind = "seqspells", i = i }
        out[#out + 1] = { kind = "seqreset", i = i }
      elseif l.kind == "raw" then
        out[#out + 1] = { kind = "raw", i = i }
      end
    end
    out[#out + 1] = { kind = "addline" }
    return out
  end
  if not recipe or recipe.paste then return out end
  local v = S.values or {}
  for _, f in ipairs(R.fields(recipe, v)) do
    if f.kind == "branches" then
      local list = v[f.key] or {}
      for j in ipairs(list) do out[#out + 1] = { kind = "branch", f = f, j = j } end
      if #list < R.MAX_BRANCHES then out[#out + 1] = { kind = "addbranch", f = f } end
    else
      out[#out + 1] = { kind = "field", f = f }
    end
  end
  return out
end

------------------------------------------------------------------------------------------------------ row fill
local function place(r, widget, x, w, h)
  widget:ClearAllPoints()
  widget:SetPoint("LEFT", r, "LEFT", x, 0)
  if w then widget:SetSize(w, h or 20) end
  widget:Show()
end

local function label(r, text, x, w, color)
  r.label:ClearAllPoints()
  r.label:SetPoint("LEFT", r, "LEFT", x or 0, 0)
  r.label:SetWidth(w or 100)
  T.textColor(r.label, color or C.text)
  r.label:SetText(text)
  r.label:Show()
end

-- Button k of the row: its words, place and click.
local function button(r, k, text, x, w, fn)
  local b = r.buttons[k]
  b.text:SetText(text)
  place(r, b, x, w, 20)
  b.tcFn = fn
  return b
end

local function setValue(key, value) MacroWindow.setValue(key, value) end

local function fillField(r, f)
  local v = S.values or {}
  local value = v[f.key]
  if f.kind == "check" then
    r.check:SetChecked(value and true or false)
    r.check.tcChecked = value and true or false
    place(r, r.check, 0)
    r.check.tcFn = function() setValue(f.key, not v[f.key]) end
    label(r, f.label, 24, 300)
    return
  end
  label(r, f.label, 0, 110, C.title)
  if f.kind == "spell" then
    button(r, 1, spellLabel(value), 112, 230, function()
      P.pickSpell(function(val, item)
        S.values[f.key .. "Item"] = item
        setValue(f.key, val)
      end)
    end)
  elseif f.kind == "choice" then
    local shown = "?"
    for _, c in ipairs(f.choices) do if c[1] == value then shown = c[2] end end
    local b
    b = button(r, 1, shown, 112, 280, function()
      local items = {}
      for _, c in ipairs(f.choices) do
        items[#items + 1] = { label = c[2], checked = function() return v[f.key] == c[1] end,
          onClick = function() setValue(f.key, c[1]) end }
      end
      menu(b, items)
    end)
  elseif f.kind == "form" then
    local b
    b = button(r, 1, type(value) == "table" and safe(value.name) or "Pick a form...", 112, 230, function()
      local items = {}
      for _, fm in ipairs(ns.Macros.forms()) do
        items[#items + 1] = { label = fm.name, onClick = function() setValue(f.key, { index = fm.index, name = fm.name }) end }
      end
      if #items == 0 then
        items[1] = { label = "You have no forms or stances", onClick = function() end }
      end
      menu(b, items)
    end)
  elseif f.kind == "seconds" then
    local n = tonumber(value) or 0
    local b
    b = button(r, 1, n > 0 and (n .. " seconds without a press") or "Never", 112, 230, function()
      local items = {}
      for _, s in ipairs({ 0, 5, 10, 15, 30, 60 }) do
        items[#items + 1] = { label = s == 0 and "Never" or (s .. " seconds"), onClick = function() setValue(f.key, s) end }
      end
      menu(b, items)
    end)
  elseif f.kind == "spells" then
    local list = type(value) == "table" and value or {}
    local names = {}
    for _, s in ipairs(list) do names[#names + 1] = spellLabel(s) end
    r.note:ClearAllPoints()
    r.note:SetPoint("LEFT", r, "LEFT", 112, 0)
    r.note:SetWidth(180)
    r.note:SetText(#names > 0 and table.concat(names, ", ") or "none yet")
    r.note:Show()
    button(r, 1, "Add", 296, 50, function()
      P.pickSpell(function(val)
        local l = L.copy(S.values[f.key] or {})
        if #l < R.MAX_SEQUENCE then l[#l + 1] = val end
        setValue(f.key, l)
      end)
    end)
    button(r, 2, "Take last off", 350, 110, function()
      local l = L.copy(S.values[f.key] or {})
      table.remove(l)
      setValue(f.key, l)
    end)
  end
end

local function fillBranch(r, e)
  local v = S.values or {}
  local list = v[e.f.key] or {}
  local br = list[e.j] or {}
  label(r, e.j == 1 and "If" or "Or if", 0, 44, C.title)
  local b
  b = button(r, 1, br.cond and P.condLabel(br.cond) or "Pick when...", 46, 170, function()
    local function set(c)
      local l = L.copy(S.values[e.f.key] or {})
      l[e.j] = l[e.j] or {}
      l[e.j].cond = c
      setValue(e.f.key, l)
    end
    if br.cond then
      local items = { { label = "Turn it around", onClick = function()
        local c = L.copy(br.cond); c.no = (not c.no) or nil; set(c)
      end }, { label = "Pick another...", onClick = function() P.addCondMenu(b, false, set) end } }
      menu(b, items)
    else
      P.addCondMenu(b, false, set)
    end
  end)
  r.note:ClearAllPoints()
  r.note:SetPoint("LEFT", r, "LEFT", 222, 0)
  r.note:SetWidth(34)
  r.note:SetText("cast")
  r.note:Show()
  button(r, 2, spellLabel(br.spell), 258, 180, function()
    P.pickSpell(function(val)
      local l = L.copy(S.values[e.f.key] or {})
      l[e.j] = l[e.j] or {}
      l[e.j].spell = val
      setValue(e.f.key, l)
    end)
  end)
  if #list > 1 then
    button(r, 3, "X", 444, 24, function()
      local l = L.copy(S.values[e.f.key] or {})
      table.remove(l, e.j)
      setValue(e.f.key, l)
    end)
  end
end

local KIND_SHORT = { cast = "Cast a spell", use = "Use an item" }

local function lineKindLabel(l)
  if l.kind == "cast" then return l.use and KIND_SHORT.use or KIND_SHORT.cast end
  return L.KIND_LABEL[l.kind] or l.kind
end

local function kindMenu(anchor, onPick)
  local items = {}
  for _, k in ipairs(L.KINDS) do items[#items + 1] = { label = L.KIND_LABEL[k], onClick = function() onPick(k) end } end
  menu(anchor, items)
end

local function fillEditor(r, e)
  local sp = S.spec
  if e.kind == "tip" then
    label(r, "The button shows", 0, 120, C.title)
    local t = sp.tooltip or "auto"
    local shown = t == "none" and "No tooltip line" or t == "text" and safe(sp.tooltipText or "")
      or "What it will cast"
    local b
    b = button(r, 1, shown, 122, 260, function()
      menu(b, {
        { label = "What it will cast", onClick = function() E.setTooltip("auto") end },
        { label = "One spell...", onClick = function() P.pickSpell(function(val) E.setTooltip("text", val) end) end },
        { label = "No tooltip line", onClick = function() E.setTooltip("none") end },
      })
    end)
    return
  end
  if e.kind == "addline" then
    local b
    b = button(r, 1, "Add a line", 0, 120, function() kindMenu(b, E.addLine) end)
    return
  end
  local l = sp.lines[e.i]
  if not l then return end
  if e.kind == "line" then
    label(r, "Line " .. (e.i + (L.tooltipLine(sp) and 1 or 0)), 0, 50, C.title)
    local b
    b = button(r, 1, lineKindLabel(l), 52, 200, function() kindMenu(b, function(k) E.setKind(e.i, k) end) end)
    button(r, 2, "Up", 258, 40, function() E.moveLine(e.i, -1) end)
    button(r, 3, "Down", 302, 50, function() E.moveLine(e.i, 1) end)
    button(r, 4, "X", 356, 24, function() E.removeLine(e.i) end)
  elseif e.kind == "rule" then
    local rule = l.rules[e.j]
    -- every rule shows its "who": in a line without one (Stop the macro if...) it is whose conditions are looked at
    local who = true
    label(r, e.j == 1 and "If" or "Or", 14, 30, C.muted)
    local x = 44
    if who then
      local wb
      wb = button(r, 1, unitLabel(rule.unit), x, 120, function()
        local items = { { label = L.NORMAL_LABEL, onClick = function() E.setUnit(e.i, e.j, nil) end } }
        for _, u in ipairs(L.UNITS) do
          items[#items + 1] = { label = u.label, onClick = function() E.setUnit(e.i, e.j, u.id) end }
        end
        menu(wb, items)
      end)
      x = x + 124
    end
    local cb
    cb = button(r, 2, condsLabel(rule.conds), x, l.kind == "cast" and 150 or 280, function()
      local items = { { label = "Add a condition...", onClick = function()
        P.addCondMenu(cb, who, function(c) E.addCond(e.i, e.j, c) end)
      end } }
      for k, c in ipairs(rule.conds or {}) do
        items[#items + 1] = { label = P.condLabel(c) .. "...", onClick = function()
          oneCondMenu(cb, c, function(n) E.setCond(e.i, e.j, k, n) end)
        end }
      end
      menu(cb, items)
    end)
    x = x + (l.kind == "cast" and 154 or 284)
    if l.kind == "cast" then
      button(r, 3, spellLabel(rule.spell), x, 130, function()
        P.pickSpell(function(val, item) E.setSpell(e.i, e.j, val, item) end)
      end)
      x = x + 134
    end
    button(r, 4, "X", x, 24, function() E.removeRule(e.i, e.j) end)
  elseif e.kind == "addrule" then
    button(r, 1, l.kind == "cast" and "Add a rule" or "Only if...", 44, 110, function() E.addRule(e.i) end)
  elseif e.kind == "seqspells" then
    label(r, "Spells", 14, 60, C.muted)
    local names = {}
    for _, s in ipairs(l.spells) do names[#names + 1] = spellLabel(s) end
    r.note:ClearAllPoints()
    r.note:SetPoint("LEFT", r, "LEFT", 76, 0)
    r.note:SetWidth(220)
    r.note:SetText(#names > 0 and table.concat(names, ", ") or "none yet")
    r.note:Show()
    button(r, 1, "Add", 300, 50, function() P.pickSpell(function(val) E.addSequenceSpell(e.i, val) end) end)
    button(r, 2, "Take last off", 354, 110, function() E.dropSequenceSpell(e.i) end)
  elseif e.kind == "seqreset" then
    label(r, "Start over", 14, 70, C.muted)
    local words = {}
    for _, x in ipairs(l.reset) do
      if x:match("^%d+$") then words[#words + 1] = "after " .. x .. " s"
      else for _, o in ipairs(L.RESET) do if o.id == x then words[#words + 1] = o.label end end end
    end
    local b
    b = button(r, 1, #words > 0 and table.concat(words, ", ") or "never", 86, 360, function()
      local items = {}
      local function has(id)
        for _, x in ipairs(l.reset) do if x == id or (id == "seconds" and x:match("^%d+$")) then return true end end
        return false
      end
      for _, o in ipairs(L.RESET) do
        items[#items + 1] = { label = o.label, checked = function() return has(o.id) end,
          onClick = function() E.toggleReset(e.i, o.id) end }
      end
      items[#items + 1] = { label = "after 10 seconds without a press", checked = function() return has("seconds") end,
        onClick = function() E.toggleReset(e.i, "seconds") end }
      menu(b, items)
    end)
  elseif e.kind == "raw" then
    label(r, "Text", 14, 40, C.muted)
    place(r, r.edit, 56, P.RIGHT_W - 64, 20)
    if not (r.edit.HasFocus and r.edit:HasFocus()) then r.edit:SetText(tostring(l.text or "")) end
    r.edit.tcFn = function(text) E.setRaw(e.i, text) end
  end
end

local function fillRow(r, e)
  -- a redraw while the player types in this same "my own text" line keeps the box (hiding it would drop the typing)
  local old = rawget(r, "tcEntry")
  local typing = r.edit.HasFocus and r.edit:HasFocus() and e.kind == "raw" and old and old.kind == "raw"
    and old.i == e.i
  r.tcEntry = e
  r.label:Hide(); r.note:Hide(); r.check:Hide()
  if not typing then r.edit:Hide() end
  r.check.tcFn, r.edit.tcFn = nil, nil
  for _, b in ipairs(r.buttons) do b:Hide(); b.tcFn = nil end
  if e.kind == "note" then
    label(r, e.text, 0, P.RIGHT_W, C.muted)
  elseif e.kind == "field" then
    fillField(r, e.f)
  elseif e.kind == "branch" then
    fillBranch(r, e)
  elseif e.kind == "addbranch" then
    button(r, 1, "Add another", 46, 110, function()
      local l = L.copy(S.values[e.f.key] or {})
      l[#l + 1] = {}
      setValue(e.f.key, l)
    end)
  else
    fillEditor(r, e)
  end
  r:Show()
end

------------------------------------------------------------------------------------------------------- build
local function newRow(i)
  local r = CreateFrame("Frame", nil, area)
  r:SetSize(P.RIGHT_W, P.FORM_ROW)
  r:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -((i - 1) * P.FORM_ROW))
  r.label = T.text(r, T.FONT.small, C.text)
  r.label:SetJustifyH("LEFT")
  if r.label.SetWordWrap then r.label:SetWordWrap(false) end
  r.note = T.text(r, T.FONT.small, C.text)
  r.note:SetJustifyH("LEFT")
  if r.note.SetWordWrap then r.note:SetWordWrap(false) end
  r.check = checkBox(r)
  script(r.check, "OnClick", function(self) if self.tcFn then self.tcFn() end end)
  r.buttons = {}
  for k = 1, BUTTONS do
    local b
    b = Widgets.button(r, "", function() if b.tcFn then b.tcFn(b) end end, nil, FEATURE)
    b:Hide()
    r.buttons[k] = b
  end
  r.edit = T.frame("EditBox", nil, r)
  T.paint(r.edit, C.row, 1, C.buttonBorder, 1)
  r.edit:SetAutoFocus(false)
  if r.edit.SetFontObject then r.edit:SetFontObject(T.FONT.small) end
  if r.edit.SetTextInsets then r.edit:SetTextInsets(5, 5, 0, 0) end
  if r.edit.SetMaxLetters then r.edit:SetMaxLetters(L.MAX_BODY) end
  script(r.edit, "OnTextChanged", function(self, userInput)
    if userInput and self.tcFn then self.tcFn(self:GetText() or "") end
  end)
  script(r.edit, "OnEnterPressed", function(self) self:ClearFocus() end)
  script(r.edit, "OnEscapePressed", function(self) self:ClearFocus() end)
  r.edit:Hide()
  if r.EnableMouseWheel then r:EnableMouseWheel(true) end
  script(r, "OnMouseWheel", function(_, delta) P.scrollForm(delta) end)
  return r
end

function P.buildForm(frame)
  area = CreateFrame("Frame", nil, frame)
  area:SetSize(P.RIGHT_W, P.FORM_ROWS * P.FORM_ROW)
  area:SetPoint("TOPLEFT", frame, "TOPLEFT", P.RIGHT_X, -P.FORM_TOP)
  if area.EnableMouseWheel then area:EnableMouseWheel(true) end
  script(area, "OnMouseWheel", function(_, delta) P.scrollForm(delta) end)
  rows = {}
  for i = 1, P.FORM_ROWS do rows[i] = newRow(i) end
  hint = T.text(frame, T.FONT.small, C.muted)
  hint:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -P.PAD, -(P.FORM_TOP + P.FORM_ROWS * P.FORM_ROW - 2))
  -- the paste box (Paste a macro)
  pasteLabel = T.text(frame, T.FONT.small, C.title)
  pasteLabel:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
  pasteLabel:SetText("Paste the macro here (Ctrl+V). It is cleaned up as you paste.")
  pasteBox = T.frame("EditBox", nil, frame)
  pasteBox:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -18)
  pasteBox:SetSize(P.RIGHT_W, P.FORM_ROWS * P.FORM_ROW - 22)
  T.paint(pasteBox, C.row, 1, C.buttonBorder, 1)
  pasteBox:SetAutoFocus(false)
  pasteBox:SetMultiLine(true)
  if pasteBox.SetFontObject then pasteBox:SetFontObject(T.FONT.small) end
  if pasteBox.SetTextInsets then pasteBox:SetTextInsets(6, 6, 4, 4) end
  if pasteBox.SetMaxLetters then pasteBox:SetMaxLetters(2000) end
  script(pasteBox, "OnTextChanged", function(self, userInput)
    if userInput then MacroWindow.setPaste(self:GetText() or "") end
  end)
  script(pasteBox, "OnEscapePressed", function(self) self:ClearFocus() end)
  pasteBox:Hide()
  pasteLabel:Hide()
end

function P.drawForm()
  if not area then return end
  local recipe = R.get(S.recipe)
  local paste = S.mode ~= "incoming" and not S.custom and recipe and recipe.paste
  if paste then
    pasteLabel:Show()
    pasteBox:Show()
    if not (pasteBox.HasFocus and pasteBox:HasFocus()) and pasteBox:GetText() ~= S.paste then pasteBox:SetText(S.paste) end
  else
    pasteLabel:Hide()
    pasteBox:Hide()
  end
  local list = paste and {} or P.formEntries()
  local first, last = ns.PanelLogic.window(#list, formOffset, P.FORM_ROWS)
  formOffset = first - 1
  for i = 1, P.FORM_ROWS do
    local r, e = rows[i], list[first + i - 1]
    if e and first + i - 1 <= last then fillRow(r, e) else r.tcEntry = nil; r:Hide() end
  end
  hint:SetText(#list > P.FORM_ROWS and ("Scroll for more (" .. first .. "-" .. last .. " of " .. #list .. ")") or "")
end

function P.scrollForm(delta)
  formOffset = formOffset - (tonumber(delta) or 0)
  P.drawForm()
end

function P.resetForm()
  formOffset = 0
  if pasteBox then pasteBox:SetText(S.paste or "") end
  P.closePopovers()
end

-- Test hooks: the form's rows as text ("label | button | button ..."), a row frame, the picker, the recipe list.
function MacroWindow.formForTest()
  local out = {}
  if not rows then return out end
  for i = 1, P.FORM_ROWS do
    local r = rows[i]
    if r:IsShown() and rawget(r, "tcEntry") then
      local parts = {}
      if r.check:IsShown() then parts[#parts + 1] = rawget(r.check, "tcChecked") and "[x]" or "[ ]" end
      if r.label:IsShown() then parts[#parts + 1] = P.plain(r.label:GetText()) end
      if r.note:IsShown() then parts[#parts + 1] = P.plain(r.note:GetText()) end
      for _, b in ipairs(r.buttons) do if b:IsShown() then parts[#parts + 1] = "<" .. P.plain(b.text:GetText()) .. ">" end end
      if r.edit:IsShown() then parts[#parts + 1] = "{" .. tostring(r.edit:GetText()) .. "}" end
      out[#out + 1] = table.concat(parts, " ")
    end
  end
  return out
end
function MacroWindow.formRowForTest(i) return rows and rows[i] end
function MacroWindow.pickerForTest() return picker end
function MacroWindow.pickForTest(value, item) pickValue(value, item) end
function MacroWindow.recipeListForTest() return recipeList end
function MacroWindow.pasteBoxForTest() return pasteBox end
