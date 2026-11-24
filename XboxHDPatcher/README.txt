Xbox HD Patcher v3
==================

What it does
------------
Adds or removes the HD and performance patches on a game's default.xbe, using a
checklist. The console's memory (64MB / 128MB / 256MB) is detected by the patched
game each time it starts, so one patched XBE works on every console.

How to use
----------
1. Unzip this folder anywhere on your PC (keep the "games" folder next to the script).
2. Double-click "Start Xbox HD Patcher.bat".
3. Click Browse... and pick a default.xbe. It can be:
     - the ORIGINAL retail XBE (the recommended patches start ticked), or
     - an XBE saved by this patcher (the patches it already has start ticked).
4. Tick the patches you want. Untick a patch to remove it; untick everything to get
   the original XBE back.
5. Click "Save XBE...". The result is checked against the build verified offline
   before it is written. If you save over the file you opened, the previous file is
   first backed up as default.xbe.bak.
6. Copy the saved default.xbe to the console.

Supported games
---------------
Halo: Combat Evolved (NTSC)
  - HD modes + memory auto-detect
      64MB:   720p, 60 FPS, triple buffering (falls back to double if it does not fit),
              texture cache 14.25MB, videos on (intro in the smaller 4MB video mode).
      128MB+: 1080i if enabled in the dashboard (otherwise 720p), larger caches.
      Widescreen HUD and menus, scope ladders and chapter titles in the right place.
  - Performance tweaks (muzzle-flash lights without the shine pass, near-camera particle cap)
  - FPS / RAM overlay

Test Drive: Eve of Destruction
  - HD modes + memory auto-detect
      64MB:   720p, triple buffering, game heap 43.25MB, intro logo video skipped.
      128MB+: 1080i if enabled in the dashboard (otherwise 720p), stock 50MB heap.
  - FPS / RAM overlay

Test Drive: Off-Road Wide Open
  - HD modes + memory auto-detect
      64MB:   720p, triple buffering, graphics pool 26.05MB.
      128MB+: 1080i if enabled in the dashboard (otherwise 720p). The graphics
              pool is taken from the upper 64MB at boot, as large as fits
              (up to 63.75MB, at least 35MB). (Not yet tested on a 128MB console.)
  - 60 FPS
  - FPS / RAM overlay

HD modes need the HD AV pack with 720p / 1080i enabled in the dashboard.

Overlay colours
---------------
  green  = frames per second
  blue   = lowest free system RAM since boot (MB)
  yellow = lowest free game heap / graphics pool (MB, Test Drive games)

If Windows blocks the script
----------------------------
Right-click the .bat and .ps1 files > Properties > tick "Unblock", then try again.

Changes in v3
-------------
  - Off-Road Wide Open: graphics pool +0.25MB on 64MB; much larger pool on 128MB+.
    Files saved by v2 with HD ticked are recognised as older builds: open the
    original XBE and patch it again.

Updating
--------
New games and options come as new files in the "games" folder; replace the folder
(or the whole patcher) with the newer version.
