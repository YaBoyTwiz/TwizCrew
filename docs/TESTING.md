# Testing TwizCrew in the game

TwizCrew v1 is built, and every test outside the game passes. It has **not been tried in the real game yet**. This
list is what to try, with the riskiest things first. You don't have to do it all at once. If something looks wrong,
stop there and tell Claude.

## Before you start

- **Restart the game fully** (not just `/reload`). The game only finds a brand-new addon folder when it starts.
  TwizCrew is already in your AddOns folder: it is a link to the project folder, so after Claude fixes something,
  `/reload` in the game is enough.
- **Turn on Lua error messages** so you can see if something breaks: type `/console scriptErrors 1`.
  (Type `/console scriptErrors 0` to turn them off again before you stream.)
- **When you're done, or something went wrong:** type `/reload`, then tell Claude. TwizCrew keeps a log of what it
  did, and `/reload` writes it to a file Claude can read on this PC:
  `~/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_/WTF/Account/*/SavedVariables/TwizCrew.lua`
- **Friends** can't send you their file. Ask them to type `/tc report`, press Ctrl+C in the box that opens, and
  paste it in Discord.
- **Many checks work alone** with the test buttons: type `/tc test` (or `/tc`, More, **Try it out…**) for
  their window (`/tc test help` lists the same as chat commands). They make pretend friends and pop-ups on your screen only. See
  "Test tools" below.

## Alone (riskiest first)

1. **Does it load at all?**
   - On the character screen, open **AddOns**: TwizCrew should be in the list and not marked "out of date".
   - In the game, chat should say `TwizCrew v0.1.0 loaded. Type /tc for settings.` once.
   - Type `/run print((select(4, GetBuildInfo())))`. It should print **16001**. If it prints a different number,
     tell Claude the number.

2. **No red error pop-ups** while you log in, play for a few minutes, fight something and `/reload`.
   Also no "action blocked" or "interface action failed" message during a fight.

3. **The hidden crew channel.** No longer applies since the guild conversion (there is no channel; see "Guild
   conversion" below, step 8).

4. **The crew panel** (since the crew tab, 2026-11-23: rest the mouse on the small tab on the screen edge to see it,
   or turn **Keep open** on at its top to keep it out like this check expects).
   - It shows up with a dark background, a gold border and the title "TwizCrew". With no friends online it says
     "No crew yet".
   - With Keep open on: drag it somewhere else, then `/reload`. It should come back in the new spot.
   - Right-click its title: a small menu opens. Click something in it, then open it again and click somewhere else
     on the screen, then press Escape: each time the menu should close.
   - Right-click its title and pick **Set my status**: a small box opens with your status in it. Type something and
     press Enter: chat says `TwizCrew: status set to "…"`. Open it again and press Escape: nothing changes.
   - Open the settings (`/tc`), turn on **Show myself in the list**: your own row appears with your class icon,
     level, zone and XP bar.

5. **Class icons.** Your row (from step 4) should show your class icon. `/tc report` says
   `Class icons: atlas` or `Class icons: texture` (both are fine; `none` means no icon could be shown).

6. **The settings window.**
   - `/tc` opens and closes it. Escape also closes it.
   - Esc menu → **Options → AddOns → TwizCrew**: you should see "TwizCrew has its own settings window." and a button
     that opens it. Click the button: the TwizCrew window appears in front; Escape closes it.
   - Hover over a few **(i)** buttons: a short explanation appears. Click one: it stays until you click it again.
   - If the window is taller than your screen, the mouse wheel scrolls it.
   - Turn a few things off and on (for example the **Crew panel** switch): the panel hides and comes back.
   - Change the **Scale** slider and the **Row style**: the panel changes right away.
   - Turn Keep open on, drag the panel somewhere, then click **Reset everything to defaults**. It asks
     "Reset all TwizCrew settings and the panel position?". Click **Yes**: Keep open is off again (the panel is
     tucked into its tab) and the panel's own spot is back to the first one (turn Keep open on to see it).
     `/reload`: still the same.

7. **Chat commands.**
   - `/tc status LF Deadmines` → chat says `TwizCrew: status set to "LF Deadmines"`. `/tc status` clears it.
   - `/tc hide` hides the panel, `/tc show` brings it back.
   - `/tc report` opens a box with the text selected. Press Ctrl+C, paste it somewhere (Discord, Notepad): the text
     should all be there.
   - `/tc help` lists the commands. `/twiz` should still open TwizTracker, not TwizCrew.

8. **What the game tells TwizCrew about you.** Each time, type `/tc report` and look at the line
   "Game says: …" near the bottom:
   - On a flight path → `flying yes`.
   - After typing `/afk` → `away yes` (type `/afk` again to come back).
   - Inside a dungeon → `in a dungeon yes (party)`.
   - In a fight → `fighting yes`; while dead or a ghost → `dead yes`.

## With one friend

Your friend needs TwizCrew too. That means putting it on GitHub for WowUp, which only happens when you say
"publish", and once you've picked the final name (the folder name becomes the addon's name).

