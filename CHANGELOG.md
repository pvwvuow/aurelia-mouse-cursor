# Changelog

## 1.2.7

- **The cursor effect follows the mouse from the first frame:** 1.2.6 could leave the effect stuck away from the mouse after loading. The effect frames are now re-scaled every frame, parent first, so a screen scale that is still settling while the game loads is taken over at once and can never go stale. No hidden warm-up.

## 1.2.6

- **No scattered giant cursor while the game loads:** for the first moments after loading (and after a loading screen) the effect could sit away from the mouse, spread out and far too big, and only come right seconds later. The effect frames kept the screen scale from the moment they were made, while the game's scale was still settling. They are now re-scaled whenever the screen scale or size changes, and the effect stays hidden until both have held steady for a quarter of a second, then fades in at the mouse at the right size.

## 1.2.5

- **The cursor really stays on top of tooltips:** 1.2.4 raised the effect every frame and it still sat completely behind the tooltip, because frame level only orders frames that share a parent and the effect hung under UIParent. The effect frames are now root frames in the tooltip layer, and while a tooltip is shown they hang on that tooltip itself, so they are drawn above everything it draws. Their scale is kept equal to the screen's wherever they hang, so nothing moves or changes size.

## 1.2.4

- **The cursor stays on top of tooltips:** while a tooltip is shown, the cursor effect is raised back above it every frame instead of four times a second, and the highest frame level the game really keeps is now read back and used. Hovering an item or a spell no longer puts the effect behind the tooltip.

## 1.2.3

The cursor follows the mouse on every frame of the screen, and costs less.

- **As smooth as the screen:** since 1.2.2 a cursor on the move could be drawn only about 60 times a second, and on a 144 or 165 Hz screen it then looked like 60. Now the pieces that belong to the cursor (its point, its rings, its wings) hang on one carrier that is put on the mouse on every frame the game draws, with a single call. They are at the mouse at 60, 144 or 240 frames a second alike.
- **Lighter:** because of that the look itself (its motion, its trail, its sparks) no longer has to be drawn on every frame. On the move it is drawn about 60 times a second at any frame rate, and about 30 to 35 times in sparing mode and with "Light on the CPU".
- Which picture belongs to the cursor and which lies in the world (a trail, sparks left behind) is seen from how it moves: nothing had to change in the looks, and they look the same.
- **Trails stay on the cursor:** on the frames in between, the first piece of a trail is stretched to the mouse (two corners, nothing else), so no gap opens behind a fast cursor.
- **A trail takes as many pieces as its length needs:** behind a fast mouse a trail took every one of its points, however short that made its pieces. The Paladin's ribbon was 38 pieces of 3 pixels, each sent to the game anew at every drawing, and that was most of what a cursor on the move cost. Now a piece is about 11 pixels long at any speed (14 in sparing mode): a third of the pieces for the Paladin, about half for the other trails. A trail with fewer points is smoothed more gently, so it keeps the shape of the full one (measured on circles, zigzags and slow curves: less than a pixel apart on average). `/mca test ribbon points 1` shows the full one, to compare by eye.
- **The cheaper way to put a picture, measured in your game:** a picture can be put by its place and size or by its four corners, and which costs less differs between game versions (on many, a new place or size costs several times what a corner does, and the sparks and motes of a look get new ones all the time). It is measured once when the game starts, in a millisecond or two, and the cheaper way is used. The picture on the screen is the same either way (a test compares every picture of all 17 looks). `/mca status` says which way is in use and what was measured.
- **Less to do on every frame:** the scale and size of the screen are asked of the game four times a second instead of on every frame, and in a game that tells of its mouse buttons itself they are asked for on every eighth frame only. Five calls a frame less.
- **Drawn by the clock:** when to draw the look went by a count of frames, and that count came out too low whenever the frames were uneven: a sparing cursor was then drawn about 50 times a second, not 35. It now goes by the time since the last drawing.
- **Paladin:** the motes are moved at every drawing of a sparing cursor (at 144 frames a second they were moved at every second one only, 18 times a second), and are not even gone through on a drawing they are not moved on.
- "Light on the CPU" now says what it does: the look is drawn about 35 times a second on the move and 22 at rest; its own pieces still follow the mouse on every frame.
- If a picture is ever out of place, `/mca draw box` draws everything the older way (and please report it).

## 1.2.2

Much lighter on the CPU, and the same to look at.

