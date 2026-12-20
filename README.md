# F-16 MFD Colours

A small Windows app for **DCS World** that lets you change the MFD colours of the **F-16C data cartridge** (the COLR page of the DTC) while looking at drawings of the MFD pages, so you can see what each setting actually colours.

![The app: a drawing of the radar page on the left, the colour settings on the right](screenshot.png)

- Drawings of the radar (FCR), map (HSD / HAD), targeting pod and weapon pages, laid out from the game's own page files
- Point at a setting and its symbol blinks on the drawing; click a symbol to jump to its setting
- Ready-made presets (DCS default, green-only older jets, USAF F-16CM, Block 30/32, European MLU, Belgian MLU, Greek Block 52+)
- "Save to cartridge" or "Save as new file" (keeps your original cartridge untouched)
- Only the colour lines of the cartridge are changed, and a backup is made before every save

## What you need

- Windows 10 or 11. Nothing to install: it uses Windows PowerShell and Chrome or Edge.
- DCS World with the F-16C, and at least one F-16C cartridge saved from the in-game DTC manager (the app looks in `Saved Games\DCS...\DTC`).

## How to use

1. Click the green **Code** button on this page, then **Download ZIP**, and unzip the whole folder anywhere.
2. Double-click **`Start F-16 MFD Colours.cmd`**. If Windows shows a warning, choose *Run* or *More info > Run anyway*.
3. Pick your cartridge at the top, then click colours on the right or choose a set under **Presets…**.
4. **Save to cartridge** changes that cartridge. **Save as new file…** leaves it alone and makes a new one.
5. In DCS, load the cartridge again to see the colours.

## Good to know

- The app runs only on your own PC (address `localhost:47816`) and closes itself about three minutes after you close its window.
- Backups of the cartridge go into a `backups` folder next to the app.
- The presets come from the colour tables of Falcon BMS 4.38, matched to the DCS settings by hand. They are not official data.
- A few symbols could not be confirmed from the game files and are tagged "not sure" in the app.

Not affiliated with Eagle Dynamics or Benchmark Sims.
