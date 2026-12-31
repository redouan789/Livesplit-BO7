<p align="center">
<img src="images/logo.png" alt="Livesplit BO7 logo" width="440">
</p>

<p align="center">
  <img src="images/last_split.webp" alt="The last split of a Totenreich run" width="100%">
  <br><sub>Recorded on RNG: PATCHED</sub>
</p>

# Livesplit BO7 by Redouan B

An in-game timer with automatic splits, records and a ghost for Black Ops 7 Zombies.

- ⏱️ **Splits on six maps:** Ashes of the Damned, Astra Malorum, Paradox Junction, Totenreich, Kowakujo and Rex Infernus. On other maps you get the timer without splits.
- 🏆 **Real time or game time**, each with its own records.
- 🥚 **Easter Egg, Pack-a-Punch, rounds 5 to 100 and the Rex Infernus Boss Rush.**
- 📋 **Every active mod on screen** at the start of a run: small letters in the top left corner, next to the minimap. After that your screen is clear again.
- 🎲 **RNG on REAL by default.** RNG: PATCHED is for practice and shows RNG in red.

> ⚠️ Never put these files in the folder of the official Call of Duty. This mod will never touch any files of the official Call of Duty.

## 📦 Install

**Recommended: the Kronos Workshop.** Look for *Livesplit BO7 by Redouan B* and turn it on.

**From GitHub:**

1. Close the game and the Kronos launcher.
2. Download `Livesplit_BO7_2.1.1.zip` from the [releases](../../releases) and unpack the folder `redje_livesplit_bo7` to `<your game folder>\kronos\mods\`.
3. Turn on *Livesplit BO7 by Redouan B* in Kronos.

**Both ways:**

- Turn **off** the old Workshop version *Livesplit BO7* (`livesplit_bo7`). Never use both at the same time: they use the same settings and records.
- For some players the first match after installing can look stuck. **This is okay:** press **F8** ➡️ the loading screen starts again ➡️ you spawn in, it can look frozen and you see a kick warning ➡️ **ESC** or pause menu ➡️ **Quit to Desktop** ➡️ restart the game. **This will fix it and it will never happen again.**

## ⏳ Loading screen looks endless the first time?

This does not happen to everyone. If it does, nothing is broken and it only happens once.

1. The loading screen looks like it loads forever. That is okay. Press **F8**.
2. You spawn in and see the warning *"You are about to be kicked due to inactivity"*. That is okay too.
3. Open the pause menu (**ESC** works too) and choose **Quit to Desktop**.
4. Start the game again. After that everything works normally.

## ⏱️ Timer: real time or game time

You pick this with the button on the Confirm Loadout screen, before the match.

| Button | What it does |
|---|---|
| TIMER: REAL TIME | The timer runs on while the game is paused |
| TIMER: GAME TIME | The timer waits while the game is paused |

Just started the game? Wait about 30 seconds before you change this button, so your choice is saved. During the match you see RT or GT in the bottom left corner.

## ⏸️ Pause menu

```text
TIMER            Timer with splits, only the timer, or nothing.
INFINITE GUMS    A gobblegum you used comes back in its slot.
MODE             What you run:
                   EASTER EGG      the main quest of the map
                   JUST PLAYING    only the timer, nothing is saved
                   PACK-A-PUNCH    until the machine is there
                   BOSS RUSH       only on Rex Infernus
                   ROUND 5 to 100  until that round begins
FOV              Default, wide or extra wide.
RNG              PATCHED or REAL, see below.
ZOMBIE COUNTER   Counts the zombies of this round. Only when you play alone, and
                 not in the Boss Rush.
GHOST            A zombie that walks your record (PB), your best segments
                 (GOLD) or the run of a friend (FRIEND), or OFF. Only for
                 EASTER EGG and PACK-A-PUNCH.
START SPEEDRUN   Restarts the map for a new run.
```

Do not use SAVE AND QUIT in a speedrun: a run that you save and continue later is not a valid run.

You can change MODE until the first split. After that it counts for the next run. Your choices are saved.

## 📋 Active mods on screen

When the clock of your run starts, and again after START SPEEDRUN, a list shows next to the minimap. Every page stays for about 5 seconds, and then it is gone:

1. The launcher, the version of Livesplit BO7, the timer (real time or game time) and RNG (REAL or PATCHED).
2. Every Kronos mod that is on, with its folder and its name. More mods means more pages, so no mod is left out.
3. How many mods are on, and the code and number of the run. The same code and number are in the bottom left corner.

You cannot turn this off, so everyone can see what a run was played with. The mod cannot see loose scripts in custom_scripts, so the list says `custom_scripts: not checked`.

## 👊 When does the Pack-a-Punch split fall?

```text
When the machine is there and switched on. You do not have to use it.
   Totenreich            when the machine has landed
   Ashes of the Damned   when the machine is on the truck
   Astra Malorum, Kowakujo, Paradox Junction, Rex Infernus
                         when the machine is in its place
If you continue a saved match where the machine is already there, there is no
split.
```

## 🎲 RNG: REAL and RNG: PATCHED

```text
RNG: REAL      The game's own randomness. The mod changes nothing in it, also
               when you played on PATCHED before.
