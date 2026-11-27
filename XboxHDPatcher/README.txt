Xbox HD Patcher v4.2 by mulzoffh
================================

What it does
------------
Adds or removes the HD and performance patches on a game's default.xbe, using a
checklist. The console's memory (64MB / 128MB / 256MB) is detected by the patched
game each time it starts, so one patched XBE works on every console.

The window is available in English, Spanish and Portuguese (Brazil). It starts in
the Windows language when available; change it with the Language box at the top.

How to use
----------
1. Unzip this folder anywhere on your PC (keep the "games" and "lang" folders next to
   the script).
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
Halo: Combat Evolved (NTSC: original release, revision 1, revision 2)
  - HD modes + memory auto-detect
      64MB:   720p, triple buffering (falls back to double if it does not fit),
              texture cache 14.25MB, videos on (intro in the smaller 4MB video mode).
      128MB+: 1080i if enabled in the dashboard (otherwise 720p), larger caches.
      Widescreen HUD and menus, scope ladders and chapter titles in the right place.
  - 60 FPS (frames interpolated between the game's 30 Hz ticks; game speed unchanged)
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

Forza Motorsport
  - HD modes + memory auto-detect
      64MB:   720p, car texture budget 4.8MB smaller to fit the HD frame buffers.
      128MB+: 1080i if enabled in the dashboard (otherwise 720p), stock texture
              budget plus 16MB more texture memory. When the game starts, the
              frame buffers are reserved in the lower 64MB and the texture heap
              in the upper 64MB. (Not tested on a real 128MB console yet.)
      Menus, HUD, text, videos and the loading icon scaled from 640x480 to the
      full screen.
  - 60 FPS (time step from the screen refreshes, game speed unchanged down to
    20 FPS on stock, overclocked and upgraded CPUs)
  - FPS / RAM overlay

Forza Motorsport (later version: XBE version 0x46, June 2005, e.g. the Portuguese disc)
  - Same three options, ported from the first version (same game code with the
    addresses moved). Not tested on a console yet.
  The patcher tells the two Forza versions apart by themselves.

HD modes need the HD AV pack with 720p / 1080i enabled in the dashboard.

Overlay colours
---------------
  green  = frames per second
  blue   = lowest free system RAM since boot (MB)
  yellow = Test Drive games: lowest free game heap / graphics pool (MB)
           Forza: free system RAM right now (MB)

If Windows blocks the script
----------------------------
Right-click the .bat and .ps1 files > Properties > tick "Unblock", then try again.

Changes in v4.2
---------------
  - Halo: the original NTSC release and revision 1 are supported too (same
    options as revision 2; the game code is identical, only the XBE certificate
    differs). The patcher tells the three releases apart by themselves.
  - Forza Motorsport (both versions), 60 FPS: each step is now timed from the
    screen refreshes instead of the CPU clock. The old timing assumed a 733 MHz
    CPU, so overclocked and upgraded consoles ran too fast (about 9% at 800 MHz,
    1.9x at 1.4 GHz).
  - Forza, 60 FPS: steps are smoothed when the frame rate moves around 30 FPS,
    and the game no longer slows down between 30 and 20 FPS (tested on a 64MB
    console, first version).
  - Forza files saved by earlier versions with 60 FPS ticked are recognised as
    older builds: open the original XBE and patch it again.

Changes in v4.1.1
-----------------
  - Forza Motorsport (both versions): the spinning turbo on loading screens is
    in the right place at 720p / 1080i (tested on a 64MB console, first version).
  - Forza Motorsport (both versions), 128MB+ consoles: the frame buffers and the
    texture heap are reserved when the game starts, to fix the "dirty disc"
    error at 1080i (not tested on a real 128MB console yet).
  - Forza files saved by v4 / v4.1 with HD ticked are recognised as older
    builds: open the original XBE and patch it again.

Changes in v4.1
---------------
  - Forza Motorsport: the later version (XBE 0x46, e.g. the Portuguese disc) is
    supported too.

Changes in v4
-------------
  - Forza Motorsport added.
  - Halo: 60 FPS is its own option (it used to be part of HD). Halo files saved by
    v3 open with both HD and 60 FPS ticked.
  - Test Drive games: the HD option also clears the XBE's 64MB-limit flag, so
    128MB / 256MB consoles give the game their full RAM. Test Drive files saved by
    v3 with HD ticked are recognised as older builds: open the original XBE and
    patch it again.
  - Window in English, Spanish and Portuguese (Brazil).

Changes in v3
-------------
  - Off-Road Wide Open: graphics pool +0.25MB on 64MB; much larger pool on 128MB+.

Version numbers
---------------
  x.1, x.2 ...  another version of a game that is already supported
  x.y.1 ...     fixes to games that are already supported
  5.0, 6.0 ...  a new game

Updating
--------
New games and options come as new files in the "games" folder, new window
languages as files in the "lang" folder; replace the folders (or the whole
patcher) with the newer version.
