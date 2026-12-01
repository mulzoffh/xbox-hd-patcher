# Xbox HD Patcher

By mulzoffh. A small Windows tool that adds (or removes) HD and performance patches on
original Xbox game executables (`default.xbe`) from a checklist.

- **HD modes with memory auto-detect.** The patched game checks the console's memory every time
  it starts: 720p with sizes tuned for 64MB consoles, 1080i and larger buffers/caches on
  128MB and 256MB consoles. One patched XBE works on every console.
- **Per-game extras** such as 60 FPS, performance tweaks, a CPU speed fix for overclocked / upgraded
  CPUs and an on-screen FPS / free-RAM counter.
- **Reversible.** Open an XBE the patcher saved and the patches it contains show up ticked;
  untick any of them to take it out again, or untick everything to get the original XBE back.
- **Verified output.** Every combination of options is checked against a known-good file
  (MD5) before anything is written.
- **English, Spanish and Portuguese (Brazil).** The window starts in the Windows language
  when available; switch it with the **Language** box.

The patcher never contains or downloads a game: you need your own original `default.xbe`.

## Supported games

| Game | Options |
|---|---|
| 4x4 EVO 2 (disc XBE, or the copy with a 16:9 hex edit) | HD modes (real 16:9; 1080i on 128MB+) + memory auto-detect, FPS/RAM overlay |
| Conker: Live and Reloaded | HD modes (720p) + memory auto-detect, 60 FPS, FPS/RAM overlay, CPU speed fix |
| Halo: Combat Evolved (NTSC: original release, revision 1, revision 2) | HD modes + memory auto-detect, 60 FPS, performance tweaks, FPS/RAM overlay |
| OutRun 2006: Coast 2 Coast | HD modes (1080i on 128MB+) + memory auto-detect, FPS/RAM overlay, CPU speed fix |
| Test Drive: Eve of Destruction | HD modes + memory auto-detect, FPS/RAM overlay, CPU speed fix |
| Test Drive: Off-Road Wide Open | HD modes + memory auto-detect, 60 FPS, FPS/RAM overlay, CPU speed fix |
| Forza Motorsport (first version: disc XBE or HDD-ready XBE; later version 0x46) | HD modes + memory auto-detect, 60 FPS, FPS/RAM overlay |
| RalliSport Challenge 2 | HD modes + memory auto-detect, FPS/RAM overlay, CPU speed fix |

Details of what each option changes, per console memory size, are shown in the patcher
window and in [`XboxHDPatcher/README.txt`](XboxHDPatcher/README.txt).

HD modes need the HD AV pack, with 720p and/or 1080i enabled in the Xbox dashboard
(Conker uses 720p only: its frame rate is already below 60 there; 4x4 EVO 2 and OutRun 2006 use 1080i only on 128MB+ consoles).

## Use

1. Download the repository (Code > Download ZIP) and unzip it.
2. Double-click `XboxHDPatcher/Start Xbox HD Patcher.bat`
   (Windows 10/11; it uses the built-in Windows PowerShell 5.1, nothing to install).
3. **Browse...** to your `default.xbe`: the original retail file, or one saved earlier by this patcher.
4. Tick the patches you want and click **Save XBE...**.
   If you save over the file you opened, the previous file is kept as `default.xbe.bak`.
5. Copy the saved `default.xbe` to your console.

If Windows blocks the script: right-click the `.bat` and `.ps1` files > Properties > **Unblock**.

## Overlay colours

| Colour | Meaning |
|---|---|
| Green | Frames per second |
| Blue | Lowest free system RAM since boot (MB) |
| Yellow | Test Drive games: lowest free game heap / graphics pool (MB). Conker: lowest free main heap (MB). OutRun 2006: lowest free space in the game's graphics pool (MB). Forza, RalliSport Challenge 2, 4x4 EVO 2: free system RAM now (MB) |
| White | OutRun 2006 only: lowest free space in the game's general pool (MB) |

## How it works

Each game has a data file in `XboxHDPatcher/games/`. It lists, per option, the byte ranges the
option changes, with their original and patched values. Bytes shared by several options (for
example a section header that more than one option grows) must have identical values. The
patcher:

1. recognises the original XBE by MD5, or recognises a patched one by checking each option's
   bytes and confirming that undoing them gives back the original MD5;
2. rebuilds the file from the original with the ticked options;
3. checks the result against the expected MD5 for that combination before saving.

Technical notes on the patches (addresses, hooks, memory budgets) are in
[`docs/technical-notes.md`](docs/technical-notes.md).

## Adding a game or a language

Drop a new `<game>.json` into `XboxHDPatcher/games/`, or a new `<code>.json` into
`XboxHDPatcher/lang/` (same keys as `es.json`); the patcher picks it up automatically.
Game files can carry translated option texts in their `text` section.
