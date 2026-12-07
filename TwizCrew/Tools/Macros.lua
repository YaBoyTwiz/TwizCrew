-- Macro maker, the game side (module "macros", a handy tool): reads this character's and the account's macros,
-- makes, changes and deletes them, hands one to the cursor, reads the spellbook and the forms, and keeps the specs the
-- builder made (TwizCrewDB.macros). The window is UI/MacroWindow.lua, sending to a friend Crew/MacroShare.lua.
-- The rules (owner, after the old spell helpers rearranged the bars, 2026-11-08): this NEVER places, moves or removes
-- anything on the action bars. It makes, changes or deletes one macro only when the player clicks for that macro,
-- never in a fight (the click is refused with a line in the window; nothing is queued), and gives the player an icon
-- to drag to a bar. Every game call is guarded: a missing or different function is a line in the window, never an error.
local _, ns = ...

local Macros = {}
ns.Macros = Macros

local FEATURE = "macros"
local L = ns.MacroLogic
local plain = ns.Util.plain

Macros.FIGHT = "You are in a fight. Click again when it is over."

local function inFight() return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false end
Macros.inFight = inFight

function Macros.maxAccount() return tonumber(MAX_ACCOUNT_MACROS) or 120 end
function Macros.maxChar() return tonumber(MAX_CHARACTER_MACROS) or 18 end

-- Can this game make macros at all? (false, the line to show when not)
function Macros.available()
  for _, fn in ipairs({ "GetNumMacros", "GetMacroInfo", "CreateMacro", "EditMacro", "DeleteMacro" }) do
    if type(_G[fn]) ~= "function" then
      return false, "This game version does not let addons make macros (" .. fn .. " is missing)."
    end
  end
  return true
end

------------------------------------------------------------------------------------------------------- the list
-- { account = { entry, ... }, char = { entry, ... }, ok } where entry = { index, name, icon, body, scope }.
function Macros.list()
  local out = { account = {}, char = {}, ok = false }
  if type(GetNumMacros) ~= "function" or type(GetMacroInfo) ~= "function" then return out end
  local nAccount, nChar = plain(GetNumMacros)
  nAccount, nChar = tonumber(nAccount) or 0, tonumber(nChar) or 0
  local function read(i, scope, into)
    local name, icon, body = plain(GetMacroInfo, i)
    if type(name) == "string" then
      into[#into + 1] = { index = i, name = name, icon = icon, body = type(body) == "string" and body or "",
        scope = scope }
    end
  end
  for i = 1, math.min(nAccount, Macros.maxAccount()) do read(i, "account", out.account) end
  local first = Macros.maxAccount()
  for i = first + 1, first + math.min(nChar, Macros.maxChar()) do read(i, "char", out.char) end
  out.ok = true
  return out
end

-- The macro called `name` in this scope ("char" | "account"), or nil.
function Macros.find(scope, name)
  if type(name) ~= "string" then return nil end
  for _, e in ipairs(Macros.list()[scope == "account" and "account" or "char"]) do
    if e.name == name then return e end
  end
end

------------------------------------------------------------------------------------------------------- saved specs
-- TwizCrewDB.macros = { chars = { [character id] = { [name] = saved } }, account = { [name] = saved } } with
-- saved = { spec = <the spec>, text = <the text the builder last wrote> }. Account macros are shared by every
-- character, so their specs are kept account-wide.
local function store(scope, make)
  local db = ns.db
  if type(db) ~= "table" then return nil end
  if type(db.macros) ~= "table" then db.macros = {} end
  local m = db.macros
  if type(m.chars) ~= "table" then m.chars = {} end
  if type(m.account) ~= "table" then m.account = {} end
  if scope == "account" then return m.account end
  local id = ns.DB and ns.DB.charId and ns.DB.charId() or "?"
  if type(m.chars[id]) ~= "table" then
    if not make then return nil end
    m.chars[id] = {}
  end
  return m.chars[id]
end

function Macros.remember(spec, text)
  local t = store(spec.scope, true)
  if t and type(spec.name) == "string" then t[spec.name] = { spec = L.copy(spec), text = text } end
end

function Macros.forget(scope, name)
  local t = store(scope, false)
  if t and type(name) == "string" then t[name] = nil end
end

function Macros.saved(scope, name)
  local t = store(scope, false)
  local s = t and type(name) == "string" and t[name]
  return type(s) == "table" and type(s.spec) == "table" and s or nil
end

-- The spec to open a macro with: the one the builder made when the macro's text still matches it, else the text read
-- back (MacroLogic.parse). Always a copy, with the macro's name and scope.
function Macros.specFor(entry)
  local saved = Macros.saved(entry.scope, entry.name)
  local spec
  if saved and saved.text == entry.body and L.text(saved.spec) == entry.body then
    spec = L.copy(saved.spec)
  else
    spec = L.parse(entry.body)
  end
  spec.name, spec.scope = entry.name, entry.scope
  return spec