Do these **without being in a group** first: that proves guild messages work. Pop-ups stay quiet for the
first 30 seconds after you log in (so logging in doesn't flood you); after that they work normally.

1. **You see each other.** Within about 10 seconds of both being online, each of you is on the other's panel with
   the right class icon, level and zone, and the panel title says "1 of 1 online".
2. **Zone changes.** When your friend goes to another zone, their row updates within a few seconds.
3. **Layers (OTHER LAYER).** Stand in the same zone. Both of you hover your mouse over a few NPCs (or target them).
   - Type `/tc report` on both sides and compare the "Layer: key …" numbers. Different numbers should mean you're on
     different layers (you can't see each other in the world).
   - If they differ, your friend's row gets a red **OTHER LAYER** tag and a pop-up says
     "<friend> is on a different layer". Click the pop-up: it invites them to your group.
   - Joining the group moves one of you to the other's layer. After hovering over a few NPCs again, the tag goes
     away and a pop-up says "<friend> is back on your layer".
   - If the numbers are the same but you really are on different layers (or the other way round), tell Claude:
     the way TwizCrew guesses layers would need changing.
   - **Near a zone border.** Stand next to each other close to the border between two zones, and both hover over
     NPCs on both sides of the border. **OTHER LAYER** should not appear for a friend standing next to you.
   - Have your friend log out and back in while you stay: no "on a different layer" pop-up should come from that.
4. **Death pop-up.** When your friend dies, a pop-up says "<friend> died" with the place.
5. **Offline friend, no chat spam.** Have your friend log off. For the next two or three minutes you should **not**
   see "No player named … is currently playing" in chat. (The **Connection** setting no longer exists since the
   guild conversion.)
6. **A boss fight.** Do a dungeon boss together. Nothing should break. Messages pause during the fight and are sent
   right after, so the panel may lag a little during the fight.
7. **Typed status.** Your friend types `/tc status 50% ^_^ a|b`. You should see exactly that on their row, in quotes
   (including the `|`; if it shows as `||` or looks different in any way, tell Claude).

## Stats, roasts and the awards show

The stats board (Hall of Shame, live roasts, `/tc awards`) is built too, and every test outside the game passes,
including two and three copies talking to each other. It has **not been tried in the game yet**. Do the v1 checks
above first (at least "Does it load at all?"), then these, riskiest first.

Keep Lua errors on while you test (`/console scriptErrors 1`, see "Before you start"), and turn them off again
before you stream.

### Alone

1. **No lag and no errors over a long session.** The counting runs all the time (twice a second), so this matters
   most. Play normally for an hour or more: walk, ride, swim, fight, die, loot, `/reload` once in the middle.
   - No red error pop-ups, no stutter or lower frame rate than without TwizCrew. If you're not sure about the frame
     rate, turn the **Hall of Shame** switch off in `/tc` (Fun) for ten minutes and compare.
   - At the end, type `/tc report` and check the line "Turned off after errors: none". If it names something, tell
     Claude what it says.

2. **The `/tc report` lines.** Type `/tc report` and find these three lines:
   - `Stats: on, steps by speed, detectors off: none`. This is the most useful line for Claude:
     - "steps by **speed**" is the good one. "steps by **position**" means the game's speed reading didn't work, so
       steps won't count inside dungeons. "steps by **off**" means steps can't be counted at all. Tell Claude if it
       isn't "speed".
     - "detectors off" lists the things TwizCrew can't count in Forever, each with the reason in brackets, for
       example `jumps (JumpOrAscendStart missing)`. Copy the whole line for Claude if it isn't "none".
   - `Session: Twiz-… started 9:02 pm (automatic)`: about 20 seconds after you log in, this names the crew session
     (your name and a long number) and the time it started. Before that it says "not decided yet".
   - `Stats sent …, heard …`: when your numbers were last sent to the crew, and when you last got a friend's. Alone,
     "heard never" is normal.

3. **Steps.** Open the Crew panel and click the **Hall of Shame** tab at the top, then **This session**.
   - Walk or run for about a minute. **Marathon Runner** should show you with a few hundred steps (about 8 steps per
     second while running). The number updates every few seconds.
   - Take a **flight path**. While you fly, the steps should **not** go up.
   - Die and run back to your body **as a ghost**. The ghost run should **not** add steps.
   - Ride your mount for a while, then swim: riding counts for **Never Walks** (only once you've travelled about
     1,000 yards), swimming for **Fish**.

4. **Deaths that get a roast.** Each one should show an orange pop-up (a "roast") on your own screen for about 6
   seconds, and add a line to the Hall of Shame. Say which ones worked and which didn't, and what the pop-up said.
   - **A fall death:** jump off something high enough that you fall for **well over a second** and die. Expect a
     roast like "Twiz forgot gravity exists." and **Gravity Tester** on the Hall of Shame. (A normal jump never
     counts as a fall.)
   - **Drowning:** swim deep and stay under until the breath bar runs out and you die. Expect "Twiz tried to breathe
     water. It didn't work." (or a similar line) and **Fish Food**. Swimming too far out to sea until the fatigue bar
     runs out should count too.
   - **Death to a weak mob:** **click on (target)** a monster **5 or more levels below you**, and die while it's
     still your target and alive, within about 10 seconds (easiest when you're nearly dead already, for example
     after a fall). Expect "Twiz died to a level 3 Kobold Miner. Embarrassing." (or a similar line, with the
     monster's real level and name) and **Died to a Weakling** showing "1 death (lvl 3 mob)".
   - **Dying again within a minute** of coming back to life: a "back for more" roast and **Back for More**.
   - After every death, **Professional Corpse** goes up by one. Hover over it: the tooltip shows "Time dead".

5. **The little counters.** Do each once and check the Hall of Shame (switch to **All time** too: it should count
   them as well). Tell Claude which ones didn't go up.
   - **Jump** ten times: **Bunny Hopper** shows 10 jumps.
   - Use your **Hearthstone** and let it finish: **Homesick**.
   - **Loot a grey junk item** from a monster: **Trash Collector**.
   - At a vendor with damaged gear, press **Repair All** (repairing one item at a time doesn't count): **Broke**,
     with the gold, silver and copper you paid.
   - **Abandon a quest** from the quest log: **Quitter**. Abandoning three in one session also gives a roast.
   - **Lose a duel** to a friend (or run away from one): **Duel Loser**.
   - If you play a priest, paladin, shaman or druid: **bring someone back to life**: **Medic**.

6. **The Crew panel tabs and the Hall of Shame.**
   - At the top of the Crew panel: two tabs, **Crew** and **Hall of Shame**. Both work, and the Crew tab looks the
     same as before.
   - On the Hall of Shame: a **This session** / **All time** switch. Under it "Session started 9:02 pm by Twiz"
     (or "All time").
   - One row per award, each with a picture (badge), the award's name, the winner's name in their class colour and
     their number in plain words ("7 deaths", "1g 23s 45c", "2h 10m AFK").
   - Awards nobody has won yet are **greyed** and say "nobody yet". There is never a winner with 0.
   - **Hover** a row: a tooltip says what the award is for and shows the top 3 with their numbers.
   - Everything fits inside the panel, nothing overlaps or runs off the edge. Try it with the **Scale** slider and
     the **Row style** in `/tc` too.

7. **Award titles under names.** In `/tc`, turn on **Show myself in the list**. On the **Crew** tab, the name of an
   award you've won (for example "Professional Corpse") shows as a small line under your name. The setting
   **Award titles on the Crew panel** switches between This session, All time and Off.

8. **The awards show: `/tc awards`.** Try it off stream first.
   - A big dark window with a gold glow opens in the middle of the screen. It says "Getting the latest numbers…"
     for about 5 seconds.
   - Then one award at a time: the badge and the award name, then "and the award goes to…", then the winner's name,
     their number and a one-line joke. A short sound plays (Basics, **Sounds**: Shows only or All).
   - **Space** or a **click** goes to the next one. Check that Space does **not** make your character jump while the
     window is open, and does again after it closes.
   - **Escape** closes it at any time. The window can be dragged somewhere else.
   - Awards nobody won are skipped. **Medic** comes last. The last card says **"That's the show. GG crew."** and the
     next Space or click closes it.
   - `/tc awards all` does the same with all-time numbers.
   - **In a fight**, `/tc awards` doesn't open: chat says "TwizCrew: the awards show waits until the fight is
     over." If a fight starts while it's open, clicking still works.
   - Tell Claude if the sounds are missing or odd (Claude picked the game's ready-check and raid-warning sounds).

9. **`/tc stats reset` asks first.** Type `/tc stats reset`: chat explains and asks you to type
   `/tc stats reset yes`. Nothing changes until you do. With `yes`, all your own numbers (this session and all time)
   go back to 0. Only do this if you don't mind losing them. (The **Reset everything to defaults** button in the
   settings never touches stats.)

### With a friend

Your friend needs TwizCrew too, so this waits until you've said "publish" (see "With one friend" above).

1. **Same session.** Log in, wait about 30 seconds, then both type `/tc report`. The `Session:` line should be
   **exactly the same** on both sides (same name, number and time). If not, wait a minute and try again; if it's
   still different, send Claude both reports.
2. **A roast about a friend.** When your friend falls to their death (or drowns, or dies to a low monster they
   targeted), **both of you** see the same roast line, word for word, with their name. Only one roast per person
   every 10 seconds, so dying twice in a row shows one.
3. **Same awards on both screens.** Both open the Hall of Shame (opening it asks the crew for fresh numbers). After
   a few seconds both boards should show the same winners and numbers. (A friend's numbers otherwise update about
   every 5 minutes, so a board you haven't reopened can be a little behind.)
4. **`/tc session new`** (meant for the start of a stream): one of you types it. Chat says "new session started.
   Everyone's session stats start from 0." Within a few seconds the **This session** numbers are 0 for **both** of
   you, the `Session:` line in `/tc report` is the same on both sides and ends with "(by hand)", and the **All
   time** numbers are untouched.
5. **Turning stats off hides you.** Your friend turns **Hall of Shame** off in `/tc` (Fun). Within a few seconds
   they disappear from your Hall of Shame (both This session and All time), their title goes away, and you see no
   roasts about them. When they turn it back on, they come back with their old numbers.
6. **A wipe in a dungeon.** If your whole group dies in a dungeon within 30 seconds: one "WIPE!" roast for everyone
   and a "Wipe Squad: 1 wipe tonight" line at the bottom of the Hall of Shame.
7. **Leeroy.** In a dungeon, the one who starts a fight while nobody else in the group is fighting gets a point
   for **Leeroy**.

### Things only the game can tell us

Claude built these without being able to check them in Forever. Each one has a fallback, and a broken one should
show up in `/tc report` under "detectors off" instead of breaking the rest. Most are covered by the steps above;
this is the list of what to report:

- **Speed reading** (steps): does "steps by speed" stay, and do steps count **inside a dungeon**?
- **Falling** (fall deaths): does a long fall death give the fall roast?
- **Breath and fatigue bars** (drowning): does drowning, and the fatigue bar far out at sea, give the drowning
  roast?
- **Jumps**: does Bunny Hopper count, and is "jumps" missing from "detectors off"?
- **Hearthstone and resurrection spells**: do Homesick and Medic count?
- **Duel results**: does a lost duel count (and running away from one)?
- **Monster level before death**: does Died to a Weakling work, or does a death to a low monster only count as a
  normal death?
- **Abandoning quests**: does Quitter count when you abandon from the quest log?
- **Sounds**: does the awards show (and a roast, with Basics, **Sounds: All**) make a sound?

### Hall of Shame part 1 (new awards, tabs)

1. Cast a spell with too little mana (or rage/energy), and one out of range. `/tc report`: the "errors" detector is
   on. The Hall of Shame, Oops tab: Out of Juice and Too Far Away each show 1 (pressing it 5 times fast still 1).
   If not: copy the exact red text into a note for Claude (the game's wording may differ).
2. In a group, roll Need on an item and win it: Money tab, Ninja shows 1 Need roll won. Greed doesn't count.
   If not: copy the exact "You won" chat line for Claude.
3. Buy or sell something: Money tab shows your exact gold under Pauper (if you're the poorest) and Money Pit moves
   when you end up with less gold than you started with. Pauper needs 30 minutes played.
4. Walk 100+ yards away from a group member who stays put: Oops tab, Wanderer shows 1 run-off; your friend's
   screen shows the running-off warning about you (if theirs is on). Taking a flight away from group members
   counts one run-off per member who was close; hearthstones, portals, summons and releasing your ghost don't
   count.
5. Say something in party chat and do a /dance: Lazy tab, Chatterbox and Emote Spammer count them.
6. Take a flight path and enter a new zone: Moving tab, Frequent Flyer and Tourist count them.
7. Play 30 minutes below max level: Lazy tab, Snail shows XP per hour (lowest wins). Level up once and check the
   number doesn't jump by a whole level.
8. Click each tab: the right awards show, the subtitle starts with the tab's full name, and the tab you picked is
   still picked after /reload.
9. Inside a dungeon: none of the above causes "turned itself off" in chat.

### Hall of Shame part 2 (stolen crowns, trophies)

1. Play 15+ minutes with a friend, then let them pass you in an award (more deaths, more jumps): a pop-up "<Name>
   just stole <Award> from <you>!" appears within about 5 minutes (numbers are shared every few minutes). Click it:
   the Hall of Shame opens at that award's tab. Several at once: one "N crowns changed hands" pop-up.
2. Live roasts > "Stolen crown pop-ups" off: no more steal pop-ups.
3. After 30+ minutes with a friend, type `/tc session new`: the Hall of Shame's Trophies tab lists the winners of
   the session that just ended. Your friend's Trophies tab shows the same.
4. A friend who was offline when that session ended logs in: within a minute their Trophies tab has it too. A
   friend who left early (logged off before the session ended) gets a record at their next login from the numbers
   they had; once someone who stayed to the end is online, it is swapped for the full version within about 10
   minutes. If the crew logs off one by one instead (nobody ends the session), everyone gets a record at their
   next login; once you have been online together, everyone's Trophies tab shows the version of whoever stayed
   latest, within about 10 minutes.
5. Win the same award two sessions in a row: the Trophies tab's tooltip and your row's tooltip on the Crew tab say
   "streak x2".

### Hall of Shame part 3 (shared show, vote)

You need a friend online with this version, both in the same crew session.

1. Type `/tc awards`: the show opens on your friend's screen too ("TwizCrew Awards: <your name>'s show") and
   follows your clicks: each award appears on their screen when you move to it, and a click during the drumroll
   jumps to the winner on both screens. Their clicks do nothing until the end card.
2. Your friend presses **Escape**: only their show closes. Yours keeps going.
3. Your friend starts a fight, then you start the show and click on a card or two. When their fight ends, the show
   opens on their screen at the award you are on now (straight to the winner).
4. After the last award, everyone gets the vote card "Who's the Clown of the Night?": a button for each person in
   the session in their class colour, but no button for yourself. Click one: it shows your pick and the other
   buttons stop working. The "N of M voted" line goes up on every screen as people vote. After 30 seconds (or as
   soon as everyone online has voted) every screen shows the same result, for example "Clown of the Night: Twiz
   (2 votes)", two names joined with "&" for a tie, or "No clown tonight." when nobody voted. When the 30 seconds
   run out, the buttons fade and stop working. Afterwards, the clown's row on the Crew tab says **Clown of the
   Night** under their name, on every screen that watched the result (a friend who closed the show or wasn't on
   doesn't get it), while award titles are on. After `/tc session new` (30+ minutes, 2+ people) the Trophies tab
   lists "Clown of the Night x1".
5. Start the show again and press **Skip** on the vote card: everyone goes straight to the end card, and the
   Clown of the Night title is gone from the Crew tab (no clown until the next show). The trophy from step 4 stays
   (same session).
6. **Click through the show quickly** (several clicks a second, right to the vote): your friend's screen jumps to
   the latest card instead of playing every one, and they still get the full 30 seconds to vote (their countdown
   starts near 30 and your result comes only after theirs reaches 0).
7. Leave the show on one card for more than a minute: it closes on every screen.
8. Your friend turns off "Watch the crew's awards show" (`/tc`, Fun): start the show
   again, nothing opens on their screen.

## "Tell crew to update" button

Built too, every test outside the game passes (including an old and a new copy talking). **Not tried in the game
yet.** Riskiest first. Most of it only makes sense once friends have TwizCrew (after publishing), but the first two
checks work alone.

### Alone

1. **Does `/reload` load a new version?** This decides whether "Reload now" is enough. Ask Claude to make a pretend
   new version (Claude changes the version number in the files on this PC). Then, in the game, `/reload` (not a
   restart) and type `/tc report`:
   - The first line should say the **new** number (`TwizCrew v0.1.1`, say).
   - The line starting with `Update:` says what the game's own addon list says ("addon list says v…"). Tell Claude
     whether it shows the old or the new number: if it is the old one, the game only reads the addon's list of
     files when it starts, which is why updates that add files ask for a game restart.
   - Ask Claude to put the number back afterwards.
2. **The settings window** (`/tc`), under **Version check**:
   - A **Tell crew to update** button with an (i) next to it, and a **Crew versions** list with your name, "(you)"
     and your version.
   - Next to your name there should be a small **green tick** picture. If you see an empty square, a question mark
     box or nothing at all, tell Claude (the picture name would need changing).
   - Press **Tell crew to update**: chat says "told your crew that v… is out". Press it again right away: chat says
     to wait a few seconds. No error pop-ups.
3. On the More tab there is **Remind me to update** with an (i), on. Turn it off, press **Reset everything to
   defaults**: it is on again.

### With a friend (after publishing)

Easiest when you have just released a new version and your friend still has the old one.

1. **Reload now.** Update yourself in WowUp, `/reload`, then press **Tell crew to update**. Your friend gets a small
   window "<you> says v… is out" with **Reload now** and "If nothing changed, open WowUp and click Update first".
   They update in WowUp, then click **Reload now**: the game reloads, and afterwards **Crew versions** shows a
   green tick next to both of you. If clicking **Reload now** does nothing, or shows "action blocked", tell Claude.
2. **Not updated yet.** Your friend clicks **Reload now** *without* updating in WowUp first. About 5 seconds after
   the reload, their chat says once: "Still on v…. Open WowUp, click Update, then /reload".
3. **In a fight.** Your friend starts a fight while the window is open: **Reload now** goes grey, and clicking it
   only says "not during a fight". Press the button again while they are fighting (after 30 seconds): their window
   only appears when the fight is over.
4. **Ticks and crosses.** While your friend is on the older version, **Crew versions** on your screen shows a red
   cross next to them. When they log off, their version becomes "?".
5. **Only newer counts.** Your friend (on the older version) presses **Tell crew to update**: nothing appears on
   your screen.
6. **Updates that add files** (Claude says so when releasing): the window says "Close and restart the game to load
   it" with no Reload button. After a full restart the version is right.
7. **Turned off.** Your friend turns off **Remind me to update**: when you press the button, no window for them.

## Minimap button

Built, every test outside the game passes. **Not tried in the game yet.** Riskiest first. **Restart the game fully
first** (this update added files, so `/reload` is not enough).

1. **Is it there, and does it look right?** A round button with a gold ring sits on the left edge of the minimap,
   just below the middle, with a shouting-warrior icon inside. If you see a question mark, a green or black square,
   or no button at all, tell Claude. `/tc report` has a line starting `Minimap button:` that says `icon ok` or
   `icon missing`.
2. **No red error pop-ups** at login, while hovering it, clicking it or dragging it.
3. **Dragging.** Hold the left mouse button on it and move the mouse around the minimap: the button should follow
   the mouse around the edge, on the side the mouse is on. If it jumps to a different spot than your mouse, or
   goes off the edge, tell Claude. Let go, then `/reload`: it stays where you put it.
4. **Clicks.** Left-click: the TwizCrew settings window opens; left-click again: it closes. Right-click: the Crew
   panel disappears; right-click again: it comes back. No chat lines for these.
5. **In a fight.** Start a fight with something and left-click the button: the settings window should still open,
   with no "action blocked" message. Close it and finish the fight.
6. **Hover.** A small box says "TwizCrew", what left- and right-click do, "Drag: move it around the minimap" and
   "Crew online: …" (with friends online it counts them).
7. **The minimap's AddOns list** (only if your minimap has one: a small button on or near the minimap that lists
   addons; Questie's or OpenMap's entries are there too). TwizCrew should be listed, with the same icon. Click it:
   the settings open. Right-click it: the panel hides or shows. Hover it: the same box as above, without the drag
   line. If there is no such list, that is fine: nothing to check.
8. **Hide and bring back.** Open the settings (`/tc`), More: a **Show minimap button** switch with an (i). Turn the switch off: the button disappears.
   Type `/tc minimap`: it comes back and chat says "minimap button shown". Type `/tc minimap` again: it hides.
9. **Reset.** Drag the button somewhere else and hide it, then press **Reset everything to defaults** → **Yes**:
   the button comes back, at its starting spot.
10. **Does it cover anything?** If it sits on top of another minimap icon (Questie, the tracking icon, the mail
    icon…), drag it away and tell Claude which icon, so the starting spot can move.

## Test tools ("Try it out")

Pretend friends and pop-ups, so you can check things without waiting for your crew. **Only on your screen:** your
crew never sees them, nothing is saved, and they are gone after **Clear test stuff**, **Reset everything to
defaults** or `/reload`. Pretend names always end in **(test)**. No restart needed (no new files).

1. **Where they are.** Their own small window **Try it out**: `/tc test`, or `/tc`, More, **Try it out…**.
   Fifteen buttons, each with an (i): **Fake friends**, **Copy of me**, **Ding**, **Death pop-up**, **Friend comes
   online**, **Congrats from a friend**, **Layer pop-up**, **Roast pop-up**, three **Try a mock / congrats** buttons,
   **Update notice (reload)**, **Update notice (restart)**, **Walking buddy**, **Clear test stuff**. Drag it, Escape
   or Close closes it. `/tc test help` in chat lists the same as commands (`/tc test fake`, `/tc test ding`...).
2. **No chat spam, no invites.** While you use them, chat should never say "No player named … is currently playing",
   and nobody gets a group invite (that would mean TwizCrew tried to reach a pretend friend).
3. **Each button once.** Press each one: a chat line or a pop-up, no red error. If chat says "that test did not
   work", type `/tc report` and tell Claude.
   - **Death pop-up:** "Testbuddy (test) died" with "Hillsbrad Foothills, Southshore" under it, and a red DEAD tag
     on Testbuddy's row for about 15 seconds.
   - **Layer pop-up:** press it a few times: "Testbuddy (test) is back on your layer", then "… is on a different
     layer", taking turns (about 3 seconds after the press). The OTHER LAYER tag comes and goes with it. Click the
     "different layer" pop-up: it closes and invites nobody.
   - **Roast pop-up:** an orange line about Testbuddy, a different one each press. Pressed again within 10 seconds,
     chat says why nothing showed.
4. **Clear test stuff:** every "(test)" row, the gold **!** and the gold line go away; chat says "test stuff
   cleared." Press it again: "nothing to clear." `/tc report` has a line `Test tools: nothing fake`.
5. **Your crew sees nothing** (when a friend is online): ask them whether a "(test)" name, a pop-up about
   Testbuddy or an "Update available" line showed up on their screen. Nothing should.

## Level progress (XP numbers, hover detail, "Ding!" pop-up)

Built, every test outside the game passes (including two copies where one earns XP and levels up). **Not tried in
the game yet.** Riskiest first. No restart needed (no new files). **You can do the first six alone** with the test
buttons (`/tc` → **Try it out**, see "Test tools" above).

1. **One ding on a real level-up (the riskiest).** Press **Copy of me**: a row "My copy (test)" appears. It is you,
   made from what your TwizCrew tells your crew, through the same code a friend's copy uses. Now play until you
   level up for real. Right after the game's own level-up you should get **exactly one** pop-up (beside the crew tab
   since 2026-12-03; at the top with Where alerts appear on Top of the screen): "**My
   copy (test) reached level N!**" (gold edge on the left) with a small line under it like "Only 47 to go." (Your
   friends see your level-up as your row with a Congrats button instead.) Tell Claude if there was none, or two, or one while only earning XP.
   - Also press **Fake friends** and leave the game running for about 7 minutes: Testbuddy levels up by itself, and
     you should get exactly one "Testbuddy (test) reached level 13!".
   - **Ding** shows that pop-up at once, even right after you log in (normal pop-ups wait 30 seconds after login;
     test ones don't).
2. **The numbers match your own XP bar.** With **Copy of me** on, hover the "My copy (test)" row, then hover the
   game's own XP bar, and compare:
   - "Level 12 · 63%" with your level and the bar's percent;
   - "3,737 XP to level 13" with the bar's numbers (for "6,363 / 10,100 XP" it should say 10,100 - 6,363 = 3,737);
   - "Rested: 2,500 XP" with the bar's rested number (no rested line when you have none).
   The copy updates when your TwizCrew tells your crew (each whole percent, a level-up, a new zone, a fight
   starting or ending), so after a small kill it can be a little behind the bar until the next percent. Your
   friends see the same. If a number is off, kill one more mob, look again, and tell Claude what both said.
   At max level the tooltip says "Max level".
3. **The text fits in each row style.** Press **Fake friends**: Testbuddy, Maxbuddy and Offbuddy appear. Right-click
   the panel title → Row style, and check each style:
   - **Full:** Testbuddy's row has "Lv 12 · 63%" on the right of the purple XP bar; the bar is a bit shorter,
     nothing overlaps. The zone "Hillsbrad Foothills, Southshore" and the status "testing TwizCrew" fit or are cut,
     never drawn past the edge. Maxbuddy says "Lv 60 · max level" with no bar. Offbuddy is greyed out with "Offline,
     last seen 2h ago".
   - **Compact:** "Lv 12 · 63%" in the top-right corner. The long name "Testbuddy (test)" is cut, not drawn under it.
   - **Tiny:** "63%" in the top-right corner.
   - The tags on the top edge (FIGHTING, AFK, OTHER LAYER) still read fine next to the text.
   - Move the **Scale** slider in `/tc` too, in each style.
4. **The little dot.** "Lv 12 · 63%": the dot in the middle shows as a dot, not a box or a question mark.
5. **Hover Testbuddy:** a tooltip with "Testbuddy (test)" in pink (paladin), "Level 12 · 63%", "3,720 XP to level
   13" and "Rested: 2,500 XP". Testbuddy earns XP every 20 seconds: after about 3 minutes "About N min to level"
   appears, and the number goes down as it earns.
   - Hover a tag pill on the row, then move back onto the row: the row's tooltip comes back (or at least nothing
     sticks on screen).
6. **The level-up sound** (`/tc` → Basics → **Sounds: All**; the default is Shows only): press **Ding**: you should
   hear the game's own level-up sound. Tell Claude if it is silent or a different sound.
7. **Switches:** `/tc` → Alerts → **Level-ups** turns the pop-up off (try it with **Fake friends** and
   **Ding**; with Level-ups off, chat says so instead). The level and XP numbers follow **Row style** (no switch
   since 2026-11-23). **Reset everything to defaults** turns it back on (Sounds back to Shows only) and removes the
   pretend friends.
8. **With a friend (later), the real thing:**
   - When your friend levels up, you get one "<friend> reached level N!". Nothing on your friend's own screen (the
     game shows its own).
   - Log in or `/reload` while your friend is already a level higher than last time: no pop-up. Same when your
     friend logs back in after leveling elsewhere.
   - While a friend levels, nobody should see "too many messages" or get disconnected (the XP numbers ride on
     messages TwizCrew already sent).

## Update notice and version number

Built, every test outside the game passes (including an old and a new copy talking). **Not tried in the game yet.**
Riskiest first. No restart needed for this part on its own (no new files).

**Alone, with the test buttons:** press **Update notice (reload)** in `/tc` → **Try it out**. Testbuddy pretends to
have the next version, and the real update notice shows it (nothing is saved and your crew sees nothing). Do checks
1 to 4 and 6 to 7, then press **Update notice (restart)** for the other kind of window, then **Clear test stuff**.

1. **The gold "!" on the minimap button.** A small gold **!** sits at the top-right of the button's icon. Tell
   Claude if it is missing, hidden under the gold ring, far too big, or a box.
2. **The Crew panel's title** says **TwizCrew v…** in small grey after the name. Check it does not run into the
   "x of y online" text on the right, in the **Full** and **Compact** row styles (in **Tiny** the version is left
   out on purpose, the panel is too narrow).
3. **The gold line.** Under the title, a gold **Update available: v…** line. The tabs (Crew / Hall of Shame) and
   the rows must sit below it, not on top of it. Hover it: "Click for how to update". Click it: the small window
   opens.
4. **The pop-up:** "Update available: v…", then "Testbuddy (test) has it." (a friend's name, for real) and what to
   do. Check all the words fit inside the window (none cut off at the bottom or right).
   - **Update notice (reload)**: "Open WowUp and click Update, then press Reload now". Click **Reload now**: the
     game reloads (and the pretend update is gone afterwards). If it shows "action blocked", tell Claude.
   - **Update notice (restart)**: "Close WoW, open WowUp and click Update, then start WoW again", and an **OK**
     button.
   - Close the window and wait a minute: it does not come back by itself.
5. **Only once** (needs a real newer version from a friend): `/reload` while still on the older version: no pop-up
   this time (chat may say "Still on v…" once), but the gold **!** and the gold line are still there.
6. **Minimap tooltip.** Hover the button: the first line says **TwizCrew v…**, and the last line, in gold,
   "Update available: v… (Testbuddy (test) has it)".
7. **Turned off.** In `/tc` → More, turn off **Remind me to update**: the **!**, the gold line and the
   chat line go away, the version number stays. Turn it back on.
8. **Tell crew to update still works** (with a friend). When your friend is the older one and you press **Tell crew
   to update** within 30 seconds of logging in, they get one window ("<you> says v… is out"), not two.
9. **After updating for real:** no **!**, no gold line, no pop-up.

## Find the crew (arrows and meet-ups)

Built, every test outside the game passes. **Not tried in the game yet.** Riskiest first. **Restart the game fully
first** (this update added files, so `/reload` is not enough). Turn on Lua errors (`/console scriptErrors 1`).

### Alone

1. **Does the game tell TwizCrew where you are?** Type `/tc report` outdoors. The line `Find the crew:` should say
   `position ok (map …)` and `facing ok`. If it says `position unknown` or `facing unknown` outdoors, tell Claude:
   arrows can't work without it (facing unknown alone = the arrows work as a north-up compass with an "N").
2. **Walking buddy.** `/tc` → **Try it out** → **Walking buddy** (or `/tc test walk`). On the Crew panel,
   **Walkbuddy (test)** gets a small arrow and "80 yd" next to its name.
   - **Turn around on the spot:** the arrow should turn with you, like a compass needle that always points at
     Walkbuddy. If it turns the wrong way (you turn left, it turns left too, away from where it should point), or
     points backwards, tell Claude: the arrow picture or the turning direction needs flipping.
   - Walkbuddy walks in a circle around you: the arrow keeps moving slowly.
3. **The meet-up from the same button.** A blue-edged pop-up "Walkbuddy (test) wants to meet up", and the **big
   arrow** (top of the screen, a bit right of the middle) labelled "Meet Walkbuddy (test)" with "120 yd". Walk
   north: the distance goes down; at about 20 yards it says "You're here" and goes away.
4. **QuestMaster's arrow keeps working.** With a quest tracked in QuestMaster, do step 3 again: QuestMaster's own
   arrow and its marker in the world should stay on your quest the whole time. Our big arrow is a different colour,
   with a name under it.
5. **Map icon.** Open the world map while the meet-up is on: a small round TwizCrew icon sits 120 yards north of
   you. Hover it: "Meet-up: Walkbuddy (test)", minutes left. Zoom in and out, switch to the continent: it stays on
   the right spot (or hides on maps it isn't on). Same on **OpenMap's** stitched map.
6. **Minimap icon.** The same icon on the minimap, north of you. Walk far away (or zoom the minimap in): it sits on
   the minimap's edge. If you use a rotating minimap (`/console rotateMinimap 1`), it should stay pointing the right
   way as you turn.
7. **Ctrl + right-click on the world map.** Open the map and Ctrl + right-click a spot in your zone: a small menu
   "Meet here: everyone / Cancel" (with "my party" too when you're in a group). The map should **not** zoom out.
   Pick Cancel. Then check a plain right-click still zooms out as normal, and that OpenMap, Questie and QuestMaster
   map clicks still work. On the whole-world map the click says "pick a spot inside a zone".
8. **Big arrow.** Drag it somewhere else; `/reload`: it stays there. Lock the Crew panel: the big arrow can't be
   dragged either. `/tc` → Extras → **Find the crew** → **Big arrow size** changes it.
9. **Clean up.** Press **Walking buddy** again: Walkbuddy, its arrow, the meet-up and the icons all go.

### With a friend (both on this version)

1. **Group up** in the same zone and walk apart: each of you sees an arrow and the distance on the other's row.
   Leave the group: the arrows go away within a second or two. Out of a group, `/tc report` on both sides says
   `group members with positions: 0`.
2. **Click the row arrow:** the big arrow in their class colour with their name; walk to them: "You're here".
3. **Other zone:** one of you rides into the next zone: the row shows a still, dimmer arrow (no distance); clicking
   it gives the big arrow with "Westfall · 1.2k yd" style text.
4. **Party meet-up:** Ctrl + right-click your map → **Meet here: my party**: your friend gets the pop-up, the big
   arrow and the icons. A third friend who is **not** in the party gets nothing.
5. **Everyone meet-up:** → **Meet here: everyone**: friends outside the party get it too. A friend who logs in
   during the next 15 minutes gets it a few seconds after logging in.
6. **Clearing:** right-click the icon on the map (or `/tc meet clear`): it goes away for everyone.
7. **Dungeon:** go into a dungeon together: no arrows inside, no errors.

## Minimize, activity feed, peek and chat lines

**Replaced in part by the crew tab (2026-11-23):** the minimize button, the minimized title bar, its notices and
the peek are gone, so checks 1 to 8, 12 and 13 below no longer apply as written; their new versions are in "The
crew tab" at the end. Checks 9 to 11 (chat lines, the Recent list, a real friend) still apply ("minimized or not"
now reads "tucked away or kept open").

New in the version after 0.1.23 (not released yet). **Needs a game restart** (three new files, a new key binding):
copy the addon in and restart the game, a `/reload` is not enough. Riskiest first. Pretend events (`/tc`, **Try it
out**, or `/tc test ...`) work for most of it without a friend.

1. **Does it still load?** No red errors at login, and the panel looks as before (one more small minus button at the
   far right of the title bar). In **Compact** and **Tiny** row styles the title bar must not overlap: the AFK button
   must not sit on top of "TwizCrew". Tell Claude which style looks cramped.
2. **Minimize.** Click the minus button on the title bar: the panel becomes just the bar (title, "N of M online", a
   plus button), same place, same width, nothing jumps. The What's new line (and the gold update line, if any) are gone.
   Click the plus (or the title) and it is all back. `/tc mini` and the key (Esc > Options > Keybindings > AddOns >
   TwizCrew > "Minimize or restore the crew panel") do the same. Right-click the bar: the menu has "Restore the
   panel". `/reload` while minimized: it comes back minimized.
3. **Minimize with the panel growing up.** Settings > Panel > **Grow direction: Up**, drag the panel near
   the bottom of the screen, minimize and restore: the title bar must stay exactly where it was.
4. **Bar notice.** Minimize, then **Try it out > Fake friends**, then **Ding**: for about 6 seconds the bar shows
   "Testbuddy (test) reached level 13" (name in class colour) with a soft gold glow, and a red **1** appears left of
   the plus. Press **Death pop-up**, **Friend comes online** and **Congrats from a friend** quickly one after the
   other: they show one after another, none is skipped. The red number counts up; clicking it opens the **Recent
   activity** window and clears the number. Restoring the panel clears it too.
5. **Peek.** While minimized, the notice above also drops the panel open under the bar with only that friend's row
   (after a Ding it has a **Congrats** button), for 5 seconds, then it closes. Keep the mouse on it: it stays open
   until you move away. Turn **Peek at the friend** off (Basics): no drop-open, the bar notice still shows. Change
   **How long to peek** (Panel). **Never in a fight:** press a pretend event while you are fighting
   something: the bar shows the text, but the panel does not open.
6. **Click the notice.** Ding while minimized and click the bar text: same as clicking the level-up pop-up (a
   congrats goes out). A pretend friend is never congratulated or whispered; use a real friend for this check.
7. **No doubling up.** Minimized, press **Ding**, **Death pop-up** and **Friend comes online**: no pop-ups, only the
   bar. Restore the panel and press them again: pop-ups as always. Minimize, turn **Show news on the bar, not as
   pop-ups** off (Panel): both show. Layer pop-ups and roasts always still pop up.
8. **Open while my mouse is on the bar.** Turn it on (Panel), minimize, hold the mouse on the bar: the whole
   panel opens; move away: it shrinks back. Off by default.
9. **Chat lines.** Press **Ding**, **Death pop-up**, **Congrats from a friend**: each prints one line in your chat
   (`TwizCrew: ...` in gold, the name in class colour; the congrats shows the words in quotes). **Friend comes
   online** prints nothing (off by default). Set **News in my chat** (Basics) to **Off**: no lines; to
   **Everything**: **Friend comes online** and roasts print too. Chat lines should print whether the panel is
   tucked away or kept open. Nobody else ever sees them, and nothing is typed into any channel.
10. **Recent activity.** `/tc recent` and the crew tab's right-click menu open the list (since 2026-11-23 no longer
    the wrench menu or a settings button; **Clear the list** is a red button in the window itself): newest first,
    class icon, "just now" / "5m ago", the line. Mouse wheel scrolls (more than ten lines). **Press Escape** closes it. `/reload`: the list is still there (the pretend ones are not). **Clear test
    stuff** removes the pretend lines. Open it for the first time in a fight: chat says it opens after the fight.
11. **With a real friend** (both on this version): their level-up, death, login and logout show in the list; a
    congrats and a mock they send you show with the words; after you press **Congrats** on their row, the list says
    "You congratulated ...". A friend logging in within two minutes of leaving (a /reload) is not listed. The first
    30 seconds after your login nothing is listed for logins, deaths and level-ups.
12. **Reset to defaults** brings the panel back from minimized and puts all the new switches back (peek on, 5 s,
    mouse-on-bar off, bar-instead-of-pop-ups on, chat on with died / level-up / congrats / mock). The list stays.
13. **Fade, lock, hide in fights** (all in Settings) still work with the panel minimized, and the notices stay fully
    visible when the panel is faded.

## Hardening pass (2026-11-12)

Nothing here is new to look at; these are fixes. None of it has run in the game. Riskiest first.

1. **Does everything still load?** The release adds files, so **restart the game** (not `/reload`). Chat says
   `TwizCrew v… loaded` once, and there is no red error. Open `/tc`, the calendar (`/tc cal`), the Recent window
   (`/tc recent`), the test tools (`/tc test`) and right-click a row and the panel title: every window and menu that
   was there before is still there. (The panel, the calendar and the test tools were split into more files.)
2. **Dungeon:** go into a dungeon with a friend and fight. The panel stays, nothing says "hit a problem and turned
   itself off", and after `/reload` `/tc report` shows no new lines under **Problems**.
3. **`/tc report`:** it has a **Problems** part (empty is good) and a line `Messages this session: …` with counts.
   If `send failed` is in that line with a number that keeps growing, tell Claude (the game may be throttling).
4. **With a friend, both on the new version:** die, then come back to life. The DEAD tag shows and goes on their
   screen. Stand in different zones for a few minutes: each other's zone stays right.
5. **Stats board with a friend:** open the Hall of Shame while they play. Their numbers never jump to 0 and back,
   and no "stole the crown" pop-up shows for a crown they did not really take.
6. **Calendar with a friend:** write a note with accents or emoji that fills the box (it stops at about 100
   letters, fewer with accents). It shows on their screen within a few seconds. Add a comment: same.
7. **Mixed versions:** with one friend still on v0.1.23, you still see each other online, each other's stats and
   notes. Note anything that only breaks in that mix.
8. **Mock show:** `/tc test` → Try a mock, drag the pop-up somewhere, close it, try again: it opens where you left
   it, and Live roasts stay on.
9. **Scale:** `/tc` → change Scale. The panel grows or shrinks in place; its corner does not move.
10. **Forget a friend:** right-click an offline friend → **Forget this friend**. They are gone from the Offline
    list and the all-time board. `/tc forget Name` does the same. (If they log in again they come back.)
11. **A module that broke comes back:** only if you ever see "…hit a problem and turned itself off": five minutes
    later it should be working again without `/reload`. Tell Claude either way.

## Guild conversion (2026-11-21)

TwizCrew now talks through your guild instead of the hidden channel. **None of this has run in the game.** Riskiest
first; stop at the first thing that looks wrong and tell Claude. You need the branch loaded (a `/reload` is enough)
and, for most checks, one guildmate online who also runs this version. Turn on `/console scriptErrors 1` first.

1. **`/tc guildtest`, with one other member online.** Type it once; it takes about 8 seconds. Typing it again within
   10 seconds only says "Wait N seconds before testing again." Lines, in this order:
   - Only while TwizCrew is not using this guild's data, a first line says why, for example `TwizCrew is not using
     this guild's data yet: it waits for the full guild list. If this stays, open the guild window and tick Show
     Offline Members.` or `... it has older saved data. Type /tc guild to choose what to do with it.` Normally there
     is no such line; if there is one, write it down.
   - `The game names the guild "<your guild>".` Bad: `The game gives no guild name.` **Tell Claude** (the addon then
     keeps one shared set of data for all your characters).
   - `Guild list: N counted, M readable, offline members included: yes.` N is how many members the game counted, M
     how many the addon could read. Good: M equals N (or is close) and `yes`. If it says `offline members included:
     no` (M is about the number online): open the guild window, tick **Show Offline Members**, run `/tc guildtest`
     again, and **tell Claude** what it said before and after (TwizCrew hides or forgets nobody, and does not decide
     about old data, until the list holds the offline members). `cannot tell`, or `?`: tell Claude.
   - `You are in the guild <name>: X members, Y online.` Good: plausible numbers. If instead you see
     `You are in the guild <name>, but the guild list has not loaded yet.` followed by `The guild list has not loaded
     yet, so there is no name to show.`, wait a minute and run it again (the addon asked the game for the list).
   - `A guild list name looks like "<First Last>", and zones are given / not given.` Write down what you see.
   - `Guild send: accepted; my own copy heard it back, sender shown as "<name>".` This is the big one: it says guild
     messages are delivered. Bad: `refused (result code ...)` or `did not hear it back`: **tell Claude, the whole
     conversion depends on it.** The name in quotes is how the game writes a sender on a guild message.
   - `These answered: <Name> in 0.4 s (whisper sender shown as "<name>").` Good: your guildmate's name and a short
     time. Bad: `Nobody answered (nobody else online with TwizCrew, or guild messages are not delivered).`, or
     `Nobody answered. If a friend with TwizCrew is online, replies may not be reaching you: the game gave only a first
     name.` while they are online with this version: **tell Claude.** (While TwizCrew is not using this guild's data
     this line reads `Answers cannot be counted while TwizCrew is not using this guild's data. See /tc guild.`)
   - A last line about chat lockdown (whether the game's lockdown check exists). Just report it.
2. **After `/reload`, a member with the addon appears.** Open the panel (`/tc show`). Your guildmate shows up within a
   minute, in the Guild online list (the bar "Guild online (N)": click it to open) or under your party if grouped.
   A friend from your old (v0.1.24) panel is pinned by itself: it has a gold star and sits in the main view (under the heading "Pinned" when a party or other rows are shown too).
3. **The first login after the update: does the old data attach by itself?** Look for your friends, stats, trophies
   and calendar notes from v0.1.24 (the Hall of Shame, `/tc cal`). Two outcomes are fine:
   - It attaches quietly (most of your saved friends are in the guild): everything is there, and **all the old
     friends are pinned** (a star on each row) in the main view.
   - Chat says: `TwizCrew has saved data from before it used guilds. If <your guild> is your crew's guild, type /tc
     guild use. To start fresh for <your guild>, type /tc guild new.` Nothing is lost. Type `/tc guild use`. The
     friend count is in two places: `/tc guild` shows each saved set with its number of friends, and if too few of
     them are in the guild `/tc guild use` answers `Only a of b saved friends are in <guild>. If this really is your
     crew's guild, type /tc guild use yes.` Normally you then type `/tc guild use yes`. After it, friends and stats
     are back and the old friends are pinned. (Do not type `new` here unless you want to start empty.)
   Tell Claude which one happened and the numbers.
4. **A non-member with the addon.** Ask someone not in your guild (same realm) to run the addon. They must not appear
   on your panel, and their mock or update notices must show nothing. (Skip if nobody can.)
5. **Panel look.** Sections top to bottom: my party, pinned, "Guild online (N)" bar, "Offline (N)" bar. Click the
   Guild online bar: it opens and stays as you left it after `/reload`. Click the green **+** on a row to pin it: it
   moves up; click the star to unpin (the row menu also has Pin to main view / Unpin). Members without the addon are
   dimmed with "no addon". A party row has the **+** too (left of it sits the arrow, they must not overlap); pinned,
   that member stays in the main view after the group ends. With no party and no pins the Guild online list starts open. Right-click the title bar:
   "Row style" there switches Full, Compact, Tiny, one step on each click; check all three: the **+** and the star
   must not sit on the Mock or Congrats buttons and must not look cut off. The header reads "N here · M online"
   (with a middle dot; "here" counts you). The star should be the raid-target star.
6. **Notices.** A guildmate who is not pinned and not in your party levels up: no pop-up, but the line is in the
   Recent list (`/tc recent`). Pin them, level up again: the pop-up shows. In `/tc`, the panel setting "Tell me
   about" has two choices, "My party and pinned" (default) and "Everyone in the guild". The Congrats button on a row
   works for anyone.
7. **A dungeon run with a guild party.** Go in, fight, come out. No red errors, and after `/reload` `/tc report` shows
   nothing under **Problems**.
8. **The old hidden channel is gone.** The addon leaves it on the first login (about 5 seconds after login); after
   that `/chatlist` (or the chat window's channel list) no longer shows the old TwizCrew channel, and after a
   `/reload`, `/tc report` shows no line with "comm" under **Problems**.
9. **An alt in another guild, or in no guild.**
   - Another guild: chat says `TwizCrew keeps separate data for each guild. Type /reload to switch to <that guild>.`
     (or `TwizCrew: <guild> has its own saved data. Type /reload to switch to it.`). Type `/reload` once; after it the
     alt has its own data, and the first time chat says `TwizCrew: <guild> starts with new TwizCrew data. You have
     other saved sets: type /tc guild.`
   - No guild: **no chat line**; the panel says `TwizCrew works inside a guild. Join one and it starts by itself.`
   - No red errors either way. Then log the main back in: friends and stats are untouched, and `/tc guild` on the main
     lists the alt's guild as a kept set.
10. **`/tc guild` reads sensibly.** It shows this character's guild, then "saved data" with numbered sets (0 is the
    one in use, with name, how many friends, last seen), and one line on what to type next if anything. Only read it.
    Do **not** try `new` or `load` on your main: they change which data is in use (nothing is deleted, but it is a
    recovery tool). Claude will say if you need them.
11. **Two members with the same first name** (only if your guild has such a pair). Both show on the panel, with
    separate stats; a mock aimed at one does not land on the other. `/tc forget` with the shared first word asks
    "which one?" and wants the full name.
12. **`/tc report`.** Under **Connection** it says "through the guild <name>" (or why nothing is sent); under **Guild**
    one line with your guild, member count and the result of the test (or "guild test not run").
13. **`/tc guild` right after login.** Type it about 10 seconds after logging in on your main (sooner, it may still say it has no guild name yet): the first line is
    `TwizCrew: this character's guild: <your guild>` and set 0 reads `0: <your guild> (in use), N friends ...`.
14. **A dungeon, with a guildmate outside.** Go into a dungeon alone or with a party while a guildmate with the addon
    stays outside. After 4 minutes inside: they still see you online on their panel; your `/tc report` (typed inside)
    says `Connection: through the guild <name>`; and you never appear as a row on your own panel.
15. **A friend who never had anyone on their old panel.** Ask one friend whose v0.1.24 panel was always empty what they
    see at their first login with this version. Good: no chat line about old data, and TwizCrew just works in the
    guild. Bad: `TwizCrew has saved data from before it used guilds...`: tell Claude.
16. **A guild change is noticed at login.** On an alt, leave its guild (or join another) and log out; log back in.
    Within about 10 seconds TwizCrew notices: the `Type /reload to switch to <guild>` line for another guild, or, for
    no guild, the panel line `TwizCrew works inside a guild. Join one and it starts by itself.` (the panel says
    `Waiting for the guild list…` for the first 10 seconds).

**Three things only the game can tell**; please write down what you see (`/tc guildtest` and `/tc report` help):
- What `UnitName` gives for a party member: one word ("Chaos") or two ("Chaos Deathbringr").
- Whether the guild list gives GUIDs (the addon works without, but identifies people more safely with).
- Whether offline members are in the guild list when the game's "Show Offline Members" box is unticked: `/tc
  guildtest` says `offline members included: no` then. TwizCrew depends on it: until the list holds the offline
  members it hides and forgets nobody and does not decide about old data (the panel says `Waiting for the full guild
  list. If this stays, open the guild window and tick Show Offline Members.`).

## Calendar button next to the tabs (2026-11-22)

Restart the game first (the files changed). Alone:

1. **The button is there.** Under the panel's title bar: `Crew`, `Hall of Shame`, `Calendar`. The small scroll icon
   that used to sit in the title bar is gone. No red error.
2. **It opens the calendar.** Click `Calendar`: the calendar window opens and the panel stays on its tab. Click it
   again: the window closes. Hover it: the tooltip says "Crew calendar".
3. **Narrow panel.** `/tc`, set the rows to tiny: the button says `Cal` and nothing overlaps or sticks out of the
   panel. Back to full rows: `Calendar` again.
4. **Stats off.** Turn "Stats & Hall of Shame" off in `/tc`: the bar stays with `Crew` and `Calendar`. Turn the
   calendar off too: the bar is gone. Turn both back on.

With a friend (any version with the calendar; only your copy needs this build, the pulse needs someone else's
note or answer):

5. **A new note pulses.** With your calendar closed, a friend adds a note for today or later. A soft gold glow
   fades in and out behind `Calendar` about every second and a half, and the word is brighter. Tell Claude if it is
   too faint, too strong or too fast.
6. **Opening it stops the pulse.** Open the calendar any way (`/tc cal` too): the glow stops at once.
7. **Answers on your note pulse.** You write a note; the friend clicks Going (or writes a comment) on it: it pulses.
   The friend only opening your note does not.
8. **Not for other people's chat.** Two friends commenting on a note that is not yours: no pulse.
9. **It is remembered.** A friend adds a note, you `/reload` (or log out and in) without opening the calendar: it
   still pulses.
10. **Tucked away (since the crew tab).** While it pulses, let the panel tuck into its tab: nothing pulses behind
   the closed tab. A new note from a friend while the panel is tucked slides out of the tab as "New calendar note
   from ..." instead. Rest the mouse on the tab: the button pulses on the slid-out panel.

## Calendar: Events and Play times (2026-11-22)

**Restart the game fully** (a file was added; `/reload` is not enough). Alone:

1. **It opens on Events.** Click `Calendar` on the panel (or `/tc cal`): two tabs, `Events` and `Play times`, and
   Events is the one open. The month shows no class icons and no hours. No red error.
2. **Notes on the month.** Add a note for today and two more for a day next week (`+ Create note`, or right-click a
   day). Each shows as a small line on its day: icon, time if it has one, the first words. A fourth note on one day
   makes the last line `+2 more`. Tell Claude if the words are too small or cut off badly.
3. **A dungeon run.** Create a dungeon run: its artwork fills the day, with the time and name on it.
4. **A day's list.** Click a day with notes: tall rows, one per note, with who wrote it. Click a row: the note
   opens as before. `Back to the month` goes back to the Events month. Past days look dimmer than today.
5. **Play times.** Click the `Play times` tab: the month with class icons and hours, and no notes or artwork on it.
   Click a day: the timeline, without a notes list under it. `Month` and `Usual times` next to the tabs switch
   between the month and the usual times, and they do not overlap the time zone text on the right.
6. **Across.** On a timeline, `This day's events` goes to that day on Events; on a day's events, `Who played this
   day` goes to its timeline. A note with a time still shows as a small mark under the timeline.
7. **It always opens on Events.** Leave the window on Play times, close it, open it again: Events.

With a friend:

8. **"new".** A friend adds a note for today or later. On the Events month that day has a gold `new`; in the day's
   list the note says `new`. Open the note: both are gone. Tell Claude if `new` is too easy to miss.

## Calendar: time zones (2026-11-22)

`/reload` is enough if the game was restarted since the Events / Play times change. Alone:

1. **Your zone by name.** Open the calendar: the top right says `Your time zone: CST` (not `UTC-6`). No red error.
2. **A new note.** Create a note with a time and open it: the line under the title says the time with `CST` after
   it. `+ Create note` says `your time (CST)`.
3. **The note from before.** The event you made earlier still shows its time, now with `CST`.

With a friend in another time zone (both on this build):

4. **Both times.** They add a note with a time. Your note window says your time and theirs, like
   `7pm CST your time · 8pm EST for Frostie`; the day's list says `8pm EST their time` after their name. Tell Claude
   if the line is cut off at the edge of the window.

## Calendar: edit and remove notes (2026-11-22)

`/reload` is enough if the game was restarted since the Events / Play times change. Alone:

1. **The note from the other computer.** Right-click the day of the City of Dalaran run (made on your other
   install): the menu has `Edit: ...` and `Remove: ...` for it. No red error.
2. **Edit.** Pick `Edit`: the window says `Edit note` and holds the note's day, time, dungeon and words. Change the
   time, `Save changes`: the same note shows the new time (not a second note).
3. **A day's list.** Click a day with a note of yours: its row has `Edit` and `Remove` buttons; right-click the row
   for the same choices. The buttons do not cover the words.
4. **The note's window.** Open a note of yours: `Edit my note` sits next to `Delete my note`.
5. **Remove.** Add a test note, right-click its day, `Remove: ...`: it is gone.

With a friend:

6. **They see the edit.** Edit a note they can see: their copy changes to the new words and time.

Review fixes (2026-11-23, branch `pin-party`):

7. **Not "new" any more.** The note from your other install has no gold "new" on the Events month or in the day's
   list, before and after you open it.
8. **A namesake's note.** A guild member whose first name is one of your characters' but who plays another class
   adds a note: you see `Open: ...` for it, never `Edit` / `Remove`, and it shows "new". Your own note from the other
   install (same character, same class) still has `Edit` and `Remove`.

## Calendar size (2026-11-22)

`/reload` is enough if the game was restarted since the Events / Play times change.

1. **Bigger.** Open the calendar: it is clearly bigger than before and all of it is on the screen. Tell Claude if it
   is too big or still too small for a default.
2. **The slider.** Settings, the calendar's part, `Calendar size`: drag it with the calendar open. The window
   changes at once; the words stay sharp.
3. **Fits and stays put (review fix, 2026-11-23).** Drag the calendar near a corner, then move the slider: the
   window grows and shrinks around its middle and does not jump across the screen. At the top of the slider the
   whole window is still on the screen from top to bottom.

## Colored event days (2026-11-22)

`/reload` is enough if the game was restarted since the Events / Play times change.

1. **Colors.** On the Events month: a day with a plain note is tinted gold with a gold edge, a dungeon run has a
   blue edge around its artwork, a raid a purple one. Empty days are dark, with no edge.
2. **At a glance.** Look at the month from a step back: the planned days should be the first thing you see. Tell
   Claude if the color is too weak or too strong, and if the note words are still easy to read on the gold.
3. **Today.** Today's square still shows its gold line on top, with or without an event.

## Quest list (2026-11-22)

**Restart the game** (a new file was added; `/reload` is not enough). You need a friend who also has this version;
with a friend on the released version only step 6 can be checked.

1. **The menu.** Hover a friend's row, then right-click it: there is a line "Their quests (N you can get)". The
   first time it may say "(asking...)": close the menu and right-click again a second later.
2. **The list.** Click that line: their quests open in a window (since 2026-11-23; see "Quests by zone and asking
   for several" below for the window itself). Compare it with your friend's real quest log: is anything missing or
   wrong?
3. **Asking.** Covered by "Quests by zone and asking for several" below.
4. **The tooltip.** Hover their row: a green line "Can share N quests with you".
5. **The heads-up.** Leave the group, then group again: a pop-up "<Name> has N quests you can get" and a chat line,
   once. Click the pop-up: their quests window opens. It should not come back each time they pick up a quest.
6. **A friend on the old version.** Their line stays "Their quests (asking...)", and the window says they may
   have an older TwizCrew. "Ask to share" for the quest on their row still works as before.
7. **Keeping up.** While grouped, your friend accepts a new quest: a few seconds later it is in their list on your
   side (right-click again).
8. **Switches.** Settings, Alerts: "Quests my group can share" off = no pop-up. Panel: "Share my
   quests" off on your friend's side = their list is empty on yours, and an "Ask to share" from you gets no pop-up on
   their side (one switch for both since 2026-11-23).
9. **A refused share (the one to check first without Questie).** Ask a friend for a quest you are too low for (or
   whose earlier quest you have not done). After they click their pop-up, your chat should say "TwizCrew: <Name>
   couldn't share "<quest>": you can't take it yet (too low, or an earlier quest is missing)", and that quest
   should now be a "Can't share" line in their list. On their side the game itself prints a line like "<You> is not
   eligible for that quest": **if nothing arrives on yours, tell Claude the exact words their game printed.**
10. **Tell Claude:** is the count right without Questie (it can count quests you are too low for)? Is the pop-up
   useful or annoying?
11. **Not too many messages (review fix, 2026-11-23).** Type `/tc debug` (technical messages on; again turns them off),
   then group with two friends on this version. Right after grouping your chat shows your list going out once
   (`send QLA via PARTY`) and no `send QLA via WHISPER` to those two right after it. Turn in two quests quickly: one
   more `send QLA via PARTY`, not two. Their lists still show on your side (step 1).

## Quests by zone and asking for several (2026-11-23)

**Restart the game** (two files were added; `/reload` is not enough). You need a friend on this version, in your
group, with a few quests in two or more zones. Without Questie a quest you are too low for still shows as one you can
get. Unknowns first:

1. **One click or one per quest (the big unknown).** Tick 3 of their quests and press "Ask for 3 quests". Your friend
   gets one pop-up "<You> asks for 3 quests" and clicks it once. Do all 3 offers reach you, one after the other, each
   about a second after you answer the last one? **Tell Claude which happened:** (a) all 3 came from the one click;
   (b) after the first, your friend got a pop-up "Share next quest (2 of 3)" for each next one (the game wanted a
   click), and maybe a "TwizCrew has been blocked from an action" message once; (c) only the first came and nothing
   else happened (then Claude sets `QuestAsk.AUTO_NEXT = false` in `Crew/QuestAsk.lua`). **Your friend watches for
   the game's own dialog "TwizCrew has been blocked from an action only available to the Blizzard UI"** (it comes
   with `ADDON_ACTION_FORBIDDEN`): tell Claude if it shows, and its exact words.
2. **Their answer lines.** Decline the second offer: your chat says "<Name> couldn't share "<quest>": you declined
   it", and the third offer still comes. On their side the game prints a line: if yours says nothing, tell Claude the
   exact words. Also tell Claude if their game prints "<You> has accepted your quest" when you take one.
   Then the ones that end it: with your quest log full, ask for 2: one line "<Name> stopped sharing (your quest log
   is full). You got 0 of 2 quests.", not a line per quest. Leave an offer open for a minute without answering: the
   share stops ("no answer to the last offer") and no second offer comes on top of it.
3. **The headings.** Open their quests (right-click their row, "Their quests"): headings like the ones in their own
   quest log (the zone names), the zone you stand in first with "(you are here)". Compare with their quest log: same
   headings, each quest under the right one? (A collapsed heading in their log may hide its quests: tell Claude.)
4. **The ticks, colours and marks.** A box beside each quest you can get (green); quests you both have are blue
   with two small shields, quests you already did grey with a tick, the rest red with a cross, each with its reason
   at the end. Tell Claude if a mark is a blank, white or green square, too small to see, or a colour hard to read,
   and if the key line under the list fits on one line. Each heading counts: "(3 you can get, 2 you both have)".
   "Tick this zone" ticks all of a heading, then reads "Untick this zone". The button says "Ask for N quests" and
   follows the ticks; with nothing ticked it is grey.
5. **Only this zone.** Tick it: only the zone you are in stays. Keep the window open and walk into another zone:
   "(you are here)" moves without closing it. Walk to a zone where they have nothing: one line
   "<Name> has no quests in <zone>." After a /reload the box is off again.
6. **Scrolling and Escape.** With a full log the mouse wheel scrolls the list ("Scroll for more" under it). Escape
   closes the window. Open and close it in a fight: no error.
7. **The end.** When all offers are answered your chat has one line "You got N of 3 quests from <Name>." and the line
   next to the button says the same. The quests you did not get stay ticked. Your friend's open quest log keeps the
   quest it had picked (it does not jump to each shared quest). While it runs the button reads "Stop asking"; press it once to see that your
   friend's copy stops (no more offers).
8. **No group.** Leave the group and press the button: the usual "quest sharing only works in a group" line, nothing
   is sent.
9. **A friend on v0.4.1 or older.** Their window shows one list without headings and without "Only this zone". Tick
   two and ask: your chat says they have an older TwizCrew and you ask one at a time; they get the usual pop-up for
   the first, and the second only after you answered the first offer (at least 20 s after the first ask). Ignore
   one of their pop-ups: 45 s later you are asked once more, then a line says it was skipped.

## While you were away (2026-11-23)

**Restart the game** (new files; `/reload` is not enough). Tick "Show Offline Members" in the guild window.

1. **No card the first time.** Log in, play a minute, log out. Nothing shows: there was nothing to compare yet.
2. **The card.** Log in again 12 hours or more later (or the next day). About ten seconds after login a card
   "While you were away" shows, with "You were gone ... hours" or "... days" under the title. Check its lines
   against the guild window: who leveled ("Name 27 -> 30"), who joined, who left. Members without TwizCrew count too.
3. **Nothing to say.** If nothing changed (and no new notes), no card shows at all.
4. **Clicks.** A click anywhere closes it. A "new calendar note" line opens the calendar; a crown line ("Chaos took
   Money Pit from Frostie") opens the Hall of Shame, all-time, at that award. After that, the wrench menu has "While
   you were away": it shows the card again.
5. **Waits.** Log in inside a dungeon after a long break: no card until you walk out (then within a few seconds).
6. **Switch.** Settings, Today's recap, "Show what changed while I was away" off: no card.
7. **An alt in another guild** never gets lines about this guild (each guild keeps its own list).
8. **"Show Offline Members" unticked (review fix).** Untick it in the guild window, log out, and log in 12 hours or
   more later. The card may show level-ups, but never a long list of "... left the guild" (members who are only
   offline). Tick it again, log out, and log in 12 hours or more later: no long list of "... joined the guild"
   either. Real joins and leaves still show when they are a few at a time.
9. **Log out inside a dungeon (review fix).** Log in inside a dungeon 12 hours or more after the last logout, and
   log out (or `/reload`) before walking out: no card. Log in again outside: the card still comes.
10. **Tell Claude:** are the lines right? Too many level-up lines? Do the crown lines ever show (they need friends'
   numbers to arrive in the first seconds)?

## Welcome card (2026-11-23)

Needs a friend (or a new recruit) to join the guild while you are online, and you on this version.

1. **The pop-up.** Someone joins the guild: within a few seconds a pop-up "Say hi to <name>", "Level 8 Mage just
   joined the guild - click to say hello". Not for the people already in the guild when you logged in.
2. **The hello.** Click it: guild chat shows a hello from you ("Welcome to the guild, <name>!" or similar) and the
   pop-up goes. **If nothing is posted, tell Claude what happened** (the chat box may open with the line typed
   instead).
3. **Once.** The same person never gets a second pop-up, also after a `/reload`.
4. **"Show Offline Members" off:** no pop-ups at all (the addon needs the whole list first). Tick it again while
   online: still no crowd of pop-ups for the offline members who come back into the list (more than 3 new names at
   once are not believed).
5. **Switch.** Settings, Pop-ups, "New guild members" off: no pop-up.
6. **The newcomer's card.** On the new member's side (with TwizCrew), about 30 seconds after their first login in the
   guild: a card "Welcome to TwizCrew", under it "You are in <guild>.", then "Online near your level: ..." (or
   "Nobody near your level is on right now"), maybe "The crew usually plays: ...", "How to use TwizCrew" and Close.
   It never shows again, and it never shows for someone who already used TwizCrew in this guild.
7. **Installed before the invite (review fix).** A recruit with no guild installs TwizCrew and logs in: after
   about 20 seconds the "How to use TwizCrew" page opens (no guild, so no card). (a) Invite them a few minutes
   later, same session: about half a minute after the invite the welcome card shows. (b) On another try, they log
   out before the invite and log in again after it: the welcome card shows about 30 seconds after that login. Either
   way it never shows again.

## Tips and the About page (2026-11-23)

**Restart the game** (two new files, `UI/Help.lua` and `UI/About.lua`; `/reload` is not enough).

1. **Panel tips.** Hover each of these and read the tip: the count in the header ("1 here · 5 online"), the Crew
   and Hall of Shame tabs, the "?" after the Calendar button, the "Guild online" and "Offline" bars, the "My party"
   and "Pinned" headings, the green + and the gold star on a row. Each shows a gold title and one or two plain
   sentences, next to the thing you hover (not somewhere else on the screen).
2. **Row tooltips.** Hover a guild member without TwizCrew (a dimmed row with "no addon"): a tooltip with their
   name, "This guild member does not have TwizCrew...", and "Right-click for options". Open the Offline list and
   hover an offline row: their name, "Offline, last seen ...", "Right-click for options". Hover a friend with the
   addon: under the usual lines, short grey lines explain what the row shows (the gold bar, the quest's ! or ?,
   "Dimmed, with zzz" when they are AFK, an award title, a flashing or dim arrow in a group). Keep the mouse on a
   row for a minute: the tooltip stays and updates, it never vanishes by itself.
3. **Status box.** Right-click, Set my status: hover a quick button or the box.
4. **Hall of Shame.** Hover "This session", "All time", each category tab, and the "Wipe Squad" line (after a wipe).
5. **Awards show.** In a show with a friend, hover a name on the Clown of the Night card, and (as the presenter)
   Skip.
6. **Calendar.** Under the Events month there is one colour key line (Gold: a note · Blue: a dungeon run ·
   Purple: a raid · new · Gold top line: today): it fits on one line and does not cover the squares. Hover the
   Events and Play times tabs, Month / Usual times, "+ Create note", "Your time zone" (top right), "Back to the
   month", "This week as a grid", "See real weeks" / "Usual times", "Show everyone", a person's line under Usual
   times, a gold square in the grid (its tooltip ends with "Gold square: ..."), the timeline of today (its tooltip
   ends with "The gold line is now"), a note row on a day (the tick and the waiting mark are explained), Remove /
   Edit on your own note. In a note: I'm going / Maybe / Can't make it, "Seen by", the X on your comment, Delete
   my note / Edit my note. In "Create a note": Note / Dungeon / Raid, No time, the hour and minute boxes, a line of
   the dungeon list.
7. **The rest.** A level-up pop-up and a single "is online" pop-up: hovering says what a click does. The big arrow:
   hover it (when a gold N shows above it, the tip explains the N). Settings: the six
   tabs, "Reset everything to defaults", any choice button (like Row style: "Right-click goes back one"). My mocks:
   Try and X.
8. **Plain buttons have no tip.** Close, Save, Cancel, Yes and No show nothing on hover.
9. **The About page, every way in.** The "?" next to the tabs (click again closes it), the wrench menu "How to use
   TwizCrew", the minimap button's right-click menu, Settings (Basics) "How to use TwizCrew", `/tc about`, and
   `/tc help` (the page opens and the everyday command list is printed in chat; `/tc help more` prints the rest).
   `/tc xyz` only prints the everyday list.
10. **The page itself.** No line runs past the window's right edge or is cut off; the mouse wheel scrolls to the
   last line ("TwizCrew is still growing..."); Escape closes it; it can be dragged. Read it once: is anything
   wrong, unclear or missing?
11. **Only on a new install.** Nothing opens by itself after this update (you already had TwizCrew). To see the
   first-run: on a test account (or after moving `WTF/Account/*/SavedVariables/TwizCrew.lua` away while the game
   is closed, and back afterwards), log in. In the guild: about 30 seconds later the welcome card shows (with a
   "How to use TwizCrew" button) and the page does NOT open by itself as well, also when the guild list is slow or
   you log in inside a battleground (it waits for the card). On a character in no guild: the page opens once by
   itself after about 20 seconds; not in a fight or a dungeon (it waits until you are out).
   Either way nothing opens again at the next login.
12. **Tiny row style.** Settings, Panel, Row style Tiny: the tabs still fit; the "?" hides if there is no room (it stays in
   the wrench menu).

## The crew tab (2026-11-23)

The panel now tucks away into a small tab on the screen edge (owner picked mock-up "E, Hidden tab"). **Restart the
game** (a file was renamed, `UI/PanelMini.lua` is now `UI/PanelTab.lua`; `/reload` is not enough). Riskiest first.
Most checks work alone with **Try it out** (`/tc test fake`, then `/tc test ding`, `death`, `online`, `layer`,
`congrats in`).

1. **The slide looks right and clips.** Rest the mouse on the tab: after a short pause the whole panel slides out
   sideways from the tab (about a fifth of a second), away from the screen edge, as one piece. While it slides, no
   part of the panel shows outside the growing strip (nothing pokes out over the tab or past the screen edge), and
   it does not jump at the end. Move the mouse away: about a second later it slides back into the tab. If the
   panel just pops up with no slide, tell Claude (the client has no clipping, and the fallback is "at once"). If you
   see the panel jump to the middle of the screen or sit half off-screen, tell Claude at once.
2. **The pause.** Sweep the mouse quickly across the tab: nothing opens. Rest it there: it opens after about a third
   of a second.
3. **Turning the camera.** Hold the right (or left) mouse button and turn the camera so the cursor passes over the
   tab: the panel must not open. Let go with the cursor resting on the tab: it opens after the pause.
4. **Fights and dungeons.** In a fight, rest the mouse on the tab: nothing. Click the tab: it opens; click again: it
   closes and does not slide right back out while the mouse stays on the tab. Out of a fight, rest the mouse so it
   slides out and click at once: it stays out. Right-click the tab quickly: only the menu opens. Inside a dungeon or raid: the same
   (hover does nothing, a click works). News does not slide out during a fight; it is counted on the tab.
5. **Right edge.** Drag the tab to the right edge of the screen. Rest the mouse on it: the panel slides out to the
   LEFT. Hover a row: its tooltip opens on the left of the row (toward the middle of the screen), not off the edge.
   Right-click a row and the title: the menu opens toward the middle and is fully on screen. Tooltips of the update
   and "New in v…" lines too (when they show).
6. **Dragging the tab.** Drag the tab up and down the edge: it stays where you drop it. Drag it across the screen
   and drop it in the other half: it jumps to that edge. `/reload`: same side, same height. Turn **Lock position**
   on (right-click the tab): the tab no longer drags. Change the screen resolution or the UI scale to something
   smaller: the tab is still fully on screen.
7. **Keep open and back.** Slide the panel out: right under the title bar is a wide **Keep open: OFF** switch, dim.
   Hover it: "Keep open", "ON: the panel stays on screen...". Click it: it reads **Keep open: ON** (gold, lit), the
   tab disappears and the panel stays where you last left it as a normal window (drag and lock work as before; it
   grows down in the top half of the screen and up in the bottom half; it fades with **Fade when I'm not using it**). Click it again: the panel tucks back into the tab. In Tiny rows it reads "Keep: ON" /
   "Keep: OFF". `/tc mini`, the key binding (Keybindings > AddOns > TwizCrew > "Keep the crew panel open, or let it
   tuck away"), the title bar's right-click menu ("Keep open" / "Tuck away"), the tab's right-click menu and the
   minimap button's menu do the same.
8. **The one-time note (an existing user).** On the first login of this version (you had TwizCrew before), about 10
   seconds after login (never during a fight: it waits): a pop-up "TwizCrew now tucks away into a small tab" and a
   chat line "TwizCrew now tucks away into a small tab. Mouse over the tab, or click it, to see everything. Want it
   always open? Click Keep open at the top of the panel." Inside a dungeon it waits until you are out. Clicking the
   pop-up slides the panel out and it stays (about 6 seconds, or until your mouse has been on it and left). The tab sits on the side of
   the screen where your panel was, at about its height. Turning Keep open on puts the panel back exactly where it
   was. The note never comes again.
9. **News and how long it stays** (set **Where alerts appear** to **Top of the screen** first: there every piece of
   news is a row; with the default, From the crew tab, see "Alerts from the crew tab"). With the panel tucked: **Friend comes online** slides out one row (the line
   "Offbuddy (test) came online" in the title bar and the friend's row) for about 5 seconds, then back. **Ding**: the row has a **Congrats** button and stays about 12 seconds.
   **Death pop-up**: a **Mock** button, about 12 seconds. **Congrats from a friend**: a **Mock back** button, about 12
   seconds. **Layer pop-up**: "is on another layer" / "is back on your layer", about 5 seconds. With a friend: a new
   calendar note says "New calendar note from ..." (no row; a click opens the calendar); a group member running off
   says "... is running off". Keep the mouse on a slid-out row: it stays; move away: it leaves shortly after.
   Right-click the row: the menu opens and the row stays out until the menu closes. Several at once come one after
   another.
10. **The tab's marks.** News you did not see makes the tab glow and shows a red number; resting the mouse to open
   the panel (or the tab's menu "Recent activity") clears them. With a pinned friend or a party member DEAD, a small
   red skull mark sits on the tab; on OTHER LAYER a portal mark. When a newer TwizCrew is out, a gold "!" sits on
   the tab. Is the tab readable ("C R E W" and the number)? Does anything on it overlap?
11. **Scale and Hall of Shame.** Set Scale to 150%: the tab and the panel are bigger, and the slide still shows the
   whole panel. With Scale at 150%, drag the tab: it stays exactly where you drop it, it reaches the very top and
   the very bottom of the screen, and changing Scale does not move it. Set Scale back to 100%. Open the Hall of Shame tab on the slid-out panel: the panel grows wider (336) smoothly and nothing
   is cut off on the far side.
12. **Pop-ups.** Since 2026-12-03: "Alerts from the crew tab" below.
13. **Hiding.** Hide during fights / in dungeons / when no crew is online hide the tab too. `/tc hide`: no tab;
   `/tc show`: back. Turn **Hide during fights** on, click the tab so the panel is out, start a fight: all gone. When
   the fight ends only the tab comes back (the panel does not slide out by itself).
14. **Bags over the tab.** Open your bags so they cover the tab (move the tab if needed). Rest the mouse on the bags
   where the tab is: the panel does not open. Close the bags with the mouse still there: it opens. If the panel
   never opens by hover at all, tell Claude.
15. **After a fight.** Ask a friend to mock you (or send a congrats) while you fight a mob, and to add a calendar
   note. Nothing slides out during the fight. About 3 seconds after the fight: "2 things happened in that fight" in
   the title bar with the friend's row and its **Mock back** button, for about 12 seconds. Only one thing: it slides
   out as usual. Things whose pop-up you already saw in the fight are not repeated. Die in a fight: it still comes
   after.
16. **The Activity tab.** Slide the panel out: the bar under the header reads Crew, Hall of Shame, Activity,
   Calendar (maybe "Cal") and "?". Click **Activity**: the list of what happened (icon, line, "5m ago"), newest
   first, at the panel's normal width. Hover a line: the whole line and the clock time. The mouse wheel scrolls. With
   nothing yet: "Nothing has happened yet." While you look at Crew, new things make the label read "Activity (2)";
   opening it clears that. Click the red number on the tab: the panel opens straight on Activity. Switch to Tiny rows:
   the words shorten ("Act", "Cal") and nothing overlaps or pokes out of the panel. Turn Stats and Calendar off in
   the settings: the bar still shows Crew and Activity. `/tc recent` still opens the Recent window.
17. **Fade when I'm not using it** (was "See-through when idle"; not tested in the game yet). It is off by default (100%); drag the slider to 40% first. Leave the mouse away from the tab: it is faint, about
   40%, text and all. Move the mouse onto it: it turns solid in a fraction of a second. Move away: about a second
   later it fades back over under half a second. Rest on it so the panel slides out: solid the whole time, and the
   panel is never faded. Let a friend come online: the tab and the news are solid while it shows, then fade about
   a second after it slides back. Right-click the tab: solid while the menu is open. Drag the tab: solid. Turn on
   **Keep open**: the whole panel is faint when the mouse is away and solid with the mouse on it (move between rows,
   the header and the tabs: no flicker). Settings, **Fade when I'm not using it**: moving the slider changes it at once;
   100% means nothing is ever faint; hover its (i) for the tip. Fight with it faint: no errors. On purpose: the
   **Keep open** switch bar under the title bar fades with the panel, but the update line, the news line and the
   Mock, Congrats and Share buttons stay solid even when the panel is faint (news and reactions are not
   see-through). News and an open panel are solid at once, never rising from faint.

## Alerts from the crew tab (2026-12-03)

Pop-ups now slide out of the crew tab, and the red number on the tab says what happened. Not tested in the game yet.
No new files: a `/reload` is enough. Most checks work alone with **Try it out** (`/tc test fake`, then `/tc test
ding`, `death`, `online`, `layer`, `roast`, `congrats in`). Riskiest first.

1. **The slide.** With the panel tucked, press **Roast pop-up**: a card slides out sideways from the tab (about a fifth
   of a second), away from the screen edge, stays about 5 seconds, then slides back into the tab. While it moves, no
   part of it shows over the tab or between the tab and the screen edge, and nothing is left behind afterwards. If
   cards just appear and vanish with no slide, tell Claude (no clipping: the fallback is "at once"). Nothing shows in
   the middle or at the top of the screen any more.
2. **Mouse.** Rest the mouse on a card: it stays out; move away: it slides back about half a second later. Clicking
   a card still does what it did (an online card whispers, a layer card invites, a crown card opens the Hall of Shame
   and slides the panel out). Resting the mouse on a card never slides the panel out; moving from the card onto the
   tab does, as usual. Rest the mouse on the tab while a card slides out of it: the panel still opens after the
   pause (if the hover feels broken while a card moves, tell Claude).
3. **The red number.** Let a few things happen (online, ding, death), then rest the mouse on the red number: a
   tooltip "Since you last looked" lists them, newest first ("Testbuddy (test) died", ...), at most 5 and "+N more",
   and the panel does NOT slide out. Click the number: the panel opens on Activity. The tab's own tooltip lists them
   too.
4. **Row or card.** **Ding** and **Death pop-up** (a pretend friend): a card each (a pretend friend is never
   congratulated). With a real friend: their level-up slides out as their row with **Congrats** and no card; their
   death as their row with **Mock** and no card; a mock at you as their row with **Mock back**. Coming online, layer
   changes, running off, a calendar note: a card each and no row. Nothing shows twice.
5. **Stacking and places.** Press Roast, Ding, Layer and Roast quickly: three cards stack beside the tab, the
   fourth waits a moment and then replaces the oldest (a quest share request or the card under your mouse is never
   replaced). Drag the tab near the bottom: they stack upward; to the right edge: they slide out to
   the left; everything stays on screen. Rest the mouse so the panel slides out, then press a button: the card comes
   out beyond the panel's outer edge and never covers it. Turn **Keep open** on: cards come out of the panel's side
   away from the screen edge, from its top (drag the panel to the other half and try again; with a wide panel, Scale
   at 200% or the Hall of Shame open, close to a screen edge: do the cards ever sit over the panel? Tell Claude).
   With the panel slid out, rest the mouse on a card: the panel stays out and the card does not move. **Hide panel** (the
   tab's menu): cards come from the screen edge where the tab was. `/tc show` to bring it back.
6. **Fights.** In a fight a friend comes online: the card slides out at once. A friend levels up in the fight: no
   card; about 3 seconds after the fight their row with Congrats slides out. A friend levels up and you pull a mob
   while their row is out: the row comes back after the fight. Nothing from the fight is said twice.
6b. **Clicks through a sliding card.** Click the tab, or a row's Congrats button, exactly while a card slides out
   over it: the tab or the button gets the click, not the card (if the card's action fires, tell Claude).
7. **See-through.** With **Fade when I'm not using it** below 100%, the faint tab turns solid while a card is out
   and fades back about a second after the last one. Cards are never see-through.
8. **The setting.** `/tc` Basics: **Where alerts appear**, From the crew tab (it should say so for you even if you
   had changed the old switches) or Top of the screen. Top of the screen: cards at the top middle as before, fading
   out, and news also slides out of the tab as a row. **Show news from the tab** and **No pop-ups for news the tab
   shows** are gone from the Panel page.

## Server-side storage probes (2026-11-23)

Two test commands that check whether Blizzard's server can keep a calendar note for guild mates who log on while
you are offline. They change nothing in TwizCrew. Every line they print also goes into the saved log, so after a
`/reload` or logout Claude can read the results from the SavedVariables file. **None of this has run in the game.**
`make` and `send` put something the **whole guild can see** (a calendar event called "TCtest <your name>", a guild
chat line "TCtest <time>"), so tell the guild first. If the game shows "TwizCrew has been blocked from an action",
that is part of the test: write it down and carry on.

**The calendar (`/tc caltest`):**

1. Type `/tc caltest`. It takes about 5 seconds. Write down: how many calendar functions are present and which are
   missing, whether `The server sent the event list`, how many events the game holds this month, and every guild or
   TCtest event it lists. `Nothing came back` is a result too.
2. Type `/tc caltest make`. It tries to make the test event from the typed command, then a small window offers
   **Create test event**: click it (it makes a second event). Write down both `AddEvent from the ...` lines, both
   `Your test event is listed now: yes / no` lines and the last `Ways tried so far` line.
3. Log out fully (to the character screen or out of the game), log back in and type `/tc caltest` again. Is the
   TCtest event still listed?
4. Ask one guild mate who was **offline** when you made it (and who has this version) to log on and type
   `/tc caltest`. Do they see your TCtest event? This is the real question.
5. When done, type `/tc caltest remove`: it removes the TCtest events you made and says how many are still listed.

**Guild chat history (`/tc chattest`):**

1. Type `/tc chattest`. It takes about 5 seconds. Write down: which functions are present, the channels it lists,
   for each how many messages can be read and how old the oldest is, whether older lines arrived, and the **last
   line**: `History kept by the server: yes / no / can't tell; messages written before this login: ...`.
2. Type `/tc chattest send` (the guild sees the line). It tries from the typed command, then a small window offers
   **Send test line**: click it. Write down both `SendMessage from the ...` lines (does the line show in the channel?).
3. Log out fully, log back in and type `/tc chattest` again. Does the last line now say `yes`, and is your TCtest line
   among the messages it can read?
4. Ask one guild mate who was **offline** when you sent it to log on and type `/tc chattest`. What is their last
   line?

## Simpler settings (2026-11-23)

Not tested in the game yet. No new files: a `/reload` is enough. Riskiest first.

1. **The upgrade.** Log in with your old saved settings: no red errors, `/tc report` says "Turned off after errors:
   none". Settings you had changed and that still exist (Scale, Row style, Keep open, pop-up switches...) are as you
   left them. If you had **Friends coming online in chat** or **Roasts in chat** on, **News in my chat** (Basics)
   now says **Everything**; if you had chat lines off, **Off**; else **Important**. If you had a pop-up, level-up or
   roast sound on, **Sounds** says **All**; if you had the mock laugh or the awards show sound off, **Off**; else
   **Shows only**.
2. **Basics.** `/tc`: nine controls (Keep the panel open, Panel size, Fade when I'm not using
   it, Whose news I get, Pop-ups, Where alerts appear (since 2026-12-03), News in my chat, Sounds, Mark me AFK when I
   stop playing), each with a grey line
   under it. How to use TwizCrew and What's new are links at the top (the window's layout: "Themes and icons").
3. **The other tabs.** Panel, Alerts, Fun, Find, More (no All, no Test). Each page ends with a **Rarely needed**
   heading. Each switch and slider still works and has an (i).
4. **Sounds.** Basics, Sounds **Off**: no sound from a mock, the awards show or a ding (`/tc test`, Ding, Try a mock
   (live)). **Shows only**: the mock laugh and the awards show only. **All**: also the ding and the pop-up sound.
5. **Try it out.** More, **Try it out…** (and `/tc test`): a small window with the fifteen test buttons.
   `/tc test help` lists the chat commands.
6. **Grow direction is automatic.** Keep the panel open, drag it to the bottom half of the screen: when more friends
   come online it grows upward and stays on screen. Drag it to the top half: it grows downward.
7. **Menus.** The wrench menu has no spell-rank switches and no Recent activity; the minimap's right-click menu is
   shorter too. A friend's row menu no longer ends with "Me: …" entries (your own row and the title's menu have
   Set my status and Go AFK).
8. **What's new line.** It shows only right after an update ("New in v…!"); once you open What's new it is gone for
   good. Clicking the panel's title still opens What's new.
9. **Help.** `/tc help`: about a dozen lines. `/tc help more`: the rest. `/tc guildtest`, `/tc caltest` and
   `/tc chattest` are on neither list but still work.
10. **Clear the list.** `/tc recent`: a red **Clear the list** button next to Close empties it (the Activity tab too).

## Themes and icons (2026-11-23)

Not tested in the game yet. Classic (the game's own art) is the only look since just after v0.4.0; the icons stay.
Coming from v0.4.0 a `/reload` is enough (files were only removed); from v0.3.0 or older, fully restart the game
the first time (the icon file is only found at start-up). Riskiest first; screenshots help a lot.

1. **Coming from v0.4.0.** Log in with v0.4.0's saved settings (any theme chosen): no red errors, every window in
   the game's own grey-and-gold dialog boxes, no crest under the panel, the minimap button shows its usual icon.
   `/tc` has no theme picker (Basics starts with The panel, then Keep the panel open; Panel starts with the Crew
   panel switch).
2. **Do the icons show?** The icons on the panel's tabs, the Mock and Congrats buttons, the Hall of Shame. If they
   are the game's own icons instead, the icon file did not load: `/tc report`, the **Look** line says "TwizCrew
   icons missing". Tell Claude.
3. **Is anything upside down?** The icons (the crown, the skull, the clown). If upside down, tell Claude (one switch
   flips them all).
4. **Are the icons sharp at 16 px?** Crisp, no bits of the neighbouring icon at the edges.
5. **The look.** The title plate behind "TwizCrew" (it sticks out a little above the panel), character-style tabs,
   red game buttons (Close, Mock), the Keep open bar as a game button that lights up when on, gold-bordered cards
   (`/tc test`, a card) and pop-ups. Slide the panel out of the tab: the plate is whole and the panel is where it used
   to be. Move the tab to the very top and bottom of the screen: the panel still slides out fully on screen.
6. **Icons in their places.** The Hall of Shame: an icon on each award row and, when the row fits, on each category
   button; the awards show's big badge; pop-ups (`/tc test`); Recent activity (`/tc recent`) and the Activity tab;
   the news line when news slides out of the tab; a crown before an award title; the card logos; the calendar's Fun
   and Crew notes. Nowhere an empty square.
7. **See-through.** Keep open on, Fade when I'm not using it set to 40%, mouse away: still readable over a bright zone (the
   Barrens) and a dark one (a dungeon).
8. **The panel's tabs.** In each row style the words are the same as before the icons (Full rows: "Hall of Shame",
   the "?" where it used to be); icons only where they fit. **The settings tabs.** One row of six tabs with icons:
   does it fit? The grey lines under the Basics controls are readable; the two links at the top turn white with a
   line under them on hover and open their windows. Rarely needed has a thin line above it.
9. **Activity Clear.** Open the panel's Activity tab with more than ten entries: a small **Clear** button right of
   "Scroll for more" empties the list.

## Macro maker (2026-12-06)

Make, change and share macros from recipes (wrench menu > **Macro maker**, or `/tc macro`). Not tried in the game
yet. **It adds 6 files, so the game must be fully restarted** (a `/reload` is not enough). Make a test macro or two
you don't mind deleting; it never touches your bars, but check that too. Riskiest first.

1. **Does the game let it make a macro?** Open it, pick **Smart enemy spell**, pick Frostbolt (or any spell),
   **Create macro**. Open the game's own `/macro` window: under your character's macros there is "Frostbolt" with the
   question-mark icon and exactly the text the window showed. If nothing is made, the line at the bottom of the window
   says why: tell Claude those words (the game's `CreateMacro` may work differently on Forever).
2. **Nothing on the bars.** Look at every bar (and your form or stance bars): nothing moved, nothing new. Then drag
   the small icon left of the macro's name in **My macros** onto a bar (a click picks it up too): it lands there.
   Press it: it casts.
3. **The question mark follows the tooltip.** The new macro on your bar shows the spell's icon, not a question mark
   (the macro was made with the "follow #showtooltip" icon). If it shows a question mark, tell Claude.
4. **Save keeps its place and its icon.** Click **Edit** on it, tick or change something, **Save changes**: the button
   stays where it was on your bar and does the new thing, and its icon still follows the spell (change the spell: the
   icon changes too; a question mark or a frozen icon after a Save: tell Claude). Rename it and save: it still stays.
   Change a macro by hand in `/macro`, then Edit it here: it opens line by line ("Build my own") with nothing lost.
5. **Slots.** The headings say "This character (N of 18)" and "All my characters (N of 120)": are those the game's real
   numbers on Forever? Make one **For all my characters** and log on an alt: it is there.
6. **Fights.** Start a fight (a training dummy or a mob), then click **Create macro**, **Save changes** or the X: the
   window says you are in a fight and nothing changes. After the fight nothing happens by itself; click again and it
   works. Dragging the icon in a fight is refused too.
7. **Delete asks first.** Click the X on a macro: "Delete the macro ...?" with **Delete** and **Keep it**. Keep it: still
   there. Delete: gone from the list, `/macro` and your bar.
8. **Forms by name.** On a druid (or a warrior: stances, a rogue: stealth), pick **Right form first, then cast**: the
   Form list shows your forms by name (Cat Form, Bear Form...), and the explanation says "if you are not in Cat Form".
   Make it and try it: the first press shifts, the next casts. If the list is empty or says "Form 1", tell Claude.
9. **The spell list.** In the spell picker: your spells, each once at its best rank, no passive ones; your pet's spells
   while a pet is out (hunter or warlock); **Find** narrows it; **Pick a rank** gives a rank menu. **Top trinket** makes
   a `/use 13` line.
10. **Focus.** Pick **Control on a focus**, make it with Polymorph (or Hibernate, Shackle...), target a mob, press it:
    the mob becomes your focus and gets the spell; target another mob and press again: the spell goes to the focus.
    Does the game's focus work at all in Forever? Tell Claude either way.
11. **Paste.** Pick **Paste a macro**, paste a macro copied from Discord or a website with spaces in front of the lines:
    the text below has no spaces in front, and green "Fixed:" lines say what changed. Paste two lines joined into one
    ("/cast A /cast B"): a yellow line warns. Name it and create it: no line of it is said in chat when you press it.
    Paste a long text (more than ten lines): does the box stay inside its area? (A tall box that runs over the text
    below: tell Claude.)
12. **The window.** Everything fits on the screen at your UI scale; with the spell picker, the recipe list or the
    "Delete the macro?" box open, Escape closes only that, and the next Escape the window; the explanation and the
    problems are readable; hover a cut-off explanation for all of it.
12b. **Same names.** Make two macros both named with a single space (type one space as the name). Edit the second,
    change it, Save: only that one changes (check in `/macro`). Delete the first: only that one goes. Drag each: the
    right one lands on the bar.
12c. **A name with brackets.** On a druid, make **Interrupt** or **Attack and cast** with Faerie Fire (Feral): the text
    says `Faerie Fire (Feral)()` and pressing it casts Faerie Fire (Feral) at your best rank. If the game says it
    doesn't know the spell, tell Claude.

**With a friend (both on this version, in the same guild):**

13. **Send.** On a macro click **Send** and pick them: the window says "Sent ...". They get a pop-up "<You> sent you a
    macro: <name>. Click to look." Nothing is made on their side yet.
14. **Look and add.** They click the pop-up: the Macro maker opens on "From <you>", with the text, what it does, and a
    yellow line for each spell their character doesn't know. **No thanks**: nothing is made. Send again (wait 5
    seconds), **Add it**: the macro is made for that character only. A long macro (near 255 letters) arrives whole.
15. **Turn it off.** They untick **Let guild mates send me macros** (`/tc`, More): your sends no longer reach them (no
    pop-up). A friend on an older TwizCrew gets nothing and no error.

## What to send back

- `/reload`, then tell Claude what you tried and what looked wrong. Claude reads the log file on this PC.
- From friends: the text from `/tc report` (Ctrl+C in the box, paste in Discord).
