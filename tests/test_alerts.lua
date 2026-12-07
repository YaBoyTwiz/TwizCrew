-- Alerts come out of the crew tab (2026-12-03): the rules (PopupLogic.place, cardOut), where the cards hang (beside the
-- tab on either edge, near the top or bottom, beyond the slid-out panel, beside the kept-open panel, from the screen
-- edge when the panel is hidden, and the old "Top of the screen"), the three-card rule, the slide and the mouse holding
-- a card, the mouse on a card never opening the panel, which news is a row and which a card (nothing twice, a fight
-- included), the red number's tooltip, the switch-over of the two old settings, and the tab staying solid.

local function receive(W, ns, sender, msgType, fields)
  for _, text in ipairs(ns.Codec.encode(msgType, fields or {})) do
    W:fire("CHAT_MSG_ADDON", "TwizCrew", text, "GUILD", sender)
  end
end

local function tc(W, msg) W.env.SlashCmdList.TWIZCREW(msg) end

-- Boots a new install past the login quiet time: tucked into the tab, alerts from the crew tab (the default).
local function ready(W)
  W:fire("ADDON_LOADED", "TwizCrew")
  W.env.TwizCrewDB.modules.panel.settings.idleAlpha = 0.4 -- (the fade is off by default now; these tests are about it)
  W:fire("PLAYER_LOGIN")
  W.env.TwizCrewDB.modules.panel.settings.noticeScope = "guild"
  W.env.TwizCrewDB.modules.panel.settings.showNoAddon = false
  W:fire("PLAYER_ENTERING_WORLD")
  W:advance(40)
end

local function friend(W, ns, name, extra)
  local f = { cl = "MAGE", lv = "12", zn = "Elwynn Forest", sz = "Goldshire", tg = "", ins = "0", ver = "0.1.0" }
  for k, v in pairs(extra or {}) do f[k] = v end
  receive(W, ns, name, "STATE", f)
end

-- Two friends online, their online cards come and gone.
local function twoFriends(W, ns)
  friend(W, ns, "Frostie"); friend(W, ns, "Ginkan")
  W:advance(10)
  ns.Popups.stepForTest()
end

-- Moves the clock in small steps, running the cards' steps (the stub runs no OnUpdate by itself).
local function run(W, ns, seconds)
  local n = math.max(1, math.floor(seconds / 0.05 + 0.5))
  for _ = 1, n do
    W:advance(0.05)
    ns.Popups.stepForTest()
  end
end

local function shown(ns, part)
  local n = 0
  for _, t in ipairs(ns.Popups.shownForTest()) do if t:find(part, 1, true) then n = n + 1 end end
  return n
end

local function visible(ns, part)
  for _, c in ipairs(ns.Popups.cardsForTest()) do if c.text:find(part, 1, true) then return c end end
  return nil
end

-- The clip's first point; `rel` is checked to be the frame given (frames are not compared deep).
local function clipAt(A, ns, point, rel, relPoint, x, y, msg)
  local p, r, rp, px, py = ns.Popups.clipForTest():GetPoint(1)
  A.ok(r == rel, (msg or "") .. ": hangs from the wrong frame (" .. tostring(r and r.GetName and r:GetName()) .. ")")
  A.eq({ p, rp, px, py }, { point, relPoint, x, y }, msg)
end

local function mouse(frame, on) rawset(frame, "IsMouseOver", function() return on == true end) end

local function notice(ns, title, seconds) ns.Popups.notice(nil, title, "words", nil, seconds or 5) end

