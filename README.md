<p align="center">
  <img src="docs/banner.png" alt="Mouse Cursor: Aurelia" width="100%">
</p>

<p align="center">
  <b>An animated mouse cursor for every class.</b><br>
  Drawn light that follows your mouse and answers your clicks. No pictures standing on the screen, no clutter: each cursor is built from what its class does.
</p>

<p align="center">
  <a href="https://www.curseforge.com/wow/addons/mouse-cursor-aurelia">CurseForge</a> ·
  <a href="../../releases/latest">Download</a> ·
  <a href="#commands">Commands</a> ·
  <a href="../../issues">Report a problem</a>
</p>

---

## Highlights

- **17 cursors for all 13 classes.** Mage and Death Knight have one for each spec.
- **Automatic.** Every character gets the cursor of its own class and spec. Or click any class in the settings window and keep that one everywhere.
- **Yours to trim.** Each cursor is made of 4 to 6 parts (the Paladin's wing, its hammer, the Druid's Moonfire, the blood on a Blood Death Knight's path...). Switch off the ones you do not want.
- **It answers you.** A click does something, holding a button does something else, letting go after a long hold something more.
- **Easy to find.** Shake the mouse quickly and the cursor swells for a moment with a ring around it. While you turn the camera, a small star marks where the cursor will come back.
- **Right on the mouse.** On the move it is drawn ahead by the frame it would otherwise trail behind, and exactly on the mouse when it stops.
- **Light.** At rest a cursor is drawn about 30 times a second, low frame rates get a sparing mode, parts that are switched off cost nothing, and while the cursor is off (or waiting for combat) the addon looks at the mouse five times a second instead of every frame.
- **On and off at once.** A switch at the top of the settings window, a key you can bind, or a right-click on the minimap button. "Light on the CPU" in Options draws it about 60 times a second instead of every frame, and the bottom of Options shows what it costs right now.
- **Kept.** Every setting survives closing the game and updating the addon. A damaged settings file mends itself instead of resetting everything.
- **One download for every client** (see [Game versions](#game-versions)).

## The cursors

![The 17 cursors](https://media.forgecdn.net/attachments/2332/538/cursors.png)

| Class | What it does |
| --- | --- |
| **Warrior** | The point of a sword. A click cuts the screen; three blows are a combo. |
| **Paladin** | A wing of light, a ribbon of light on the path, a hammer on a click. |
| **Hunter** | A sight that never turns: four arrowheads close in while you hold still. |
| **Rogue** | Three blades round the click point, combo points, poison, smoke. |
| **Priest** | A halo and a wheel of rays. A click is a Holy Nova. |
| **Shaman** | Lightning orbs and arcs. A click is a chain lightning. |
| **Mage** | Arcane: a star with its charges and missiles. Fire: a living flame. Frost: the heart of a small snowstorm. |
| **Warlock** | Fel fire in shadow, tendrils, two captured souls. |
| **Druid** | Leaves on the wind and fireflies. A click calls Moonfire down. |
| **Death Knight** | Blood, Frost and Unholy rune circles: blood on the path, frost on the glass, a swarm of plague flies. |
| **Monk** | Jade mist and ripples on water. |
| **Demon Hunter** | Two fel cuts and embers. |
| **Evoker** | Dragon scales and an empower ring. |

## It answers you

![Rest, click, hold, let go](https://media.forgecdn.net/attachments/2332/541/in-action.png)

*Pictures made by running the addon's own drawing code in a test environment, not screenshots from the game.*

## The settings window

Type `/mca`, or click the button at the minimap (right-click it to turn the cursor on or off). Key Bindings, AddOns has a key for the cursor on or off and one for this window.

The ring shows the classes your game version has; the others stand in a row under it. **A click on a class puts its cursor on your mouse**, and nothing is shown until you click.

![Settings on WoW Forever](docs/settings.png)

On the right of the window: the cursor's name, a button for each spec (Mage, Death Knight), and two pages.

- **This cursor:** one switch for each part of the cursor, plus size and brightness for that cursor.
- **At the top:** the cursor on or off.
- **Options:** light on the CPU, hide the game's own arrow, show clicks, keep up with the mouse, shake to find, only in combat, hide while you turn the camera, mark where it comes back, the minimap button.

![Parts and options](docs/settings-parts.png)

If the game's own arrow still shows on top of the cursor, open Options and click **"Arrow still there, or a black square?"**. Game versions differ in how the arrow can be hidden; the helper tries the ways one after the other.

## Game versions

One download for every current client. The settings window adapts: it puts on the ring the classes your game has, and the rest under it. Every cursor can be used on every version.

| Client | Version | Classes on the ring |
| --- | --- | --- |
| Retail (Midnight) | 12.1.5 (and the 12.1.7 PTR) | 13 |
| Mists of Pandaria Classic | 5.5.4 | 11 |
| Titan Reforged (Wrath) | 3.80.2 | 10 |
| Burning Crusade Anniversary | 2.5.6 | 9 |
| Classic Era | 1.15.9 | 9 |
| WoW Forever | 1.60.1 | 9 |

![Settings on retail](docs/settings-retail.png)

Developed and played on WoW Forever. The other clients use the same code and the window adapts to the classes each game has. If something looks off on yours, please report it with your game version.

## Install

1. Get it from [CurseForge](https://www.curseforge.com/wow/addons/mouse-cursor-aurelia), or take the zip of the [latest release](../../releases/latest).
2. Put the folder `MouseCursorAurelia` into `World of Warcraft/<your game version>/Interface/AddOns/`. Keep the folder's name: the game keeps your settings under it.
3. Restart the game (or `/reload`), log in, and type `/mca`.

## Commands

| Command | What it does |
| --- | --- |
| `/mca` | open or close the settings |
| `/mca on` / `/mca off` | turn the cursor on or off |
| `/mca look <name>` | pick a cursor (`/mca look auto` goes back to your class) |
| `/mca scale 0.5-2` | size |
| `/mca intensity 0.1-1` | brightness |
| `/mca arrow test` | open the helper for the game's own arrow |
| `/mca shake on` / `off` / `test` | shake to find (test shows it once) |
| `/mca mark on` / `off` | the star where the cursor comes back after a camera turn |
| `/mca lead on` / `off` | draw the cursor ahead by the frame it trails behind |
| `/mca light on` / `off` | light on the CPU: about 60 drawings a second instead of every frame |
| `/mca center` | bring the settings window back to the middle of the screen |
| `/mca reset` | back to the defaults |
| `/mca status` | what the addon is doing now |

## Good to know

- Settings live in `AureliaCursorDB` (one account-wide file).
- The addon only draws. It never touches your spells, actions or the game's cursor beyond hiding it.

## Development

`sh ci/test.sh` runs the static checks and every simulator test (`tests/t*.lua`, Lua 5.4, a small fake of the game's UI). The pictures are in `Textures.zip`. A new `## Version:` in `MouseCursorAurelia.toc` on `main` releases to CurseForge and GitHub (`ci/release.py`).

---

MIT license. Part of **Aurelia**, together with [Emote Wheel: Aurelia](https://github.com/pvwvuow/aurelia-emote-wheel).
