# Changelog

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