return {
  files = "toc",
  tests = {
    -------------------------------------------------------------------------------------------------- the rules
    place_follows_the_tab_the_panel_or_the_edge = function(ns, A)
      local P = ns.PopupLogic.place
      A.eq(P({ onScreen = true, side = "left", tabY = 100 }), { how = "tab", side = "left", down = true })
      A.eq(P({ onScreen = true, side = "right", tabY = 100 }), { how = "tab", side = "right", down = true })
      A.eq(P({ onScreen = true, side = "left", tabY = -300 }), { how = "tab", side = "left", down = false },
        "a tab in the bottom half: the stack grows upward")
      A.eq(P({ onScreen = true, holderOut = true, side = "right", tabY = -300 }),
        { how = "holder", side = "right", down = true }, "the panel is out: beyond its outer edge, from its top")
      A.eq(P({ onScreen = true, keepOpen = true, side = "left", panelRight = true }),
        { how = "panel", side = "right", down = true }, "kept open on the right half: the cards go left of it")
      A.eq(P({ onScreen = true, keepOpen = true, side = "right", panelRight = false }),
        { how = "panel", side = "left", down = true })
      A.eq(P({ onScreen = false, side = "right", tabY = 200 }), { how = "edge", side = "right", down = true },
        "the panel is hidden: from the screen edge where the tab would be")
      A.eq(P({ onScreen = false, side = "left", tabY = -1 }), { how = "edge", side = "left", down = false })
      A.eq(P(nil), { how = "edge", side = "left", down = true })
      A.eq(ns.PopupLogic.mode("top"), "top"); A.eq(ns.PopupLogic.mode("tab"), "tab"); A.eq(ns.PopupLogic.mode(nil), "tab")
    end,

    a_card_slides_out_stays_and_slides_back = function(ns, A)
      local O = ns.PopupLogic.cardOut
      A.eq({ O(10, 15.5, 10, 0.18) }, { 0, true }, "starts behind the tab")
      local mid = O(10, 15.5, 10.09, 0.18)
      A.ok(mid > 0.5 and mid < 1, "eased: past half way at half the time: " .. mid)
      A.eq({ O(10, 15.5, 10.2, 0.18) }, { 1, false }, "all the way out")
      A.eq({ O(10, 15.5, 13, 0.18) }, { 1, false })
      local back = O(10, 15.5, 15.41, 0.18)
      A.ok(back > 0 and back < 1, "sliding back in at the end: " .. back)
      A.eq((O(10, 15.5, 15.5, 0.18)), 0, "in at its time")
      A.eq({ O(10, 15.5, 12, 0) }, { 1, false }, "no slide (no clipping): out at once")
      A.eq((O(10, 15.5, 16, 0)), 0)
    end,

    -------------------------------------------------------------------------------------------------- where they hang
    cards_hang_beside_the_tab_on_the_left = function(ns, A, W)
      ready(W)
      notice(ns, "Crown stolen")
      local tab, clip = ns.Panel.tabForTest(), ns.Popups.clipForTest()
      clipAt(A, ns, "TOPLEFT", tab, "TOPRIGHT", 0, 0, "the clip's inner edge on the tab's outer edge")
      local c = ns.Popups.cardsForTest()[1]
      A.ok(c.frame:GetParent() == clip, "the card hangs in the clip")
      A.eq({ c.point, c.relPoint, c.x, c.y }, { "TOPLEFT", "TOPLEFT", -360, 0 }, "behind the tab when it starts")
      run(W, ns, 0.25)
      c = ns.Popups.cardsForTest()[1]
      A.eq({ c.point, c.x, c.y }, { "TOPLEFT", 0, 0 }, "out")
      A.eq(c.frame:GetAlpha(), 1, "never see-through")
      A.eq(ns.Log.errors(10), {})
    end,

    cards_hang_beside_the_tab_on_the_right_and_low = function(ns, A, W)
      ready(W)
      ns.Modules.set("panel", "tabSide", "right")
      ns.Modules.set("panel", "tabY", -300)
      notice(ns, "One"); notice(ns, "Two")
      local tab = ns.Panel.tabForTest()
      clipAt(A, ns, "BOTTOMRIGHT", tab, "BOTTOMLEFT", 0, 0, "near the bottom: from the tab's bottom")
      run(W, ns, 0.25)
      local cards = ns.Popups.cardsForTest()
      A.eq({ cards[1].point, cards[1].x, cards[1].y }, { "BOTTOMRIGHT", 0, 0 })
      A.eq({ cards[2].point, cards[2].x, cards[2].y }, { "BOTTOMRIGHT", 0, 54 }, "the next one above it")
      notice(ns, "Three")
      cards = ns.Popups.cardsForTest()
      A.eq(cards[3].x, 360, "a new one starts behind the tab (on the right: to the right of the clip's edge)")
    end,

    near_the_top_the_stack_grows_down = function(ns, A, W)
      ready(W)
      ns.Modules.set("panel", "tabY", 300)
      notice(ns, "One"); notice(ns, "Two")
      run(W, ns, 0.25)
      local cards = ns.Popups.cardsForTest()
      A.eq((ns.Popups.clipForTest():GetPoint(1)), "TOPLEFT")
      A.eq({ cards[2].point, cards[2].y }, { "TOPLEFT", -54 }, "below the first")
    end,

    beyond_the_slid_out_panel = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      mouse(ns.Panel.tabForTest(), true)
      ns.Panel.tabForTest()._scripts.OnEnter(ns.Panel.tabForTest())
      W:advance(0.6)
      ns.Panel.finishSlideForTest()
      A.eq(ns.Panel.viewForTest(), "full")
      notice(ns, "Crown stolen")
      clipAt(A, ns, "TOPLEFT", ns.Panel.holderForTest(), "TOPRIGHT", 0, 0,
        "beyond the panel's outer edge: it never covers the panel")
      -- the panel slides back in: the cards go back beside the tab
      mouse(ns.Panel.tabForTest(), false)
      W:advance(1.5)
      ns.Panel.finishSlideForTest()
      run(W, ns, 0.1)
      clipAt(A, ns, "TOPLEFT", ns.Panel.tabForTest(), "TOPRIGHT", 0, 0)
    end,

    beyond_a_news_row_too = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      W:advance(0.3)
      A.eq(ns.Panel.viewForTest(), "peek", "the level-up row is out")
      notice(ns, "Crown stolen")
      A.ok(select(2, ns.Popups.clipForTest():GetPoint(1)) == ns.Panel.holderForTest(),
        "the card goes beyond the row, not over it")
    end,

    beside_the_kept_open_panel_away_from_its_edge = function(ns, A, W)
      ready(W)
      ns.Modules.set("panel", "keepOpen", true)
      W:advance(1)
      notice(ns, "Left half")
      local root = ns.Panel.rootForTest()
      clipAt(A, ns, "TOPLEFT", root, "TOPRIGHT", 0, 0, "on the left half: right of the panel")
      ns.Popups.clickForTest(1)
      rawset(root, "GetCenter", function() return 1500, 500 end)
      rawset(W.env.UIParent, "GetWidth", function() return 1920 end)
      notice(ns, "Right half")
      clipAt(A, ns, "TOPRIGHT", root, "TOPLEFT", 0, 0, "on the right half: left of the panel")
    end,

    from_the_screen_edge_when_the_panel_is_hidden = function(ns, A, W)
      ready(W)
      ns.Modules.setEnabled("panel", false)
      notice(ns, "Hidden panel")
      clipAt(A, ns, "TOPLEFT", W.env.UIParent, "LEFT", 0, 143,
        "where the tab would be: its saved side and height (100), the tab's top")
      ns.Modules.set("panel", "tabSide", "right")
      ns.Modules.set("panel", "tabY", -200)
      ns.Modules.set("panel", "scale", 2)
      run(W, ns, 0.1)
      clipAt(A, ns, "BOTTOMRIGHT", W.env.UIParent, "RIGHT", 0, -286,
        "low on the right, at Scale 200% (the tab keeps its place on screen: tabY became -100)")
      ns.Modules.setEnabled("panel", true)
      ns.Modules.set("panel", "hideInCombat", true)
      W.state.combat = true
      W:fire("PLAYER_REGEN_DISABLED"); W:advance(0.2)
      A.no(ns.Panel.isShown(), "hidden in the fight")
      notice(ns, "In a fight")
      A.ok(select(2, ns.Popups.clipForTest():GetPoint(1)) == W.env.UIParent, "the tab is not shown: from the edge")
      A.eq(ns.Log.errors(10), {})
    end,

    top_of_the_screen_is_the_old_place = function(ns, A, W)
      ready(W)
      notice(ns, "Beside the tab")
      ns.Modules.set("panel", "alerts", "top")
      ns.Popups.stepForTest()
      local c = ns.Popups.cardsForTest()[1]
      A.ok(c.frame:GetParent() == W.env.UIParent, "a card out when the choice changes moves to the top")
      A.eq({ c.point, c.y }, { "TOP", -120 })
      ns.Popups.clickForTest(1)
      for i = 1, 4 do notice(ns, "Card " .. i) end
      local cards = ns.Popups.cardsForTest()
      A.eq(#cards, 4, "up to five at the top, as before")
      A.eq({ cards[1].point, cards[1].rel, cards[1].relPoint, cards[1].x, cards[1].y },
        { "TOP", W.env.UIParent, "TOP", 0, -120 })
      A.eq(cards[2].y, -174)
      A.ok(cards[1].frame:GetParent() == W.env.UIParent)
      W:advance(5.25)
      ns.Popups.stepForTest()
      A.ok(cards[1].frame:GetAlpha() < 1, "it fades at the top, as before")
      A.eq(ns.Popups.cardsOut(), false, "the tab does not hold solid for cards at the top")
    end,

    -------------------------------------------------------------------------------------------------- three cards
    at_most_three_beside_the_tab_the_oldest_replaced = function(ns, A, W)
      ready(W)
      for i = 1, 5 do notice(ns, "Card " .. i) end
      local function texts()
        local out = {}
        for i, c in ipairs(ns.Popups.cardsForTest()) do out[i] = c.text end
        return out
      end
      A.eq(texts(), { "Card 1", "Card 2", "Card 3" }, "three at once; a burst does not flash past")
      A.eq(ns.Popups.pendingForTest(), 2, "the other two wait their turn")
      run(W, ns, 1.6)
      A.eq(texts(), { "Card 3", "Card 4", "Card 5" }, "after a moment out, the oldest are replaced, in order")
      A.eq(ns.Popups.pendingForTest(), 0)
      -- switching from the top with more than three showing keeps the newest three
      ns.Modules.set("panel", "alerts", "top")
      for i = 6, 10 do notice(ns, "Card " .. i) end
      A.eq(ns.Popups.visibleCount(), ns.Config.POPUP_MAX)
      ns.Modules.set("panel", "alerts", "tab")
      ns.Popups.stepForTest()
      A.eq(ns.Popups.visibleCount(), 3)
      A.eq(ns.Popups.cardsForTest()[3].text, "Card 10")
    end,

    a_share_request_and_the_card_under_the_mouse_are_never_replaced = function(ns, A, W)
      ready(W)
      ns.Popups.questRequest("Frostie", "Wanted: Hogger")
      ns.Popups.questAsk("Ginkan", "ask", 3, 1, "Kobold Camp Cleanup", function() end)
      notice(ns, "Under the mouse", 12)
      run(W, ns, 2)
      mouse(ns.Popups.cardsForTest()[3].frame, true)
      notice(ns, "Plain one")
      run(W, ns, 3)
      local t = {}
      for i, c in ipairs(ns.Popups.cardsForTest()) do t[i] = c.text end
      A.eq(t, { "Frostie asks you to share a quest", "Ginkan asks for 3 quests", "Under the mouse" },
        "the cards that need a click and the hovered one stay")
      A.eq(ns.Popups.pendingForTest(), 1, "the new one waits")
      mouse(ns.Popups.cardsForTest()[3].frame, false)
      run(W, ns, 1)
      A.ok(visible(ns, "Plain one"), "it comes out when the mouse leaves")
      A.ok(visible(ns, "Frostie asks you to share a quest"))
      A.ok(visible(ns, "Ginkan asks for 3 quests"))
      -- with a plain card among them, that one goes
      notice(ns, "Another")
      run(W, ns, 1.6)
      A.ok(visible(ns, "Another")); A.no(visible(ns, "Plain one"))
      A.ok(visible(ns, "Frostie asks you to share a quest"))
    end,

    a_sliding_card_takes_no_clicks = function(ns, A, W)
      ready(W)
      notice(ns, "Sliding", 5)
      local f = ns.Popups.cardsForTest()[1].frame
      A.eq(rawget(f, "tcMouse"), false, "no mouse while it slides out (it lies over the tab)")
      run(W, ns, 0.3)
      A.eq(rawget(f, "tcMouse"), true, "out: it takes the mouse")
      run(W, ns, 5.1)
      A.eq(rawget(f, "tcMouse"), false, "sliding back in: no mouse again")
    end,

    -------------------------------------------------------------------------------------------------- slide and hold
    a_card_stays_its_time_and_the_mouse_keeps_it_out = function(ns, A, W)
      ready(W)
      notice(ns, "Crown stolen", 5)
      run(W, ns, 0.1)
      local c = ns.Popups.cardsForTest()[1]
      A.ok(c.out > 0 and c.out < 1, "sliding out: " .. c.out)
      run(W, ns, 4.8)
      A.eq(ns.Popups.cardsForTest()[1].out, 1, "out for its time")
      run(W, ns, 0.5)
      c = ns.Popups.cardsForTest()[1]
      A.ok(c and c.out < 1, "sliding back in")
      run(W, ns, 0.2)
      A.eq(ns.Popups.visibleCount(), 0, "gone after its time (5 s and the half second the fade had)")
      -- the mouse on it keeps it out
      notice(ns, "Hold me", 5)
      run(W, ns, 1)
      local f = ns.Popups.cardsForTest()[1].frame
      mouse(f, true)
      run(W, ns, 10)
      A.eq(ns.Popups.cardsForTest()[1].out, 1, "kept out while the mouse is on it")
      mouse(f, false)
      run(W, ns, 0.5)
      A.eq(ns.Popups.visibleCount(), 1, "a moment longer")
      run(W, ns, 0.4)
      A.eq(ns.Popups.visibleCount(), 0, "then it slides back")
      A.eq(ns.Log.errors(10), {})
    end,

    the_mouse_on_the_tab_behind_a_sliding_card_does_not_hold_it = function(ns, A, W)
      ready(W)
      ns.Modules.set("panel", "barHover", false) -- (else the mouse resting on the tab slides the panel out)
      notice(ns, "Passing", 5)
      local f = ns.Popups.cardsForTest()[1].frame
      mouse(f, true); mouse(ns.Panel.tabForTest(), true) -- (the card's frame lies under the tab while it slides)
      run(W, ns, 6)
      A.eq(ns.Popups.visibleCount(), 0)
    end,

    the_mouse_on_a_card_never_opens_the_panel = function(ns, A, W)
      ready(W)
      notice(ns, "Crown stolen", 8)
      run(W, ns, 0.3)
      local f = ns.Popups.cardsForTest()[1].frame
      mouse(f, true)
      W.state.mouseFoci = { f }
      run(W, ns, 2)
      A.eq(ns.Panel.openForTest(), nil, "no hover-open from a card")
      A.eq(ns.Panel.viewForTest(), "tab")
      -- from the card onto the tab: the tab works as usual
      mouse(f, false)
      local tab = ns.Panel.tabForTest()
      mouse(tab, true)
      W.state.mouseFoci = { tab }
      tab._scripts.OnEnter(tab)
      run(W, ns, 0.6)
      A.eq(ns.Panel.viewForTest(), "full", "the mouse rested on the tab")
    end,

    clicking_a_card_does_what_it_did = function(ns, A, W)
      ready(W)
      local clicked = 0
      ns.Popups.notice(nil, "Crown stolen", "click to see", function() clicked = clicked + 1; ns.Panel.openTab("note") end, 12)
      ns.Popups.clickForTest(1)
      A.eq(clicked, 1)
      A.eq(ns.Popups.visibleCount(), 0, "a click closes it")
      A.eq(ns.Panel.openForTest().by, "note", "a notice can still open the tucked panel")
      local shared
      ns.Quest.shareFor = function(name, title) shared = { name, title } end
      ns.Popups.questRequest("Frostie", "Wanted: Hogger")
      ns.Popups.clickForTest(1)
      A.eq(shared, { "Frostie", "Wanted: Hogger" })
      A.eq(ns.Log.errors(10), {})
    end,

    -------------------------------------------------------------------------------------------------- row or card
    news_to_react_to_is_a_row_the_rest_are_cards = function(ns, A, W)
      ready(W)
      friend(W, ns, "Frostie"); friend(W, ns, "Ginkan")
      W:advance(0.3)
      A.eq(ns.Panel.noticeForTest(), nil, "online: no row")
      W:advance(4)
      A.ok(visible(ns, "Frostie and Ginkan are online"), "online: a card")
      W:advance(6)
      ns.Popups.stepForTest()
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      W:advance(0.3)
      A.eq(ns.Panel.noticeForTest().kind, "levelup", "a level-up: the row with Congrats")
      A.ok(ns.Panel.rowCheerShownForTest(1))
      A.eq(shown(ns, "reached level 13"), 0, "and no card")
      W:advance(13)
      receive(W, ns, "Ginkan", "UPDATE", { tg = "DEAD", zn = "Westfall", sz = "" })
      W:advance(0.6)
      A.eq(ns.Panel.noticeForTest().kind, "died", "a death: the row with Mock")
      A.ok(ns.Panel.rowMockShownForTest(1))
      A.eq(shown(ns, "Ginkan died"), 0, "and no card")
      W:advance(13)
      ns.Layer.relationOf = function(name) return name == "Frostie" and "different" or "same" end
      ns.Bus.fire("LAYER_RELATION", "Frostie", "unknown", "different")
      W:advance(4)
      A.ok(visible(ns, "Frostie is on a different layer"), "a layer change: a card")
      A.eq(ns.Panel.viewForTest(), "tab", "and no row")
      receive(W, ns, "Frostie", "MOCK", { t = "Twiz", x = "lol" })
      W:advance(0.3)
      A.eq(ns.Panel.noticeForTest().kind, "mock", "a mock at me: the row with Mock back")
      A.eq(shown(ns, "mocked you"), 0)
      A.eq(ns.Log.errors(10), {})
    end,

    calendar_notes_and_unanswerable_mocks_get_a_card = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      local today = math.floor(ns.Diary.now() / 86400)
      local soon = ns.Notes.dateKey(ns.CalendarLogic.civil(today + 2))
      receive(W, ns, "Frostie", "CALN", { k = "frost123-3000", d = soon, t = "Stockade", i = "2", b = "Frostie", u = "3000" })
      W:advance(0.3)
      A.eq(ns.Panel.viewForTest(), "tab", "no row")
      local c = visible(ns, "New calendar note from Frostie")
      A.ok(c, "a card")
      A.eq(ns.Popups.textsForTest()[#ns.Popups.textsForTest()].subtext, "Click to open the calendar")
      ns.Popups.clickForTest(#ns.Popups.cardsForTest())
      A.ok(ns.Calendar.isShown(), "a click opens the calendar")
      ns.Modules.set("roasts", "mocks", false) -- no Mock button: no Mock back to answer a congrats with
      receive(W, ns, "Ginkan", "MOCK", { t = "Twiz", x = "Grats", k = "g" })
      W:advance(0.3)
      A.ok(visible(ns, "Ginkan congratulated you"), "a card instead of a row with no button")
      A.eq(ns.Panel.viewForTest(), "tab")
      A.eq(ns.Log.errors(10), {})
    end,

    news_to_react_to_gets_its_card_when_no_row_can_show = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      ns.Modules.set("panel", "keepOpen", true)
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      W:advance(1)
      A.eq(shown(ns, "Frostie reached level 13"), 1, "kept open: the card, beside the panel")
      ns.Modules.set("panel", "keepOpen", false)
      ns.Modules.setEnabled("activity", false)
      receive(W, ns, "Frostie", "UPDATE", { lv = "14" })
      W:advance(1)
      A.eq(shown(ns, "Frostie reached level 14"), 1, "no activity list: no row, so the card")
      ns.Modules.setEnabled("activity", true)
      ns.Modules.setEnabled("panel", false)
      receive(W, ns, "Frostie", "UPDATE", { lv = "15" })
      W:advance(1)
      A.eq(shown(ns, "Frostie reached level 15"), 1, "no panel: the card, from the screen edge")
    end,

    a_pretend_friend_gets_cards_like_the_test_buttons_promise = function(ns, A, W)
      ready(W)
      tc(W, "test fake"); W:advance(8)
      tc(W, "test ding"); W:advance(1)
      A.ok(visible(ns, "Testbuddy (test) reached level 13!"), "the Ding button still shows its pop-up")
      A.eq(ns.Panel.noticeForTest(), nil, "and no row (a fake is never congratulated)")
    end,

    a_fight_starting_keeps_the_rows_out_and_waiting_for_after_it = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      receive(W, ns, "Ginkan", "UPDATE", { tg = "DEAD", zn = "Westfall", sz = "" })
      W:advance(2)
      A.eq(ns.Panel.noticeForTest().kind, "levelup", "the level-up row is out")
      A.eq(ns.Panel.barForTest():waiting(), 1, "the death waits behind it")
      W.state.combat = true
      W:fire("PLAYER_REGEN_DISABLED"); W:advance(5)
      A.eq(ns.Panel.viewForTest(), "tab", "no row in the fight")
      W.state.combat = false
      W:fire("PLAYER_REGEN_ENABLED"); W:advance(3.3)
      local e = ns.Panel.noticeForTest()
      A.eq(e.kind, "fight", "after the fight, both come back")
      A.eq(e.count, 2)
      A.ok(ns.Panel.rowCheerShownForTest(1), "with the Congrats button")
      A.eq(shown(ns, "reached level 13"), 0); A.eq(shown(ns, "Ginkan died"), 0, "and still no cards")
      A.eq(ns.Log.errors(10), {})
    end,

    rows_the_tab_drops_come_out_as_cards = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      -- the panel opened by the mouse: what waited behind the row out is given as a card
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      receive(W, ns, "Ginkan", "UPDATE", { tg = "DEAD", zn = "Westfall", sz = "" })
      W:advance(1)
      local tab = ns.Panel.tabForTest()
      mouse(tab, true); tab._scripts.OnEnter(tab)
      W:advance(0.6)
      A.eq(ns.Panel.viewForTest(), "full")
      A.eq(shown(ns, "Ginkan died"), 1, "the waiting death: a card")
      A.eq(shown(ns, "reached level 13"), 0, "the row that was out was seen")
      mouse(tab, false); W:advance(2); ns.Panel.finishSlideForTest(); W:advance(15)
      -- the panel hidden while a row is out and one waits: both as cards
      receive(W, ns, "Frostie", "UPDATE", { lv = "14" })
      receive(W, ns, "Ginkan", "UPDATE", { tg = "", zn = "Westfall", sz = "" })
      W:advance(1)
      receive(W, ns, "Ginkan", "UPDATE", { tg = "DEAD", zn = "Duskwood", sz = "" })
      W:advance(1)
      A.eq(ns.Panel.barForTest():waiting(), 1)
      tc(W, "hide"); W:advance(0.5)
      A.eq(shown(ns, "Frostie reached level 14"), 1, "the row out: a card")
      A.eq(shown(ns, "Ginkan died in Duskwood"), 1, "the waiting one: a card")
      A.ok(visible(ns, "Frostie reached level 14"))
      tc(W, "show"); W:advance(1)
      -- Keep open switched on in a fight: what was kept for after it comes as cards
      W:advance(15)
      W.state.combat = true
      W:fire("PLAYER_REGEN_DISABLED")
      receive(W, ns, "Frostie", "UPDATE", { lv = "15" })
      W:advance(0.5)
      A.eq(shown(ns, "reached level 15"), 0)
      ns.Modules.set("panel", "keepOpen", true)
      A.eq(shown(ns, "Frostie reached level 15"), 1, "a card, beside the panel")
      A.eq(ns.Log.errors(10), {})
    end,

    a_full_queue_gives_its_dropped_news_a_card = function(ns, A)
      local dropped = {}
      local bar = ns.FeedLogic.newBar({ max = 2, onDrop = function(e) dropped[#dropped + 1] = e.who end })
      for i = 1, 5 do bar:push({ kind = "levelup", who = "F" .. i }, 0) end
      A.eq(dropped, { "F2", "F3" }, "the oldest waiting ones, told")
      A.eq(bar:waiting(), 2)
    end,

    news_to_react_to_with_the_panel_out_or_hidden_in_a_fight_gets_its_card = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      local tab = ns.Panel.tabForTest()
      mouse(tab, true); tab._scripts.OnEnter(tab)
      W:advance(0.6)
      A.eq(ns.Panel.viewForTest(), "full")
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      W:advance(1)
      A.eq(shown(ns, "Frostie reached level 13"), 1, "the panel is out: the card (no row can slide out)")
      mouse(tab, false); W:advance(3)
      ns.Modules.set("panel", "hideInCombat", true)
      W.state.combat = true
      W:fire("PLAYER_REGEN_DISABLED"); W:advance(0.3)
      receive(W, ns, "Frostie", "UPDATE", { lv = "14" })
      W:advance(1)
      A.eq(shown(ns, "Frostie reached level 14"), 1, "hidden in the fight: the card, from the screen edge")
      W.state.combat = false
      W:fire("PLAYER_REGEN_ENABLED"); W:advance(4)
      A.eq(shown(ns, "Frostie reached level 14"), 1, "not again after the fight")
      A.eq(ns.Panel.noticeForTest(), nil)
    end,

    a_level_up_after_my_congrats_is_still_said_once = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      ns.Panel._.cheered.Frostie = true -- (I congratulated Frostie on the last level)
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      W:advance(1)
      A.eq(ns.Panel.noticeForTest().kind, "levelup", "the row")
      A.eq(shown(ns, "reached level 13"), 0, "and no card")
    end,

    the_mouse_on_a_card_keeps_the_panel_and_the_row_still = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      local tab = ns.Panel.tabForTest()
      mouse(tab, true); tab._scripts.OnEnter(tab)
      W:advance(0.6); ns.Panel.finishSlideForTest()
      notice(ns, "Crown stolen", 12)
      run(W, ns, 0.3)
      local f = ns.Popups.cardsForTest()[1].frame
      mouse(tab, false); mouse(f, true)
      run(W, ns, 3)
      A.ok(ns.Panel.openForTest(), "the panel stays out while the mouse is on a card beyond it")
      A.ok(select(2, ns.Popups.clipForTest():GetPoint(1)) == ns.Panel.holderForTest(), "the card did not move")
      mouse(f, false)
      run(W, ns, 1.3)
      A.eq(ns.Panel.openForTest(), nil, "then it slides back as usual")
      ns.Panel.finishSlideForTest(); run(W, ns, 13)
      -- a news row and a card beyond it: the mouse on the card keeps the row
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      W:advance(0.3)
      notice(ns, "Another", 30)
      run(W, ns, 0.3)
      f = ns.Popups.cardsForTest()[1].frame
      mouse(f, true)
      run(W, ns, 15)
      A.eq(ns.Panel.viewForTest(), "peek", "the row stays while the mouse is on the card")
      A.eq(ns.Panel.openForTest(), nil, "and the card never opens the panel")
      mouse(f, false)
      run(W, ns, 1)
      A.eq(ns.Panel.viewForTest(), "tab")
    end,

    mocks_at_me_with_the_model_off_are_said_once = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      ns.Modules.set("roasts", "mockModel", false) -- (no 3D model: a roast card would show the words)
      receive(W, ns, "Frostie", "MOCK", { t = "Twiz", x = "lol" })
      W:advance(0.3)
      A.eq(ns.Panel.noticeForTest().kind, "mock", "the row with Mock back")
      A.eq(shown(ns, "Frostie: lol"), 0, "and no roast card")
      W:advance(13)
      ns.Modules.set("roasts", "mocks", false)
      receive(W, ns, "Ginkan", "MOCK", { t = "Twiz", x = "Grats", k = "g" })
      W:advance(0.3)
      A.eq(shown(ns, "Ginkan congratulated you"), 1, "a congrats with no Mock back: one card")
      A.eq(shown(ns, "Ginkan: Grats"), 0, "not a roast card as well")
      -- a mock about someone else still shows as a roast card
      ns.Modules.set("roasts", "mocks", true)
      receive(W, ns, "Lurabe", "MOCK", { t = "Frostie", x = "haha" })
      W:advance(0.3)
      A.eq(shown(ns, "Lurabe: haha"), 1)
    end,

    cards_show_in_a_fight_and_nothing_is_said_twice_after = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      ns.Panel.barForTest():clearMissed()
      W.state.combat = true
      W:fire("PLAYER_REGEN_DISABLED")
      receive(W, ns, "Lurabe", "STATE", { cl = "PRIEST", lv = "20", zn = "Elwynn Forest", tg = "", ver = "0.1.0" })
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      W:advance(4)
      A.ok(visible(ns, "Lurabe is online"), "a card comes out in the fight")
      A.eq(shown(ns, "reached level 13"), 0, "news to react to waits for the end of the fight")
      A.eq(ns.Panel.viewForTest(), "tab", "no row in a fight")
      A.eq(ns.Panel.barForTest().missed, 2, "both counted")
      W.state.combat = false
      W:fire("PLAYER_REGEN_ENABLED")
      W:advance(3.3)
      A.eq(ns.Panel.noticeForTest().kind, "levelup", "after the fight: the level-up row with Congrats")
      A.ok(ns.Panel.rowCheerShownForTest(1))
      A.eq(shown(ns, "Lurabe is online"), 1, "the online card is not said again")
      A.eq(shown(ns, "reached level 13"), 0, "and the level-up never got a card")
      A.eq(ns.Log.errors(10), {})
    end,

    -------------------------------------------------------------------------------------------------- the number
    the_red_number_says_what_happened = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      ns.Panel.barForTest():clearMissed()
      receive(W, ns, "Lurabe", "STATE", { cl = "PRIEST", lv = "20", zn = "Elwynn Forest", tg = "", ver = "0.1.0" })
      receive(W, ns, "Frostie", "UPDATE", { lv = "13" })
      receive(W, ns, "Ginkan", "UPDATE", { tg = "DEAD", zn = "Westfall", sz = "" })
      for _, who in ipairs({ "Frostie", "Ginkan", "Lurabe", "Pewpew", "Chaos" }) do
        receive(W, ns, who, "MOCK", { t = "Twiz", x = "lol" })
      end
      W:advance(1)
      A.eq(ns.Panel.tabStateForTest().missed, 8)
      local lines = {}
      local tip = W.env.GameTooltip
      rawset(tip, "AddLine", function(_, text) lines[#lines + 1] = (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end)
      rawset(tip, "SetText", function(_, text) lines[#lines + 1] = "TITLE " .. tostring(text) end)
      ns.Panel.badgeTipForTest()
      A.eq(lines, { "TITLE Since you last looked", "Chaos mocked you", "Pewpew mocked you", "Lurabe mocked you",
        "Ginkan mocked you", "Frostie mocked you", "+3 more", "Click the number to see it all on the Activity tab." })
      -- the tab's own tooltip lists them too
      lines = {}
      local tab = ns.Panel.tabForTest()
      tab._scripts.OnEnter(tab)
      local found = false
      for _, l in ipairs(lines) do if l == "8 things happened since you last looked" then found = true end end
      A.ok(found, "the tab's tooltip counts them")
      A.ok(#lines >= 8, "and lists them")
      A.eq(ns.Log.errors(10), {})
    end,

    resting_on_the_number_does_not_open_the_panel = function(ns, A, W)
      ready(W)
      twoFriends(W, ns)
      receive(W, ns, "Frostie", "MOCK", { t = "Twiz", x = "lol" })
      W:advance(14)
      local tab = ns.Panel.tabForTest()
      A.ok(ns.Panel.tabStateForTest().badge, "the red number")
      mouse(tab, true); mouse(tab.badge, true) -- (it sits on the tab's corner)
      tab.badge._scripts.OnEnter(tab.badge)
      run(W, ns, 1.5)
      A.eq(ns.Panel.openForTest(), nil, "no hover-open while the mouse is on the number")
      A.eq(ns.Panel.seeForTest().tab, 1, "the tab is solid under the mouse")
      tab.badge._scripts.OnClick(tab.badge)
      A.eq(ns.Panel.tab(), "activity", "a click still opens the Activity tab")
      A.ok(ns.Panel.openForTest())
      -- off the number, onto the tab: the hover works again
      ns.Panel.closeTab(); run(W, ns, 1.5)
      mouse(tab.badge, false); mouse(tab, false); run(W, ns, 0.2)
      mouse(tab, true); tab._scripts.OnEnter(tab)
      run(W, ns, 0.6)
      A.eq(ns.Panel.viewForTest(), "full")
    end,

    -------------------------------------------------------------------------------------------------- see-through
    the_tab_is_solid_while_a_card_is_out = function(ns, A, W)
      ready(W)
      W:advance(5)
      A.eq(ns.Panel.seeForTest().tab, 0.4, "idle: see-through")
      notice(ns, "Crown stolen", 5)
      A.eq(ns.Panel.seeForTest().tab, 1, "solid at once")
      run(W, ns, 4)
      A.eq(ns.Panel.seeForTest().tab, 1, "while the card is out")
      run(W, ns, 1.8)
      A.eq(ns.Popups.visibleCount(), 0)
      run(W, ns, 2)
      A.eq(ns.Panel.seeForTest().tab, 0.4, "back to idle after it")
    end,

    -------------------------------------------------------------------------------------------------- settings
    one_choice_where_alerts_appear = function(ns, A)
      local d = ns.Modules.get("panel")
      local s
      for _, x in ipairs(d.settings) do if x.key == "alerts" then s = x end end
      A.eq(s.label, "Where alerts appear")
      A.eq(s.choices, { { "tab", "From the crew tab" }, { "top", "Top of the screen" } })
      A.eq(d.defaults.alerts, "tab")
      A.eq(d.defaults.peek, nil); A.eq(d.defaults.barInstead, nil)
      A.ok(ns.Help.SETTING_LINES["panel:alerts"], "its grey line on Basics")
    end,

    every_old_combination_switches_to_from_the_crew_tab = function(ns, A)
      for _, peek in ipairs({ true, false, "none" }) do
        for _, instead in ipairs({ true, false, "none" }) do
          local panel = { scale = 1.2 }
          if peek ~= "none" then panel.peek = peek end
          if instead ~= "none" then panel.barInstead = instead end
          local saved = { panelSince0112 = true, panelTabSince = true, simpleSettings = true,
            modules = { panel = { enabled = true, settings = panel } } }
          local db = ns.DB.init(saved, ns.Modules.list())
          local what = "peek " .. tostring(peek) .. ", barInstead " .. tostring(instead)
          A.eq(db.modules.panel.settings.alerts, "tab", what)
          A.eq(db.modules.panel.settings.peek, nil, what .. ": peek deleted")
          A.eq(db.modules.panel.settings.barInstead, nil, what .. ": barInstead deleted")
          A.eq(db.modules.panel.settings.scale, 1.2)
          A.eq(db.alertsSince, true)
        end
      end
    end,

    the_switch_over_runs_once_and_old_keys_go_at_every_start = function(ns, A)
      local saved = { modules = { panel = { enabled = true, settings = { peek = false } } } }
      local db = ns.DB.init(saved, ns.Modules.list())
      db.modules.panel.settings.alerts = "top" -- the player's own choice afterwards
      db.modules.panel.settings.peek, db.modules.panel.settings.barInstead = true, true -- an older copy wrote them back
      db = ns.DB.init(db, ns.Modules.list())
      A.eq(db.modules.panel.settings.alerts, "top", "never switched twice")
      A.eq(db.modules.panel.settings.peek, nil); A.eq(db.modules.panel.settings.barInstead, nil)
    end,

    the_fade_is_switched_off_once_and_a_later_pick_is_kept = function(ns, A)
      local saved = { modules = { panel = { enabled = true, settings = { idleAlpha = 0.4 } } } }
      local db = ns.DB.init(saved, ns.Modules.list())
      A.eq(db.modules.panel.settings.idleAlpha, 1, "first start: off")
      A.eq(db.fadeOffSince, true)
      db.modules.panel.settings.idleAlpha = 0.5 -- the player's own choice afterwards
      db = ns.DB.init(db, ns.Modules.list())
      A.eq(db.modules.panel.settings.idleAlpha, 0.5, "kept at the next start")
    end,
  },
}