RNG: PATCHED   The steps below are the same in every run. The screen then
               shows RNG in red. Only JUST PLAYING does not show it.
The first time, RNG is on REAL. A change counts from the next run (START
SPEEDRUN). On Totenreich the cargo crates and the lab change at once.
The red RNG stays until the end of that match, also when you go back to REAL.
A new match on REAL starts without it.
INFINITE GUMS and FOV are your own choice. They start off and they also work with
RNG: REAL.
```

What PATCHED changes per map:

<details>
<summary><b>Totenreich</b></summary>

- Irradiated fish on spot 1, the first irradiated ravagers at the spawn
- Every cargo crate can hold the AA shell
- Compass: always the same 3 symbols
- Radio code: 1-1, then 1-1
- The Crab Lockpick is there when the lab opens
- The symbols of the star puzzle stand still
- The lockpick on the lab cell door is on easy

</details>

<details>
<summary><b>Astra Malorum</b></summary>

- A free Cryo Freeze at the start
- LGM-1 valves: always the same route
- Aberrant Wiring: always the same street lamp
- O.S.C.A.R. code 3-4-6, Mars coordinate 5252
- Orrery: Mars SW, Saturn NW, Neptune SE
- Book step: always 1 turn
- Mars pillars: always the same order
- No damage time cap in the last part of the boss fight

</details>

<details>
<summary><b>Ashes of the Damned</b></summary>

- The Klaus / Viper box is ready from round 1
- Serum: mushroom, eyes, bones
- The three keys in the fog are always on the same spots
- Farm clock: always at 3
- A storm every round, 120 seconds long

</details>

<details>
<summary><b>Kowakujo</b></summary>

- Mystery: always the same answer
- Clock code 2-5-6-10, banners 1-2-6-4-4-6, always the same flag spots
- The coin is always at the box nearest to the spawn
- Toxic charge: done after one kill

</details>

<details>
<summary><b>Paradox Junction</b></summary>

- Stock, core and barrel of the wonder weapon always on the same spots
- The Temporal Conduits work from the start and are free
- The RC-XD controller is always in the garage
- The piano teacher comes after about 5 seconds
- Music notes in a fixed order, and back 5 seconds after a wrong one
- The Four Square ball always starts at the same spot
- The clock starts at 0:0
- The Sundergat upgrade only needs the last zombie, in the garden of the yellow house
- A Combat Axe at the grown tree and a Molotov at the fireplace

</details>

<details>
<summary><b>Rex Infernus</b></summary>

- Boss Rush, Derby: always the same number of kills (alone: 100, 200, 300)

</details>

## 🏆 Your times

```text
All times are in the kronos folder, not in the mod folder. So a new version of
the mod keeps them. To make a backup, copy these folders:
   kronos\livesplit_bo7\              records in REAL TIME, and your choices
   kronos\redje_livesplit_gt\         records in GAME TIME
   kronos\livesplit_bo7_ghost\        ghosts in REAL TIME
   kronos\redje_livesplit_gt_ghost\   ghosts in GAME TIME
A run of a friend goes here, as <map>.json:
   kronos\livesplit_bo7_friend\       for example zm_sat_locust.json
Your friend finds that file in kronos\livesplit_bo7_runlog\ (GAME TIME:
redje_livesplit_gt_runlog). Give it the name of the map.

Do you come from version 1.0.6 or 1.0.7? Your REAL TIME records, splits and attempts
are still there.
 - Paradox Junction now has 7 splits, it was 6. Your old record is shown, but
   three splits have no time yet, and best segments start again.
 - Pack-a-Punch now splits at another moment, and so does the Derby in the
   Boss Rush. So those two start with new records. The old times stay in the
   file, but you do not see them.
 - GAME TIME starts empty.
 - Did you never change RNG before? Then nothing was saved, and it is on REAL
   now. A choice you did save stays.
```

## 🔜 Coming soon: Split Editor

A tool that works together with this mod, to correct your own times when something is not right. You can choose:

- 🖥️ **The app (recommended):** change a time and the app does the rest. It puts your times safely in the right file, automatically.
- 🌐 **The browser version:** for everyone who does not want to download an app, or does not trust one. You put the file in the right place yourself, so it is more work, and at your own risk if a time goes wrong.

The mod itself does not change: you still get it from the Kronos Workshop.

## 💻 LiveSplit on your PC (not needed)

In the LiveSplit program: Edit Layout > + > Control > Scriptable Auto Splitter, and pick redje_livesplit_bo7\livesplit\livesplit_bo7.asl. It only reads kronos\livesplit_bo7\live.json. It counts real time. Close LiveSplit before you start an official Call of Duty.

## 📜 License

You may use the mod for free. The full source code is included, so you can check everything yourself. The code is for viewing only. Reusing any part of it is not allowed without my knowledge and permission. See [LICENSE.txt](LICENSE.txt).

<sub>Thanks to Fuzion28, who made the first timer and splits this mod grew out of.</sub>