end

------------------------------------------------------------------------------------------------------- the actions
local function why(err) return ns.Util.safeText(tostring(err or "no answer")):gsub("^.-:%d+: ", "") end

local function slotsFull(scope)
  local list = Macros.list()
  if scope == "account" then return #list.account >= Macros.maxAccount(), #list.account, Macros.maxAccount() end
  return #list.char >= Macros.maxChar(), #list.char, Macros.maxChar()
end

-- Makes the macro (the player's click on Create). Returns true, its index | false, the line to show.
function Macros.create(spec)
  if inFight() then return false, Macros.FIGHT end
  if type(CreateMacro) ~= "function" then return false, select(2, Macros.available()) end
  for _, p in ipairs(L.check(spec)) do if p.block then return false, p.text end end
  local scope = spec.scope == "account" and "account" or "char"
  local full, used, max = slotsFull(scope)
  if full then
    return false, (scope == "char" and "This character's" or "Your account's") .. " macros are full (" .. used
      .. " of " .. max .. "). Delete one first."
  end
  if Macros.find(scope, spec.name) then
    return false, "You already have a macro called " .. ns.Util.safeText(spec.name) .. " here. Pick another name."
  end
  local body = L.text(spec)
  local ok, index = pcall(CreateMacro, spec.name, L.ICON, body, scope == "char" or nil)
  if not ok then return false, "The game did not make the macro: " .. why(index) end
  if not Macros.find(scope, spec.name) then
    return false, "The game did not make the macro (it is not in your list)."
  end
  Macros.remember(spec, body)
  ns.Log.add("info", "macro made: %s (%s)", spec.name, scope)
  return true, index
end

-- Saves changes to the macro now called orig.name in orig.scope (the player's click on Save). EditMacro keeps its
-- slot, so it stays on the bars. Returns true | false, the line to show.
function Macros.save(orig, spec)
  if inFight() then return false, Macros.FIGHT end
  if type(EditMacro) ~= "function" then return false, select(2, Macros.available()) end
  for _, p in ipairs(L.check(spec)) do if p.block then return false, p.text end end
  local e = Macros.find(orig.scope, orig.name)
  if not e then return false, "That macro is gone (deleted outside TwizCrew?). Create it again instead." end
  if (spec.scope == "account" and "account" or "char") ~= e.scope then
    return false, "A macro can't move between this character and all characters. Make a new one instead."
  end
  if spec.name ~= e.name and Macros.find(e.scope, spec.name) then
    return false, "You already have a macro called " .. ns.Util.safeText(spec.name) .. " here. Pick another name."
  end
  local body = L.text(spec)
  local ok, err = pcall(EditMacro, e.index, spec.name, e.icon or L.ICON, body)
  if not ok then return false, "The game did not save the macro: " .. why(err) end
  Macros.forget(e.scope, e.name)
  Macros.remember(spec, body)
  ns.Log.add("info", "macro saved: %s (%s)", spec.name, e.scope)
  return true
end

-- Deletes one macro (the player's click on Delete, after "Delete it?"). Its spec goes too.
function Macros.delete(scope, name)
  if inFight() then return false, Macros.FIGHT end
  if type(DeleteMacro) ~= "function" then return false, select(2, Macros.available()) end
  local e = Macros.find(scope, name)
  if not e then return false, "That macro is already gone." end
  local ok, err = pcall(DeleteMacro, e.index)
  if not ok then return false, "The game did not delete the macro: " .. why(err) end
  Macros.forget(scope, name)
  ns.Log.add("info", "macro deleted: %s (%s)", name, scope)
  return true
end

-- Puts the macro on the cursor, for the player to drop on a bar (the only way a macro gets on a bar here).
function Macros.pickup(scope, name)
  if inFight() then return false, "You can't put things on your bars in a fight. Try again after it." end
  if type(PickupMacro) ~= "function" then return false, "This game version can't put a macro on the cursor." end
  local e = Macros.find(scope, name)
  if not e then return false, "That macro is gone." end
  local ok, err = pcall(PickupMacro, e.index)
  if not ok then return false, "The game did not pick it up: " .. why(err) end
  return true
end

------------------------------------------------------------------------------------------------------- spells
local function passive(id)
  if C_Spell and C_Spell.IsSpellPassive then
    local p = plain(C_Spell.IsSpellPassive, id)
    if p ~= nil then return p and true or false end
  end
  return plain(IsPassiveSpell, id) and true or false
end

local function icon(id)
  if C_Spell and C_Spell.GetSpellTexture then
    local t = plain(C_Spell.GetSpellTexture, id)
    if t then return t end
  end
  return (plain(GetSpellTexture, id))
end

-- The pet's spells: add(name, spellID, rank).
local function eachPetSpell(add)
  local SB = C_SpellBook
  if SB and SB.HasPetSpells and SB.GetSpellBookItemInfo then
    local n = tonumber((plain(SB.HasPetSpells))) or 0
    local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet) or 1
    for i = 1, n do
      local item = plain(SB.GetSpellBookItemInfo, i, bank)
      if type(item) == "table" and item.spellID and not item.isPassive and type(item.name) == "string" then
        add(item.name, item.spellID, ns.RankUp.rankOf(item.subName))
      end
    end
    return
  end
  local n = tonumber((plain(HasPetSpells))) or 0
  local book = BOOKTYPE_PET or "pet"
  for i = 1, n do
    local kind, id = plain(GetSpellBookItemInfo, i, book)
    if (kind == "SPELL" or kind == "PETACTION" or kind == "spell") and id then
      local name, sub = plain(GetSpellBookItemName, i, book)
      if type(name) == "string" then add(name, id, ns.RankUp.rankOf(sub)) end
    end
  end
end

-- The spells to pick from: { { name, rank, icon, pet = true|nil } } A-Z, the highest rank of each, passive ones left
-- out (when the game tells), the pet's spells too while a pet is out.
function Macros.spells()
  local best, order = {}, {}
  local function add(name, id, rank, pet)
    if type(name) ~= "string" or name == "" or passive(id) then return end
    local b = best[name]
    if not b then
      b = { name = name, rank = rank, id = id, pet = pet or nil }
      best[name] = b
      order[#order + 1] = b
    elseif (rank or 0) > (b.rank or 0) then
      b.rank, b.id = rank, id
    end
  end
  ns.Log.safe(FEATURE, ns.RankUp.eachBookSpell, function(name, id, rank) add(name, id, rank) end)
  ns.Log.safe(FEATURE, eachPetSpell, function(name, id, rank) add(name, id, rank, true) end)
  for _, b in ipairs(order) do b.icon = icon(b.id) end
  table.sort(order, function(a, b) return a.name:lower() < b.name:lower() end)
  return order
end

-- The character's forms or stances: { { index, name, icon } } (the macro's stance:N is the index).
function Macros.forms()
  local out = {}
  local n = tonumber((plain(GetNumShapeshiftForms))) or 0
  for i = 1, math.min(n, 10) do
    local tex, _, _, spellID = plain(GetShapeshiftFormInfo, i)
    local name = spellID and ns.RankUp.spellName(spellID)
    out[#out + 1] = { index = i, name = type(name) == "string" and name or ("Form " .. i), icon = tex }
  end
  return out
end

-- The name of form n (for the explanations), nil when unknown.
function Macros.formName(n)
  for _, f in ipairs(Macros.forms()) do if f.index == n then return f.name end end
end

-- The spells this spec casts that this character does not know (pet spells count as known). nil when the spellbook
-- can't be read (then nothing is said).
function Macros.unknownSpells(spec)
  local known = {}
  local any = false
  for _, s in ipairs(Macros.spells()) do known[s.name:lower()] = true; any = true end
  if not any then return nil end
  for _, f in ipairs(Macros.forms()) do known[f.name:lower()] = true end
  local out = {}
  for _, name in ipairs(L.spellsIn(spec)) do
    if not known[name:lower()] then out[#out + 1] = name end
  end
  return out
end

------------------------------------------------------------------------------------------------------- module
-- Opens the window (wrench menu, /tc macro). Works only while the module is on.
function Macros.open()
  if not ns.Modules.isEnabled(FEATURE) then
    print("TwizCrew: the Macro maker is turned off. Turn it on in the settings (More).")
    return false
  end
  if ns.MacroWindow then return ns.MacroWindow.open() end
  return false
end

local function refresh() if ns.MacroWindow and ns.MacroWindow.refresh then ns.MacroWindow.refresh() end end

ns.Modules.register({
  id = FEATURE, name = "Macro maker", tier = "extra",
  info = "Make macros from easy recipes, see what a macro does in plain words, fix pasted macros and send one to a "
    .. "guild mate. It never puts anything on your bars: you drag the icon there. Also: the wrench menu, /tc macro.",
  defaults = { receive = true },
  settings = {
    { key = "receive", label = "Let guild mates send me macros", kind = "toggle",
      info = "A guild mate with TwizCrew can send you a macro. You get a pop-up and see it first; nothing is made "
        .. "until you click Add it. Off: macros sent to you are ignored." },
  },
  onEnable = function()
    ns.Events.on(FEATURE, "UPDATE_MACROS", refresh)
    ns.Events.on(FEATURE, "PLAYER_REGEN_ENABLED", refresh)
    ns.Events.on(FEATURE, "PLAYER_REGEN_DISABLED", refresh)
  end,
  onDisable = function()
    if ns.MacroWindow and ns.MacroWindow.close then ns.MacroWindow.close() end
  end,
})