- **A picture that only moves costs one call:** most of a cursor (its ring, its dot, the pieces that keep their angle) is now moved by its middle, one call to the game instead of four. What turns or changes its form all the time is drawn by its corners as before. On the Hunter on the move that is less than half the calls.
- **The budget follows the frame rate:** the addon allowed itself 0.5 ms a frame before it went sparing, which is 7% of a frame at 144 frames a second. Now it is 1% of a frame at any frame rate.
- **Sparing mode really spares:** a cursor on the move is then drawn about 60 times a second, whatever the frame rate (it was 100, which did nothing below 100 frames a second), and its trails take fewer points: a slow one every 2nd or 4th point, so that a piece stays about 10 pixels long and the strip keeps its shape.
- Trails no longer send a shading or a stretch of picture the game already has, do their sums with fewer calls, and do not draw glow too faint to see.
- An upright picture (a dot, a ring, a glow, a mote) goes straight to its place and size, without the corner work a turned one needs.
- **Paladin:** its rising motes are moved about 30 times a second instead of at every drawing (the hammer's burst still at every drawing); they drift slowly, so they look the same at a third to half the cost.
- The game's own spell effects no longer leave a little garbage behind every frame.
- `/mca` help is readable again: the chat took a "|" before a letter as a code and ate letters ("hide|showest|softard").
- `/mca status` shows the cost as a share of the frame, the way the game's addon list does; `/mca profile` measures five seconds and says where the time went (the look, its trails, everything else, for the Paladin each of its parts, and for every trail its head, shape and pieces).
- `/mca test ribbon` (for this session only): `rate 15` to `45` builds trails that many times a second, `glow off` drops their soft glow, `points 1`, `2` or `4` takes every point, every 2nd or every 4th. To try a lighter trail by eye; `auto` puts each back.

## 1.2.1

A part that is switched off is now really off.

- **Off means off:** a part switched off under This cursor is no longer worked out at all. Before, it was only hidden: its trail kept following the path and its particles kept flying unseen, so switched back on it showed the path it had missed, and it cost the same as when it was on. Now its particles are not even made, and a cursor with everything off costs about what the addon costs with no effects at all.
- **Switched back on, a part starts from nothing:** a trail starts at the cursor and grows, no left-over particles appear.
- **Warlock:** with "Tendrils of shadow" off, a Shadow Bolt still has its tail of shadow (it used to lose it).
- **Warrior:** with "Cuts on a click" off, a click still flashes and throws sparks.

## 1.2.0

On and off at once, and lighter on the CPU.

- **A switch at the top of the settings window** turns the cursor on or off at once. The same in three other ways: a key (Key Bindings, AddOns, "Mouse Cursor: Aurelia"), right-click on the minimap button, `/mca on|off`. They all keep each other up to date.
- **Lighter:** the code that places the pictures does the same work with about a third less time (measured on 8 cursors on the move at 144 frames a second: 27 ms of Lua a second before, 17 now). What you see is the same.
- **Light on the CPU** (Options, or `/mca light on|off`): fewer trail points, and the cursor is drawn about 60 times a second on the move and 22 at rest instead of every frame. Against 1.1.0 that is about a third of the Lua time and half the calls to the game. For a slow computer or a very high frame rate.
- **What it costs now**, measured by the game itself, at the bottom of Options.
- A cursor drawn less often than the screen now keeps an even rhythm (every 2nd frame, not 2, 2, 3...).
- "Show the cursor" left Options: the switch at the top does that.
- **Paladin:** the shaft of light above the cursor can be switched off (This cursor, "Shaft of light from above").
- **Druid:** with "Moonfire on a click" off, a click no longer leaves its sparks falling like rain.

## 1.1.0

What the other cursor addons do well, and a lighter cursor while it is off.

- **Shake to find:** wave the mouse quickly from side to side and the cursor swells for a moment, with a gold ring spreading out of it. A small wobble does nothing. Switch: Options, or `/mca shake on|off`; `/mca shake test` shows it once.
- **Where it comes back:** while you hold a mouse button to turn the camera, a small star marks where the cursor will be when you let go. A quick right click shows nothing. Switch: Options, or `/mca mark on|off`.
- **Catches up with the mouse:** what an addon draws reaches the screen a frame after the mouse was read, so on the move it trailed behind. It is now drawn ahead by most of that frame's movement, and exactly on the mouse the moment it stops. Switch: Options ("Keep up with the mouse"), or `/mca lead on|off`.
- **Trails turn back cleanly:** where the path turns right back (a quick shake, a zigzag) a strip of light used to end in a straight, hard-edged cut. It now fades out towards the turn.
- **Lighter while it is off:** switched off, or set to "Only while I am in combat" and out of combat, the addon looks at the mouse five times a second instead of every frame. Combat wakes it at once.
- One game call less every frame (the click point was hidden again every frame).
- The three new settings are kept like all the others, and Reset puts them back on.

## 1.0.0

The first public release.

- **17 animated cursors for all 13 classes**: Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage (Arcane, Fire, Frost), Warlock, Druid, Death Knight (Blood, Frost, Unholy), Monk, Demon Hunter and Evoker. Each one follows the mouse, answers a click, and does something else while a button is held.
- **Automatic** gives every character the cursor of its own class and spec; a click on a class in the settings window keeps that one for every character.
- **Every cursor can be trimmed:** its parts (4 to 6 of them) can be switched off one by one, for that cursor only.
- **A settings window for every game version:** the classes your game has stand on the ring, the others under it.
- Size, brightness, hide the game's own arrow (with a helper for clients where it will not hide), only in combat, hide while turning the camera, a minimap button, `/mca`.
- Light on the CPU: a resting cursor is drawn about 30 times a second, low frame rates get a sparing mode, and parts that are switched off cost nothing.
- Settings are kept through restarts and updates; a damaged settings file mends itself instead of resetting everything.
