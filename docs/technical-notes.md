# Xbox HD patch notes (session 2026-11-23)

Upload this file with the XBEs in a new chat to skip re-analysis. All addresses are virtual addresses (base 0x10000).

## Builds in this round
| File | Based on | MD5 |
|---|---|---|
| Halo_1_NTSC_HD_v9.xbe | Halo v8 60fps smooth | b16ab4c85a9243ce02d97f38bdb6f058 |
| Halo_1_NTSC_HD_v9_TB.xbe | v9 + triple buffering | b93106b2a6d0a757a334b3bdfec14269 |
| TDEoD_HD_v29.xbe | TDEoD v28 | 8e8160dbfda501253e57229ab893c9d2 |
| TDWO_HD_v3_stretch.xbe | TDWO v2 stretch | 6d62cdd3ff72096566641ac206f84bae |

## Halo (retail NTSC, D3D8 3925)
**v8 architecture (from earlier chats):**
- Entry stub at 0x10CD0. MmQueryStatistics >0x4000 pages → patches the kernel `0x3FDF→0x7FCF` and forces a cold reboot on exit. It then calls 0x3B8000 (256MB cache scaling), which comes back to 0x10D64 with `ebp` = extended-RAM flag. AvSendTVEncoderOption(6) reads the AV pack.
- The baked-in values are for 1080i. Runtime tables apply the alternatives: the 720p word table is at 0x10EC8 (0x12 entries, addr+word), the 720p dword table at 0x10F34 (0xF entries, addr+dword), and the 64MB cache table at 0x10FAC.
- Hook 0x10E52 wraps the calls at 0x5D2EF and 0x5D8D9 to 0xD35A0 (UI/HUD). It temporarily sets the window rect 0x2FC6F4 to a virtual 640×480 so 2D draws stretch to fullscreen.
- The 60fps interpolation C code is at 0x3B5000–0x3B6588. Its BSS is at 0x3B6588–0x3B8000 and must not be reused.

**Key engine addresses:**
- Screen bounds are int16s at 0x1F8C5C (top, left, bottom, right). The frame/safe bounds are at 0x1F8C64. The window rect is at 0x2FC6F4.
- Device init is at 0x7FA10, with D3DPRESENT_PARAMETERS at [esp+0x18]:
  - A8R8G8B8 colour and D24S8 depth (32-bit already)
  - BackBufferCount 0, SwapEffect DISCARD
  - Flags 0x31 for 1080i, 0x51 for 720p
- Render targets:
  - 0x2E35A4 is the back buffer and 0x2E35A8 the depth buffer.
  - 0x2E359C[2] are back-buffer-as-texture aliases, refreshed lazily in 0x7E790.
  - Effect targets: 0x2E35AC (320×240), 0x2E35BC and 0x2E35C4 (128×128), 0x2E35CC and 0x2E35D4 (64×64), 0x2E35DC (128×128 with 4 mips).
  - set_target is 0x7E8A0 (index in di) and set_target_as_texture is 0x7E790.
- `rasterizer_present` (with optional screenshot bitmap) is 0x7EDF0.
- D3D functions: CreateDevice 0x184CE0, Present 0x185670, GetBackBuffer 0x181520, SetViewport 0x1817F0.
- 2D primitives (real pixels relative to the window rect): screen geometry 0x79420, rect fill 0x11A260, bitmap rect 0xD19A0.
- Frame functions: main render 0x5DBC0, per-player window 0x5D820, render_frame_pregame (menus/loading) 0x5D260.
- Loading screen ("glowy halo"):
  - progress_bar_display is 0xD5120, which calls draw 0xD4C40.
  - The ring sprite is drawn at 0xD4420. Its texture is a 320×240 linear image, and the texcoords come from rect/2.
  - The feedback blur uses the front buffer, drawn at 0xD42F0 via helper 0xD3EE0.
- Scope mask:
  - The weapon HUD screen effect is 0xD6B00, which calls 0x6C460 `rasterizer_screen_effect`.
  - 0x6B490 is `..._set_texture_transforms`. It computes u = (x + (bw+1−W)/2)/bw.

**v9 changes:**
1. Loading screen. The ring rect at 0xD4749/0xD4751 and 0xD50AA/0xD50B2 is back to 640/480, and the matching 720p table entries are neutralised. v8 had set it to 1920×1080, which made the 320×240 texture sample 0–960 × 0–540, so the image filled only the top-left 640×480.
2. Scope/night-vision mask. A hook at 0x6B601 calls 0x3B821B, which scales the dimensions of non-linear screen-effect bitmaps by (screenW/640, screenH/480). The mask now fills the screen with the same stretch as the HUD. Before this it sat at native size in the centre.
3. TB build only:
   - 0x3B80BB → 0x3B8210 saves `ebp` to g_ext (0x3B8200).
   - The CreateDevice call at 0x7FB7A goes through 0x3B82B1, which sets BackBufferCount=1 when g_ext is set.
   - 0x7E7C0 is NOPed so the back-buffer texture alias refreshes from GetBackBuffer(0) on every use.
- New code is at 0x3B8200–0x3B82CA. The $$XSIMAGE section was grown to vsize/rsize 0x4C60, and the image size is now 0x3A8400.

**Known or untested:**
- The multiplayer scoreboard/postgame draws a 640×480 background at 0x10705B through 0x106F20. It's called outside the virtual-window hook, so it's probably still in the top-left.
- The 1080 back-buffer alias pitch is 10240 (descriptor 0x9F43777F). The night vision sampled correctly in the photos, so this is probably fine.

## Test Drive: Eve of Destruction (XDK 5849 LTCG)
- The v28 stub at 0x109E0 patches the game at runtime.
- The CreateDevice wrapper is at 0x10D08 (pp at [esp+0xC]). In HD it sets W/H from 0x10E50/0x10E54, format 6, no MSAA (0x11) and Flags from 0x10E68.
- Original game: 640×480 R5G6B5, MSAA 0x1121, SwapEffect 3 (COPY), interval ONE, double buffered.
- **v29:** a trampoline at 0x10F50 is called from 0x10D37. It sets SwapEffect=1 (DISCARD), and BackBufferCount=1 when W=1920 (1080i only happens with >64MB).

## Test Drive: Off-Road Wide Open (D3D8 3925)
- The v2 stub is at 0x10960. The config table at 0x10E24 has 3 entries of 0x1C bytes: 1080i, 720p, 720p on 64MB. A 640×480 fallback follows at 0x10E78. Field +0x18 is a "low-memory" flag, set only on entry 2.
- The CreateDevice wrapper is at 0x10B62.
- The game's own defaults are X8R8G8B8 (32-bit), D24S8, BackBufferCount=1 (already triple buffered) and FLIP with no MSAA.
- The resource pool size is a dword at 0x18EDB0, initially 0x01B00000 (27MB).
- **v3, entry 2 (64MB 720p):**
  - It no longer forces R5G6B5; it sets BackBufferCount=0 instead (0x10B8C).
  - The pool cut goes from 2.4MB to 4.5MB (0x10AB0), and the fallback restore matches (0x10CF8).

## Round 2: every optimisation on 720p + 1080i, 64MB + 128MB
| File | Based on | MD5 |
|---|---|---|
| Halo_1_NTSC_HD_v10.xbe | Halo v8 | 1b74416585d75e8254476204abb69733 |
| TDEoD_HD_v30.xbe | TDEoD v28 | 28d56ce7498f5f65893e393f9270c38b |
| TDWO_HD_v4_stretch.xbe | TDWO v2 | 3bb64de61ee1fed5691e3a0855772e4c |

**D3D tiling finding (all three games):** at CreateDevice, D3D tiles the frame buffers (SetTile 0) and tiles plus Z-compresses the depth buffer (SetTile 1, flags 0x80000001, or 0x84000001 for 32-bit Z). It skips both when the width is 1920.
- Skip sites:
  - Halo, D3D 3925: 0x188BA8 and 0x188C6A
  - TDWO, D3D 3925: 0x15A838 and 0x15A8FA
  - TDEoD, D3D 5849: 0x1D0606 and 0x1D07AA
- The 1920 pitch is already padded to a valid tile pitch: 0x2800 on 3925, 0x2000 on 5849.
- Z-compression tag RAM is finite. Nouveau allocates 1 tag per 64B per memory partition. An 11MB 1080 depth buffer probably doesn't fit, which is likely why MS skipped 1920.
- v10/v30/v4 tile at 1920 too. A hook on the depth SetTile clears the ZCOMPRESS bit (bit 31) when the pitch is above 0x1400, so 720p keeps stock Z compression.
- TDWO v2 had forced tiling OFF in every HD mode (stub wrote 0xEB at 0x15A838 and 0x15A8FA). v4 turns it back on.

**Per game:**
- **Halo v10:** v9 fixes, plus the following.
  - Triple buffering on all HD modes: CreateDevice wrapper at 0x3B829E, and the alias refresh at 0x7E7C0.
  - 64MB table texture cache 0xF0 → 0xB4 (15MB → 11.25MB) at sites 0x2CAB2, 0x323EE, 0x32E77 and 0x33C1F. This pays for the 3rd 720p buffer.
  - zc_hook at 0x3B82AE, called from 0x188CB7.
- **TDEoD v30:**
  - pp_hook at 0x10F50 sets DISCARD and BackBufferCount=1 for 720p and 1080i.
  - The 64MB 720p game heap (table 0x10ECC) goes from 0x2B00000 to 0x2700000 (43 → 39MB). The stock heap is 50MB (XPhysicalAlloc at 0x2D1D1).
  - zc_hook at 0x10F64, called from 0x1D0806 (LTCG: eax = index, ecx = pTile).
- **TDWO v4:**
  - Tiling restored.
  - zc_hook at 0x10EB0, called from 0x15A947.
  - 64MB 720p keeps 32-bit and the game's own triple buffering (0x10B8C is now a harmless store). The pool cut is 8MB (0x10AB0 and 0x10CF8).

## Round 3: FPS + free-RAM overlay (Halo v11, TDEoD v31, TDWO v5)
- **What's on screen:** a small black box in the upper-right corner with two rows.
  - Top row (green): frames presented, averaged over each second.
  - Bottom row (cyan): free physical RAM in MB, one decimal (kernel MmQueryStatistics.AvailablePages × 4KB).
- **How it draws:** seven-segment digits made of D3D Clear() rectangles, drawn just before the frame flips.
  - Clear ignores render state, textures and shaders, so the game's state caches are untouched.
  - Cost is 3 Clear calls with about 25 tiny rects per frame. That's negligible on NV2A.
  - Size and position scale from the device viewport: digit height = H/40, right margin W/32, top margin H/24. The same look at 480p, 720p and 1080i.
- **Kernel calls:** KeTickCount (ordinal 156) and MmQueryStatistics (ordinal 181), found at runtime through the kernel export table. No import-table changes.
- **Halo v11 (from v10):**
  - Code at 0x3B8400. XSIMAGE grows to 0x3B8E00.
  - Hook: call at 0x7EF85 (was `call 0x185670`) → ovl_present → draw → `jmp 0x185670`.
  - Uses device [0x192390], viewport +0xB00, Clear 0x1830A0.
- **TDEoD v31 (from v30):**
  - Code at 0x2EA680. $$XSIMAGE grows to 0x1A00, flags 0x38 → 0x7.
  - Hook: D3D Swap entry 0x1CCB20 (`53 56 8b 35 98 ac 1d 00` → `jmp gate`).
  - The gate draws only when that Swap actually flips, using D3D's own frame-counter test:
    - flags 0 → 5
    - device[+8] & 0x4000 ? flags & 3 : flags & 4
  - Why the gate: the per-frame function 0x13C4C0 calls Swap(2) first and Swap(4) last, and which one flips depends on the device mode. The gate is right in either mode and also covers boot/menu swaps. All 7 mode/flag cases were checked by running the gate in a 32-bit harness.
  - Uses device [0x1DAC98], viewport +0xEE0, Clear 0x1CCCD0.
- **TDWO v5 (from v4):**
  - Code at 0x54B620. $$XSIMAGE grows to 0x1A00, flags 0x38 → 0x7.
  - Hook: call at 0x10653C (was `call 0x156790`).
  - Uses device [0x1633F0], viewport +0xB00 (virtual coords; D3D scales Clear rects), Clear 0x1559A0.
- **Verification:**
  - The overlay bytes were extracted from each built XBE and run in a 32-bit Linux harness with a fake device, Clear and kernel.
  - Rendered output was checked at 1280x720, 1920x1080 and 640x480.
  - Byte diffs against v10/v30/v4 show only the hook site, section header and size_image.

### Reading the RAM number
- It is free physical memory the kernel has not handed out.
- **It cannot see unused space inside each game's own pools.** Those are counted as used the moment they're reserved:
  - TDEoD: 50MB stock heap, 39MB on 64MB 720p.
  - TDWO: 27MB pool, 19MB on 64MB.
  - Halo: texture/geometry/sound caches.
- What it does show:
  - How much headroom is left on 64MB at 720p, worst case being the heaviest track or map.
  - Whether 128MB consoles leave most of the upper 64MB idle.
- If 64MB shows several MB free during the heaviest scene, that space can go back into a cache: Halo's texture cache, or the TD heap/pool.

## Round 4: game-heap headroom readout (TDEoD v32, TDWO v6; these replace v31/v5)
- **What's new:** a third overlay row (yellow): the **lowest free space the game's own heap has had since boot**, in MB.
  - It only ever goes down.
  - After playing the heaviest content, it is the amount that can safely be cut from the heap, minus a safety margin.
- **TDEoD heap:** a stack allocator, object at 0x223188, vtable 0x1FA9E0, alloc 0x2D590.
  - +4 current offset, +8 size, +0xC base, +0x14 peak offset.
  - The game already tracks the peak itself (the "Max alloc: %dK" debug string).
  - Readout = [0x223190] − [0x22319C]. Hidden until the heap exists ([0x223194] ≠ 0).
- **TDWO pool:** two-ended stack allocator 0x10BD30.
  - Base [0x220F74], size [0x18EDB0], bottom offset [0x220F78] grows up, top offset [0x220F7C] grows down.
  - All other writes to those offsets are frees or resets: 0x969EF, 0x96AED, 0x96BC7, 0xBE327, 0x10BF80, 0x10C76E, 0x1105C6, 0x10698A.
  - Both successful allocation paths exit through 0x10BDE3 (`8b c6 5e c3 90`, the 5th byte is padding). That exit is now a `jmp wo_track`, which records min(top − bottom) and then runs the original `mov eax,esi / pop esi / ret`.
- **Overlay code:** the MB-row drawing is now a subroutine (row_mb). A Clear call is never issued with count 0, because count 0 would clear the whole viewport. Halo v11 keeps the earlier overlay (script saved as overlay_v11.py).
- **Verified in the 32-bit harness:**
  - TDEoD: 39MB heap with 31,000,000 bytes peak → shows 9.4.
  - TDWO: three allocation states with 17/8/16MB free → shows 8.0. eax and esi come back correctly through the tracker.
  - Byte diffs vs v30/v4 show only the hook sites, the last section and size_image.

### Using the number
1. On a **64MB** console at 720p, play the heaviest content:
   - the longest or most detailed tracks
   - full opponent fields
   - split-screen, if the game has it
   - menus → race → menus a few times
2. Note the yellow number at the end. It resets on reboot.
3. Next build: cut the 64MB heap/pool by (yellow − about 1.5MB margin).
   - TDEoD: table 0x10ECC, currently 0x2700000.
   - TDWO: pool cut at 0x10AB0 / 0x10CF8, currently 0x800000.
4. Freed RAM only helps if something uses it.
   - About 10MB more is roughly what double-buffered 1080i needs over today's triple-buffered 720p (24.9MB vs 14.7MB of colour + depth).
   - A big enough headroom could make 1080i possible on 64MB for that game. Otherwise it becomes safety margin.

## Round 5: fixes from the first hardware test (64MB console, 720p)
**What the user saw:**
- Halo v11: no boot.
- TDEoD v32: black screen with music and working menus, then a freeze with heap headroom 0.0 and free RAM 9.3MB.
- TDWO v6: menus work, but it freezes loading any track. Pool headroom was 2.3MB and free RAM 8.9MB.

**Causes and fixes:**
- **TDEoD black screen = v29's SwapEffect COPY → DISCARD.**
  - D3D only enters "copy mode" (device flag +8 bit 0x4000) when MultiSample & 0x3000 or SwapEffect == COPY (0x1D0372..0x1D0390).
  - The game's frame function 0x13C4C0 relies on copy mode: Swap(2 = BYPASSCOPY) switches to the display buffer, the game draws its own full-screen copy quad, then Swap(4 = FINISH) shows it.
  - Under DISCARD there is no copy mode, so the quad never puts the frame on screen.
  - **Fix:** 0x10D37 back to `a1 68 0e 01 00`. The game's own present params and copy path are restored in every mode, so v30's forced triple buffering is gone for TDEoD.
- **TDEoD freeze = 64MB heap 39MB too small** (the overlay showed 0.0 headroom). Back to v28's 43MB (0x10ECC = 0x2B00000).
- **TDWO track freeze = pool overrun.** 0x10BD30 calls the fatal error "xbox d3d heap overrun" (0x11000 → int3), and the 8MB 64MB pool cut caused it.
  - Back to v2's 0x258000 cut (0x10AB0 / 0x10CF8).
  - To afford 32-bit on 64MB: BackBufferCount = 0 (v3's stub, 0x10B8C `c7 43 0c 00000000`).
- **Halo v12:** CreateDevice now goes through cd_hook2 at 0x3B8400.
  - It forces BackBufferCount = 1 only when word [0x2CAB2] is still the stock 0x160. That word is written solely by the 64MB table, so 64MB stays double-buffered.
  - The 64MB texture cache is back to 0xF0 (15MB, as in v8/v9).
  - Everything else from v10 is kept, plus the overlay.
- **Overlay:** blue now shows the **lowest** free RAM seen since boot, like the yellow row. Verified with changing readings in the harness.

**Builds and diffs:**
- TDEoD v33 vs your v28: overlay, Swap gate, and the 1080i-only tiling/Z-compression changes. The heap value and swap path are identical to v28.
- TDWO v7 vs your v2: overlay, pool tracker, 64MB double buffer instead of R5G6B5, and the 1080i tiling.
- Halo v12 vs v10: 64MB cache values, cd_hook2, overlay.

## Round 6: hardware results and follow-ups
**Measured on 64MB at 720p** (blue = lowest free system RAM, yellow = lowest game-pool spare):

| Build | Result | Blue | Yellow | Verdict |
|---|---|---|---|---|
| Halo v12 | boots and runs | 0.5MB | n/a | No room for a third buffer on 64MB. That is why v11 would not start. |
| TDEoD v33 | works | 5.1MB | 0.2MB | Heap is nearly full. |
| TDWO v7 | works | 1.6MB | 2.3MB | Combined 3.9MB is not enough for a third 3.69MB buffer with any margin, so it stays double-buffered on 64MB. |

**TDEoD v34:** 64MB heap 43MB → 45MB (0x10ECC = 0x2D00000). Expected readings: about 2.2MB heap spare and about 3.1MB system spare. One-byte diff from v33.

**Halo scope, in progress:**
- The cyan "angle tick" ladders are Halo's *multitexture overlays*, not normal HUD anchors. Chimera's widescreen code treats them as a separate path, and its notes say they are misaligned at widescreen too.
- v8 draws the HUD inside a virtual 640×480 window via its wrapper at 0x10E52 around the 0xD35A0 calls, then stretches it.
- The left ladder sits at about 2 × 93 = 186 HD. That is correct.
- The right ladder sits at about 545 HD = about 273 virtual. It should be about 547 virtual (1094 HD). Something on its path uses a real-screen quantity.
- Overlay geometry ends up in 0x69AB0 (via 0x5EAA0). That function converts pixels with the live bounds at 0x2FC6F4 and is HD-correct, so the bad position comes from the weapon-HUD caller.
- Separate likely bug: the full-screen fade box at 0xD36D6 is a hard-coded 640×480 rect.

## Round 7: triple buffering on 64MB, 60fps
**TDWO v8 (TB_60), from v7:**
- **64MB triple buffering:**
  - 0x10B8C back to the "harmless" store, so the game keeps its own triple buffering.
  - 64MB pool cut 0x258000 → 0x474000 (4.45MiB), giving a pool of 22.55MiB.
  - Sizing from v7's minimums (pool 2.3, system 1.6): the third 720p buffer is 3.516MiB, and the even split leaves about 0.24MiB spare in each.
- **60fps:**
  - TDWO counts vblanks in a callback at 0x1063B0 (into [0x1F2D78]). Before Present, the loop at 0x10651F spins until that count reaches [0x18EE00].
  - [0x18EE00] is 2 in races (written at 0x13091 and 0xD0747, so 30fps), 1 in menus (0xD042C), and 0 with the "noframelock"/"novblank" developer switches.
  - Patch: 0x10651F `a1 00 ee 18 00` → `b8 01 00 00 00`, so it always waits one vblank (60fps with vsync).
  - Timing is safe: the physics step 0x18D5CC is measured frame time, clamped to 0.0001–0.1s, and its minimum is disabled at 0x15BDC. Higher fps does not speed the game up.

**TDEoD 60fps:**
- Nothing to patch. Present interval is ONE, there is no frame-lock loop, and the timestep is measured: [0x28A278] = elapsed ms × 0.001, capped at 0.25.
- Any 30 you see is GPU load. The game's copy-mode present makes it behave like double buffering.

**Halo v13 (TB), from v10:**
- **What actually went wrong in v10:** the 64MB table entries all describe one texture cache.
  - Page count in 16KB pages: 0x2CA9C, 0x32353, 0x32388, 0x3238F, 0x323D8, 0x33C09.
  - Page count minus 2: 0x3241A.
  - High word of the byte size: 0x2CAB2, 0x323EE, 0x33C1F, and 0x32E77, which is the XPhysicalAlloc size in the boot memory map at 0x32E40.
  - v10 changed only the byte size (15 → 11.25MB) and left 960 pages, so the cache manager overran its block. That is the likely cause of v11's no-boot.
- **Fix:** all 11 entries set consistently to 11MB: 704 pages (0x2C0), 0x2BE, and bytes 0xB0.
- **Expected free RAM on 64MB:** about 0.5 + 4.0 − 3.52 ≈ 1.0MB.
- Triple buffering on every mode via v10's cd_hook. Overlay included.

**Boot memory map (0x32E40, XPhysicalAlloc):**

| Region | Size | Placement | Stored at |
|---|---|---|---|
| Game state | 0x345000 | phys 0x61000 | [0x2E2D14] |
| Tag cache | 0x1600000 | phys 0x3A6000 (VA 0x803A6000) | [0x2E2D18] |
| Texture cache | 0x1600000 stock / 15MB / 11MB | any, write-combined | [0x2E2D1C] |
| (probably sound) | 0x400000 | any | [0x2E2D20] |

## Round 8: TDEoD corrections and triple buffering (v35)
**Corrections to earlier notes:**
- **No full-screen copy happens.** The game calls Swap(2 = BYPASSCOPY), so D3D's copy/filter calls (0x1CBED0 / 0x1CBD40, gated by flags & 1 in 0x1CC6C0) never run.
- **The quad in 0x13C4C0 is a fade overlay,** not a copy. Its colour is 0xFFFFFF or black with alpha = 255 − f(), and it is skipped when the alpha is 0.
- **The stock game was double-buffered.** Its present params (0x13CDDD) are: BackBufferCount 1, MultiSample 0x1121, SwapEffect 3 (COPY), Interval 1.
- v29/v30's "triple buffering" was only the DISCARD change (BackBufferCount was already 1), and that is what broke the picture.

**v35 (from v34):**
- 0x10D37 → the trampoline at 0x10F50, which now sets BackBufferCount = 2 and leaves SwapEffect at COPY.
- D3D stores buffer count + 1 at [dev+0x1A10]. When it is 3, 0x1CC6C0 rotates the surface memory between the surface objects (it swaps their +4/+8 fields, 0x1CC6E3), so the game's cached surface pointers stay valid.
- 64MB heap 45 → 43.75MB (0x2BC0000) to pay for the 3.52MiB buffer.
- Expected from v33's minimums: about 0.95MiB heap spare and about 0.9MiB system spare.
- 1080i on 128MB adds 8.3MB, which is fine there.

## Round 9: Halo v13 no-boot, diagnosis builds
**Halo init order** (0x56960): 0x7F140 → 0x32E40 (memory map: game state, tag cache pinned at phys 0x3A6000, texture cache, 4MB block) → 0x56A20 → … → 0x7FA10 → CreateDevice.
- The frame buffers are allocated last, from whatever contiguous physical memory is left. Freeing 4MB in total does not guarantee a single 3.52MB hole.

**Two remaining suspects:**
- (a) The third buffer has no contiguous room, so CreateDevice fails.
- (b) An 11MB texture cache is too small to boot.

**v14 "TBauto":**
- cd_hook3 sets BackBufferCount = 1 and calls CreateDevice itself, copying the 6 stdcall args.
- On failure it sets BackBufferCount = 0 and tail-jumps to the real CreateDevice, so it retries as double-buffered.
- The FPS digits show the result: green means triple buffering is active, orange means it fell back.
- Harness-verified: both paths pass identical args, the stack balances, and the colour flag is set.

**v14a:** same 11MB cache, double-buffered on 64MB (cd_hook2 gate), so it isolates suspect (b).

## Round 10: results and TDEoD v36
**Halo:**
- v14 showed green FPS (the triple-buffered CreateDevice succeeded) and then froze. v14a (11MB cache, double-buffered) also fails.
- Conclusion: an 11MB texture cache is too small for Halo. The workable minimum is somewhere between 11 and 15MB.
- With 0.5MB free at 15MB, a third 720p buffer (3.52MB) would need the cache at or below about 12MB, so triple buffering on 64MB is not workable without other cuts.
- Halo stays on v12: double-buffered on 64MB, triple on 128MB+.

**TDEoD v35:** large FPS gain, but the intro XMV video stopped playing.
- IntroPlayVideo (0x10B490) uses the XMV library plus its own thread. When it fails with ERROR_NO_SYSTEM_RESOURCES (0x5AA) it frees heap memory (0x2D750 on the heap at 0x223188) and retries, so video playback is sensitive to memory.
- Likely cause, if the test was on 64MB: v35 left about 2.3MB less system RAM than v34.
- Ruled out: the other CreateDevice path 0x13CCC0 is the dirty-disc screen (dx_bad_media_handler), not video.

**v36 (from v35):**
- The trampoline sets BackBufferCount = 2 only when byte [0x2D1D4] == 0x20. That is, the heap push imm at 0x2D1D1 is still the stock 0x3200000. The boot stub (0x10B6C) rewrites it only on 64MB.
- 64MB heap 44MB (0x2C00000), double-buffered: about 1.2MB heap spare and about 4.1MB system spare by v33's numbers.

## Round 11: 64MB-only experiments (the user's only console is 64MB)
**TDEoD findings:**
- In v35 the menu background XMV still plays; only the boot intro fails.
- The intro plays while the game is still initialising, which is the moment with the least free memory.
- 0x2D750 is only a heap debug dump. It does not lend memory to the video player.

**TDEoD v37 = v35 with the 64MB heap at 43MB** (0x2B00000, the user's v28 value): 0.75MB more system RAM at boot than v35. The heap margin on tracks returns to about 0.2MB, as measured in v33.

**Halo v15 = 64MB texture cache at 12MB, set consistently** (pages 0x300, pages−2 0x2FE, bytes 0xC0), plus v14's CreateDevice fallback (green = triple, orange = double).
- Budget: 0.5 + 3.0 − 3.52 ≈ 0MB. This is expected to be at or over the limit.

## Round 12: results; TDEoD v38 "heap loan" for the boot intro
**Results:**
- Halo v15 (12MB cache, triple) boots, then crashes after the intro videos. Halo 64MB triple buffering is not viable with the cache cut, so Halo stays on v12.
- TDEoD v37 (43MB heap, triple): no intro. In game, blue 1.6 and yellow 0.2, which is v33's 5.1 minus the 3.52MB buffer.

**TDEoD boot order** (main init 0x158AC0):
1. Device setup at 0x158B1E (allocates the frame buffers).
2. Heap 0x2AAA0 → 0x2D190 at 0x158B8A: XPhysicalAlloc(size, −1, 0x40, 4) at 0x16FC1F → heap init 0x2D480(base, size), with the base copied to [0x2375B0].
3. … 0x118E0 → 0x11100 → IntroPlayVideo(edi = file) at 0x114D2 (logos.xmv) and 0x114DF (the second intro movie).

**v38 = v37 + intro_wrap on both IntroPlayVideo calls:**
1. If the heap offset [0x22318C] is still 0 (nothing allocated yet), XPhysicalFree the heap base (0x16FC8F, the same call the game's shutdown at 0x2D200 uses).
2. Play the video.
3. XPhysicalAlloc again with the original arguments, re-run init, and update [0x2375B0].
- If the heap is already in use, the video runs exactly as before.
- Harness-verified: both paths pass edi through, return the result in eax, preserve esi/ebx/ebp, balance the stack, and update both base fields.
- **Risks:**
  - Something touches the heap during the video (unlikely: the heap is empty and the main thread is blocked in IntroPlayVideo).
  - The XMV player leaves a stray allocation, so the 43MB block cannot be re-allocated in one piece. The game would then crash right after the intro.

## Round 13: TDWO v8 result → v9 / v8b
**TDWO v8 (64MB triple + 60fps):** 60fps works. It crashed mid-race with blue 1.6 and yellow 0.2.
- The yellow reading is the last successful pool minimum. The next allocation did not fit, which triggers the fatal "xbox d3d heap overrun" (0x11000 → int3).
- So the pool's true peak is above what v7's sessions showed.
- Budget, using v7's minimums: triple buffering needs pool spare ≥ 1.92MB, but the true v7 spare is below 2.11MB minus the failed allocation. On 64MB this is marginal or negative.

**Builds:**
- **v9 (DB_60) = v7 + the 60fps patch only.** Safe 64MB layout; one-instruction diff from v7.
- **v8b (TB_60) = v8 with the pool cut 0x474000 → 0x3B4000.** That moves 0.75MB from system RAM back to the pool: about 0.95 pool spare and 0.85 system at the v8 crash point.
- **Possible later fix: "pool spill".** On overrun, take the allocation from free system RAM instead of halting, and free the spilled blocks when the pool resets (0x106966). This would make triple buffering on 64MB robust.

## Round 14: Halo v16, triple buffering on 64MB via the sound cache
**Halo's fourth boot allocation** ([0x2E2D20], 4MB) is the **sound cache**: cache manager 0xA6A40 with 0x400 pages of 4KB (shift 12) and 0x200 entries, set up at 0x32CD0. Its size appears only at:
- 0x32D0E: page count 0x400.
- 0x32E8A: XPhysicalAlloc size 0x400000.
- 0x288B5: range check `add ecx,0x400000`.
- 0x33ED0 also returns 0x400000, but nothing references it (dead code).

**Why the earlier attempts failed:**
- v14a (11MB texture cache, double-buffered, plenty of free RAM) did not boot, so 11MB is below Halo's minimum texture cache.
- v15 (12MB, triple) at about 0MB spare probably just ran out of RAM.

**v16 (64MB only; 128MB is unchanged):**
- Texture cache 13MB: pages 0x340, pages−2 0x33E, bytes 0xD0.
- Sound cache 2MB: three new entries appended to the 64MB table at 0x10FEE (32D0E ← 0x200, 32E8C ← 0x20, 288B7 ← 0x20), with the table loop count at 0x10DD3 raised from 0xB to 0xE.
- Triple buffering with the cd_hook3 fallback.

**Budget:** 0.5 + 2 + 2 − 3.52 ≈ 1MB spare.

**Risks:**
- 13MB may still be below the texture minimum (between 11 and 15).
- A sound larger than 2MB could not load. Watch for missing or cut-off sounds in big fights.

**Intro video:** Bink buffers are freed after playback, and the Bink code sections total only about 168KB. Dropping the intro would barely help, so it is left in.

## Round 15: results and Halo v17 / v17b
**Results:**
- Halo v16 (13MB texture, 2MB sound) gives a black screen at boot. Before v16 the boot problem was suspected to be the texture cache; this time the likely cause is the 2MB sound cache.
- TDWO v8b crashed while loading a different race. The readings stuck at 2.9/2.9 because nothing is drawn during loading, so the overlay cannot sample at that moment.
- TDEoD v38: still no intro (the heap is probably already in use by then). In game, blue 1.6 and yellow 0.2.

**Halo builds (64MB only, triple with fallback):**

| Build | Texture | Sound | Expected spare |
|---|---|---|---|
| v17 | 13MB | 3MB (pages 0x300, alloc/range high word 0x30) | ≈ 0MB |
| v17b | 12MB (pages 0x300, pages−2 0x2FE, bytes 0xC0) | 3MB | ≈ 1MB |

Reading the outcomes:
- If neither boots, a 3MB sound cache is too small.
- If only v17 boots, 12MB textures are too small.

## Round 16: Halo's video player steals from the texture cache
**Results:**
- v17 (13MB texture, 3MB sound) boots and then crashes during the intro.
- v17b (12MB texture, 3MB sound) does not boot.

**Why:** the Bink player 0x2CAE0 (eax = file; used for intro.bik, attract1–3.bik and credits.bik) takes 4MB, or 16MB when flag 0x80 is set, from the top of the texture cache before each video.
- The size goes into [0x2E3248]. The steal happens through 0x32400, the same code that holds the "pages−2" constant.
- The debug string at 0x1F4BD8 says exactly that ("bink failed to … steal some … memory from the … texture cache").
- With a texture cache of 11–13MB, what is left during the video is too small. This likely explains v14a, v15, v16 and v17b as well, not only the sound-cache cuts.

**Patch:** 0x2CB1A `0f 84 f9 02 00 00` (je disabled-exit) → `e9 fa 02 00 00 90` (always take it).
- The exit at 0x2CE19 (pop edi / pop ebx / add esp,0x20 / ret 4) matches the stack at that point.
- Callers check the handle at [0x2E3198] (0 means no video).
- Effect: no intro, attract-mode or credits videos.

**Builds (64MB, triple with fallback):**

| Build | Texture | Sound | Expected spare |
|---|---|---|---|
| v18 | 11MB (v13 entries) | stock 4MB | ≈ 1MB |
| v18b | 13MB | 2.5MB (pages 0x280, high word 0x28) | ≈ 0.5MB |

## Round 17: Halo v18 works; v19
**v18 (videos off, 11MB texture cache, 4MB sound, triple):** works on 64MB, blue 3.6MB.
- The old 0.5MB minimum included the Bink player's own memory.

**v19 = v18 with the 64MB texture cache back to 13MB:** about 1.6MB spare and less texture pop-in.

**Particles and lights, findings for a possible next step:**
- **Particle pools** (created with 0x31E00 at 0x108D9F onward): particle 0x400 entries × 0x70 bytes; particle systems 0x40 × 0x158; particle system particles 0x200 × 0x80.
  - Elsewhere: contrail 0x100 and contrail points 0x400 (0x116A50), glow particles 0x200 (0x993FD), lights 0x380 × 0x7C (0x92784), light volumes 0x100.
  - Pool caps do not help the assault-rifle dip: it never approaches those counts.
  - Changing pool sizes also changes the game-state layout, which could break checkpoint saves.
- **Likely cost of the AR dip:** the muzzle-flash dynamic light (extra environment diffuse and specular passes per light) plus large additive sprites close to the camera (fill rate at 720p).
- **Possible approaches:**
  - Skip the specular pass for short-lived weapon lights.
  - Clamp the on-screen size of particles drawn very close to the camera.
  - `render_lights` (hs command at 0x1EBD38: name 0x226A28, eval 0xEBE50) turns all dynamic lights on or off. That is too blunt.

## Round 18: scope-ladder hunt (diagnostic build v20_DIAG)
**What static analysis established:**
- The HUD is drawn inside v8's virtual 640×480 window: the render-window function 0x5D820 at 0x5D8D8 → 0x10E52 → 0xD35A0, mostly through indirect calls.
- **0x79420(params, verts)** is the HUD/menu bitmap and overlay quad drawer: stdcall with 2 args.
  - Vertices are 4 × {x, y, u, v, colour} with a 0x14-byte stride.
  - Pixels are converted to screen coordinates through the live (virtual) bounds at 0x2FC6F4.
  - Screen-anchored maps are blended in the vertex shader (flags at params+8/9/A → constants). Both are correct under v8's stretch.
  - Callers: 0x2CF86, 0x62752, 0xD1EB4 (inside D19A0, the clipped-rect bitmap helper), 0xD6673 (D6500), 0xD6869 (D6690), 0xD6A29 (D6880, the rotated loading spinner), 0xE12C9, 0xE14DC, 0x11A38D.
- 0x69AB0 is the text/glyph path (callers 0x5EC3D and 0x5EE05 only).
- **Side finding:** several 3D effect routines upload a hard-coded screen half-size (320.0, 240.0) as a vertex-shader constant (register −84 via 0x183F90): 0x68857 (fn 0x678D0), 0x75F46 (0x75C10), 0x764FE (0x76200), 0x7DA4E (0x7D490). v8 never updated these for HD. Not yet acted on.

**v20_DIAG (from v19):**
- 0x79420 `sub esp,0xC0` → `jmp quad_probe`.
- The probe looks for a narrow (< 24px), tall (> 40px) quad with its left edge between 230 and 310 virtual px, where the misplaced ladder sits.
- It records the return address into its caller, plus the next stack value that follows an E8 call (the caller's caller).
- While captured, the overlay's green row shows the first address and the blue row the second (ignore the ".0").
- Harness-verified: the ladder-like quad is captured; the left ladder and wide quads are ignored; the call returns normally.

## Next ideas (not done yet)
- Halo: put the scoreboard path inside the virtual window.
- Use the overlay to measure the 64MB free-RAM minimum per game, then give the spare back to the caches.
- Instrument pool high-water marks for TDEoD's heap and TDWO's pool. Only this shows how much of each pool is actually used.
- 16-bit depth buffer for the TD games on 64MB. Saves about 1.8MB at 720p, at a cost of z-fighting at distance.

## Round 19: Halo v20b (diag + HD effect constants), TDWO v8d, TDEoD v37b
**Halo v20b_DIAG (from v19):**
- CreateDevice hook now also writes the real half-resolution into the eight hard-coded 320/240 vertex-shader constants (X: 0x6885E, 0x75F4A, 0x76502, 0x7DA52; Y: 0x6886F, 0x75F52, 0x7650A, 0x7DA5E), with CR0.WP cleared. 720p → 640/360, 1080i → 960/540. These feed the effects that sample the back buffer (camo, distortion).
- The quad probe at 0x79420 now records the latest quad that covers virtual x=272, is at most 96 wide and more than 40 tall, and skips the UI-widget renderer (0xD3250–0xD35A0).
- Harness: triple → fallback double, stack balanced, constants 640.0/360.0 at 1280×720; probe accepts/rejects all five test cases correctly.

**TDWO v8d = v8b with the 64MB pool cut 0x3B4000 → 0x2B4000** (0x10AB0 and 0x10CF8): +1MB pool, −1MB system RAM. Estimate at v8's crash point: pool spare about 1.95MB, system about −0.15MB. Watch blue.

**TDEoD v37b = v37 with the 64MB heap 0x2B00000 → 0x2B40000** (0x10ECC): +0.25MB heap. Expected in game: blue about 1.35, yellow about 0.45.

**TDWO v8e = v8d with the 64MB pool cut 0x2B4000 → 0x1F4000** (0x10AB0 and 0x10CF8): another +0.75MB pool / −0.75MB system RAM, 1.75MB more pool than v8b in total. Two-byte diff from v8d.

**TDWO v8f = v8e with the 64MB pool cut 0x1F4000 → 0x134000** (0x10AB0 and 0x10CF8): another +0.75MB pool / −0.75MB system RAM, 2.5MB more pool than v8b in total. Two-byte diff from v8e.

## Round 20: Halo v21 (+0.75MB texture cache), v21_DIAG (multitexture probe); TDWO v8f works
- **TDWO v8f works** (user confirmed): pool cut 0x134000, 2.5MB more pool than v8b, triple buffering at 60fps on 64MB.
- **Halo v21 = v19 base + 64MB texture cache 13 → 13.75MB** (pages 0x340→0x370, pages−2 0x33E→0x36E, size high word 0xD0→0xDC in all 11 table entries), plus the HD effect-constant fix from v20b, without the probe. Harness: triple→double fallback, constants 640/360, overlay draws.
- **v20b probe result:** zoomed in, the counter never changed, so the ladder quads don't match "contains x=272, ≤96 wide, >40 tall". The pause-menu hit was 0xD1EB9 / 0xA9F24 (menu path).
- **Ladder code path (static):**
  - Static element draw 0xE1830: the element bitmap goes through 0xE1590 → 0xE1320 → 0x79420 (caller 0xE14E1), then each multitexture overlay ([elem+0x58] count, [elem+0x5C] array, stride 0x1E0) goes through anchor 0xE07A0 → overlay draw 0xE0A30 → 0x79420 (caller 0xE12CE).
  - Anchor 0xE07A0 uses the render-camera bounds at 0x2FEBBC (viewport) and 0x2FEBC4 (window).
  - 0xE0A30 builds the vertices as anchor + round(rotate(local) × scale), and evaluates the map sources (player pitch via fpatan, etc.).
- **v21_DIAG:** the probe at 0x79420 keeps, per frame, the multitexture quad (caller 0xE12CE) with the largest min-x.
  - Green = 1000000 + minx×1000 + maxx; blue = 1000000 + miny×1000 + maxy, in virtual pixels clamped to 0..999.
  - Cleared every frame (DIAG_CLEAR). Normal FPS shows when no multitexture quad is drawn.
  - Harness checked all four cases.

## Round 21: Halo v22_DIAG (performance), Windows patcher v1
**Halo v22_DIAG = v21_DIAG + two performance changes** (both harness-checked):
- **Muzzle-flash lights, environment specular pass skipped.**
  - The diffuse light loop is 0x93C00 and the specular loop is 0x93DD0; the specular loop already skips lights whose tag has the "no specular" flag (bit 1).
  - Hook at 0x93E74 (spec_gate) also skips lights whose tag duration (+0xF4, in ticks) is above 0 and at most 8 ticks (≈0.27 s). Diffuse lighting is unchanged.
- **Particle size cap.**
  - The particle renderer is 0x59D80. Projected size = [0x2FED6C] / depth × radius × 2.
  - Hook at 0x5A30E (pclamp) shrinks a sprite so its diameter/depth ratio is at most 0.75 (about 3/4 of the screen height). It only affects sprites right in front of the camera.

**Windows patcher v1** (PowerShell WinForms, no install; data in games/*.json):
- Input is the retail XBE only, recognised by MD5. Already-patched builds are recognised and refused.
- Each option is a byte diff against retail. All combinations were checked against the real build pipeline (4 for TDEoD, 8 for TDWO), and the GUI checks the result's MD5 before saving.
- **TDEoD:**
  - HD = v37b base. HD + overlay is byte-identical to TDEoD_HD_v37b.
- **TDWO:**
  - HD = v8f base with the stock vblank wait.
  - The new pool routine at 0x10EC8 is called from the stub at 0x10AA1. It cuts 0x134000 on 64MB (low-memory config) and adds 8MB on 128MB+.
  - 60fps = 0x10651F.
  - HD + 60fps + overlay = v8f plus the pool routine.

## Round 22: Halo v23_DIAG — scope ladder window fix
- **v21/v22 probe result:** the rightmost multitexture quad is drawn from entering the level onward, with or without zoom.
  - Its coordinates are x 541–549, y 139–395 in the 640×480 HUD space, which is exactly where the right ladder belongs (1082–1098 at 720p).
  - On screen it appears at about 545 real pixels: the quad is drawn with the real 1280-wide window rect instead of v8's virtual 640×480 one.
- **Window rect:** set by 0x800E0 (copies 0x258 bytes into 0x2FC6C0). Callers: 0x5D2E0 (just before the v8 HUD wrapper), 0x5D3BC, 0x5D4C6, 0x5DCB6, thunk 0x62680, and 0xBC724. 0x79420 is stdcall(params, verts), ret 8.
- **v23_DIAG fix:**
  - The hook at 0x79420 (hud_quad) checks the caller. When it is in 0xD0000–0xE3000 (HUD/interface code) and the window rect is wider than 640, it sets v8's virtual rect (same formula as 0x10E52, screen bounds 0x1F8C5C) for that call only, then restores it.
  - Non-HUD callers and rects already virtual are untouched.
- **v23_DIAG diagnostics:**
  - hud_wrap at 0x10EB4 marks when code is inside v8's wrapper.
  - Green = 1000000 + 100000 (if inside the wrapper) + number of HUD quads fixed this frame.
  - Blue = first caller outside the HUD module.
- **Harness:** HUD caller with real rect → body sees 640×480 and the rect is restored; virtual rect and non-HUD callers are untouched; stack balanced; wrapper flag works. Also includes the v22 perf hooks, the 13.75MB texture cache and the HD constants.

## Round 23: Halo v24_DIAG — 14.25MB texture cache, videos back on
- 64MB texture cache 13.75 → 14.25MB (pages 0x390, pages−2 0x38E, high word 0xE4).
- Videos back on: 0x2CB1A restored to `0f84f9020000`.
- **intro.bik** (caller 0xD1EF9, flags 0xE6) uses flag 0x80: a 16MB steal from the texture cache and a 12MB Bink I/O buffer (0x1B71A0). That can never fit in a 14.25MB cache, and it is why v17 crashed in the intro.
  - On 64MB only, a new table entry (0xD1EFA → 0x0066; loop count at 0x10DD4 is now 12) makes the intro use the same 4MB mode as the attract videos and credits.
  - 128MB+ keeps the stock 16MB mode.
- **Expected:** about 0.35MB spare outside videos (v21 ≈ 0.85MB minus 0.5MB), before Bink's own system-RAM use during a video. Tight.
- Otherwise identical to v23_DIAG (HUD window fix, perf hooks, HD constants).

## Round 24: Halo v24 works (memory); v25 narrows the HUD fix to the ladder quads
- **v24 on hardware:**
  - Videos play, including the intro in 4MB mode; the game runs; 0.4MB RAM free.
  - Zoomed in, both ladders now line up, but the rest of the weapon/unit HUD is wrong: the shield bar is gone and the ammo icons moved onto the hint text.
- **v24 counter:**
  - Green 10000xx: 23–30 HUD quads per frame are drawn **outside** v8's wrapper, with the real rect.
  - Blue 0xE342C / 0xE3406: the weapon/unit HUD driver just above 0xE3000, outside v8's wrapper.
- **Conclusion:**
  - That HUD pass already lays its quads out in real pixels.
  - Only the multitexture overlays (0xE0A30 → 0x79420, caller 0xE12CE, i.e. the scope ladder) are laid out in 640×480 units: the right ladder's quad was at x 541–549.
- **v25 = v24 base** (14.25MB textures, videos on, intro in 4MB mode on 64MB) + HD constants + perf hooks + hud_quad, which now only fixes caller 0xE12CE when the rect is wider than 640. No diagnostics: the normal FPS/RAM overlay is back.
- **Harness:** multitexture + real rect → drawn with 640×480 and the rect restored; element bitmap + real rect → untouched; multitexture + virtual rect → untouched.

## Round 25: Halo v26 — per-ladder fix and chapter titles
**v25 photo** (scale fixed with the overlay box's right edge = 1248 px and the scope mask centre = 640):
- Scope view: real x 275–1005.
- Right ladder (forced 640×480): ≈ 1080, correct.
- Left ladder (also forced, since it is a multitexture quad too): ≈ 385, about 2 × its raw x ≈ 190.
- In v21 (no fix) the left ladder sat at about 186 and looked right. So the **left ladder's x is already in real pixels**, while the **right ladder's x is in 640 units** (raw 545 = 1090 / 2).
- **y is in 480 units for both:** v25's ×1.5 lined both up with the scope view.

**v26 hud_quad** (caller 0xE12CE with a real rect wider than 640):
- Top = 0 and bottom = v8's virtual height (480) in every case.
- Width: if all four vertex x ≥ 320.0 (right ladder), v8's virtual width (640); otherwise the real width is kept (left ladder).
- **Result:** left ladder x ≈ 186–194, right 1082–1098, both y 208–592: symmetric about 640, flanking the scope view.

**Chapter titles** ("Truth and Reconciliation" landed mid-screen instead of in the bottom-right letterbox bar):
- The cinematic pass (0x11A3A0) draws its letterbox bars in real px from 0x2FEBBC, which is fine.
- The title text goes through 0x5EAA0 (stdcall 3 args, eax = bounds) at 0x11A86A, with the title's 640×480 bounds (+0x28 in the title block, or default [[0x2E4594]+0x2DC]) but the real window rect.
- New title_text hook: when the rect is wider than 640, it sets v8's virtual rect for that one call and restores it afterwards.
- **Harness:** the renderer sees 640×480; args, eax and the return value pass through; the stack is balanced; the rect is restored; an already-virtual rect goes straight through.

**v26 = v24 base** (14.25MB textures, videos, intro in 4MB mode) + HD constants + perf hooks + HUDFIX2 + TITLEFIX, with the normal FPS/RAM overlay.

## Round 26: Halo v27 — ladders at native size next to the reticle
**v26 photo and user feedback:**
- The ladders should sit right by the scope reticle's black side bars, not out at the scope window's edges.
- The arrows should line up vertically with the reticle line.

**Why:**
- The weapon-HUD pass draws at native pixel size around the screen centre (the reticle bars are about ±182 px from centre at 720p).
- The ladders' 640×480 design positions are about ±225 from centre (R 541..549, L ≈ 91..99), with y 139..395.
- So the right placement is a translation, not a stretch: x' = x640 + (W/2 − 320), y' = y + (H/2 − 240), drawn 1:1.
- The left ladder arrives with its position doubled (raw left edge ≈ 186–194) but its width unchanged (about 8–10 px in the v26 photo), so it is shifted by −minx/2 instead of halved.

**v27 hud_quad** (caller 0xE12CE with a rect wider than 640):
- Copies the 4 vertices to its own buffer (the caller's buffer is untouched), applies the shift above, and draws with the real window rect.
- **Harness at 720p:** right ladder x 861–869, left ladder 413–421, y 259–515 (centre 387, near the reticle line).
- **Harness at 1080i:** right ladder 1181–1189, y 439–695.
- Inside v8's HUD pass (virtual rect) the hook is untouched; stack balanced.

Otherwise v27 = v26 (14.25MB textures, videos, intro in 4MB mode, HD constants, perf hooks, title fix).

## Round 27: v27 on hardware
- **Chapter titles:** confirmed working (bottom-right letterbox bar).
- **Ladders:** now next to the reticle's black bars, the correct x placement.
- **"Sitting low":** in the v27 close-ups (2× zoom, looking steeply down at the ground):
  - The arrow is about 56–65 native px below the crosshair line; the ladder centre is about 20–24 px below it.
  - In v26 (10×, looking down less steeply) the arrow was about 47 px below the line, on a ladder drawn ×1.5 taller.
  - Converted back to 640×480, the arrow lands at a different height in the two photos (about 283 vs 317). That fits an arrow that moves with the player's pitch (Halo's multitexture maps can be driven by player pitch).
- **Next:** check with the player looking level at the horizon before shifting anything. If the arrows still sit low when looking level, raise the ladders by that amount; the y offset is mt_ty in HUDFIX3.
- **v28** (user: still low when looking level): the ladders are raised 58 native px (`sub eax,240` → `sub eax,298` in the ty calculation; a 2-byte change from v27). At 720p, y is now 201–457; at 1080i, 381–637.
- **v28 on hardware:** too high. The target is equal ticks above and below the reticle's black bars, i.e. the ladder centre on the bar centre (the reticle line).
  - v27 (lift 0): ladder centre 20–24 px below the line.
  - v28 (lift 58): about 42 px above it.
- **v29:** lift 19 (`sub eax,259`). At 720p the ladders are at y 240–496 (centre 368); at 1080i, 420–676. A 1-byte change from v28.

## Round 28: v29 confirmed; Windows patcher v2 (Halo added, edit patched XBEs)
- **Halo v29:** confirmed on hardware (ladders centred on the reticle bars; titles correct).
- **Patcher data format 2** (scripts/build_patcher2.py):
  - Every option is a set of byte groups with original and new bytes. A group lists the options that need it; bytes shared by several options must have identical values (e.g. the grown section header).
  - Appended section bytes are compared against zeros, so options don't collide in the appended area.
  - Verified for every combination: build output, detection of each option from its unique bytes, and reversal back to the exact retail MD5. The Python mirror of the GUI logic checked all 144 transitions (any state → any state) for Halo, TDEoD and TDWO.
- **Halo patcher layout** (fixed, so options compose):
  - $$XSIMAGE is grown to 0x3B9C00 with flags 7 whenever any option is on.
  - HD code at 0x3B8400 (0x2CA bytes): the CreateDevice hook with HD constants and triple buffering with fallback, the ladder fix (HUDFIX5) and the title fix.
  - Perf code at 0x3B8800; overlay at 0x3B8900.
  - The HD option = retail → v24 base (v8 + 64MB table at 14.25MB texture cache + videos + intro 4MB mode + earlier HUD/D3D fixes) + that code.
  - The orange "double-buffer fallback" FPS colour is dropped, so the overlay is independent of HD.
  - The all-on build is not byte-identical to v29 (code relocated). Harness-checked: overlay, CreateDevice (constants 640/360, triple → double), ladders (L 413–421, R 861–869, y 240–496), titles, lights and particles.
- **GUI v2:**
  - Opens a retail XBE (defaults ticked) or a patcher-made XBE (detected patches ticked).
  - Unticking removes a patch; nothing ticked restores the original.
  - Shows "(will be added / removed)" next to each change, verifies the MD5 before writing, and backs up an overwritten file as .bak.
  - Older test builds are recognised by MD5 and the user is told to pick the original.

## Patcher v3: TDWO pool sizes
- **64MB:** the pool cut is now 0xF4000 (pool 26.05MB), 0.25MB more than v8f. The CreateDevice fallback at 0x10CF8 restores the same amount.
- **128MB+:** the pool routine marks the 128MB HD path. At the end of the stub (0x10B5B, after CR0 and interrupts are restored), MmAllocateContiguousMemoryEx is called with lowest address 64MB.
  - It tries 63.75MB first, then steps down 1MB at a time to 35MB. The first block that fits becomes the pool, and its size is written to [0x18EDB0].
  - The pool allocation at 0x10BD47 (`call 0x156920`) goes through `pool_get`, which returns the preallocated block when there is one.
  - If no block of at least 35MB fits in the upper 64MB, the game allocates its 35MB pool as before.
  - The lower 64MB is left for the frame buffers (allocated later at CreateDevice) and the game.
- Harness-tested: on 64MB nothing is preallocated; on 128MB it takes the largest block that fits, or falls back to 35MB.
- All 144 patcher state transitions were checked with a Python mirror of the GUI logic.

## Patcher v4
**Halo: 60 FPS split from HD.**
- The 60 fps interpolation module from the v8 base lives at 0x3B5000–0x3B6588 (code + data; BSS up to 0x3B8000). It is entered from 4 call sites:
  - 0xBCC52 → 0x3B5045;
  - 0xBD978 → 0x3B5027;
  - 0xFAB12 → 0x3B5000;
  - 0xFAB5E → 0x3B500D.
- 0xBD8CB `jg` → `jmp` in the main loop (0xBD480) makes the game render on every pass, not only after a 30 Hz tick. Without it, the stock loop is the 30 fps lock.
- There are no references between the module and the HD code (0x10CD0 stub, 0x3B8000+), in either direction.
- The HD option's base is v24 with those 5 sites restored and the module zeroed. v3 saves are byte-identical to v4's HD + 60 FPS combinations.
- Option order is HD, 60 FPS, performance tweaks, overlay. The only shared bytes are the section header (vsize/rsize/flags/image size, same values).

**Test Drive: XBE init flag 0x4 (limit to 64MB) cleared by the HD option** (0x5 → 0x1, like Halo).
- Both stubs already patch the kernel's contiguous-memory clamp (0x3FDF → 0x7FCF) on 128MB+.
- v3 files with HD ticked are listed as known older builds.

**Forza Motorsport** (retail MD5 1fcc446a313ebb89b4a6ec0f3b3d74df; v2k features without the diagnostics).
- The last section is grown to 0x632000 (flags 7):
  - HD code at 0x630000 (0x95A bytes);
  - 60 FPS at 0x630C00;
  - overlay at 0x630D00 (0x1060 bytes).
- HD:
  - renderer max width 0x62825 640 → 1280;
  - car texture budget 0x30B698 0x999998 → 0x4CCCCC (both restored at boot on 128MB+);
  - 16 hooks (mode picker, post-device, RT scale, resolve, push buffer, c66, video overlay, font matrix rows, resource heap, frame buffers, depth tiling);
  - XBE entry → fz_entry;
  - init flag 0x4 cleared.
- 60 FPS: fz_dt at 0x92D4F, swap interval [0x554944] 2 → 1, 0x30B871 NOPed (keep the measured time step), race start 0x22C004 mode 1 → 3.
- Overlay: present call at 0x1DB6EE → fz_present (yellow row = free system RAM now).
- The patched game sites are exactly those of the tested v2k build.

**Languages.** English is built into the script. `lang/<code>.json` = {code, name, strings}. Game files carry `text.<code>.memory` and `text.<code>.options.<id>.{label, info}`. All data files are ASCII (\u escapes), so Windows PowerShell 5.1 reads them whatever the system code page. The chosen language is saved in `language.txt` next to the script.

## Forza Motorsport, later version (XBE certificate version 0x46), patcher v4.1
- File: MD5 5f276ca6172774423c534f98d652b333, dated 2005-06-18 (the first version, cert version 1, is dated 2005-03-29). Same size and title. Every section is shifted; .text is 0x490 longer.
- `fz_port.py` maps the addresses:
  - code: a unique match of the surrounding bytes, with absolute image addresses and call/jmp displacements wildcarded;
  - data: find the first version's instructions that reference the variable, locate them in the new file, and read the operand. All votes agreed.
- Deltas:
  - game code is piecewise: −0x450, −0x130, −0x80, +0x490, +0x4A0, +0x51C, +0x580, +0x680, +0x6B0;
  - the D3D library and its device pointer: +0x580;
  - .data: +0x5A0 / +0x5E0.
- The new entry point read from the header (0x2693D1) matches the mapped original entry.
- Code goes to 0x631000/0x631C00/0x631D00 (end 0x633000), because the last section of this file ends at 0x630478.
- Checks:
  - all 1024 instructions of the HD / 60 FPS / overlay code are identical to the first version's after address mapping;
  - the patched game sites are exactly the mapped counterparts (25 regions, same lengths);
  - every hook site is the same instructions apart from relocated addresses.
- Ported, not yet tested on a console.

## Patcher v4.1.1: Forza loading turbo, 128MB+ memory reservations
**Loading turbo (both versions).**
- The spinning turbo on loading screens is not drawn with D3D. During loading screens the game presents no frames at all.
- 0x1E99B0 starts a CPU animation. The vertical-blank callback that the game registers (0x62780 → 0x1E9890 → 0x1E97A0 → 0x1E9380 / 0x1E94A0 / 0x1E95E0) locks the front buffer (0x1E9940: GetBackBuffer(-1), LockRect) and copies the frames straight into it at pixel ([0x5E035C], [0x5E0360]).
- The anchor point is given in 640x480 pixels (default 580, 50), and an alignment mode then subtracts all or half of the frame size. At HD it landed 1:1 near the top-left.
- `fz_tb` (0x1E9A3E, 10 bytes; later version 0x1EA05E) scales the anchor by W/640 and H/480 before the alignment switch. The copy uses the real locked pitch and has no 640/480 clipping, so nothing else changes.
- Found with probe builds: the sprite batch, the font, BeginPush users, every D3D draw entry point and the video overlay were all ruled out first.

**128MB+ memory (both versions).**
- At the entry point, on 128MB+, the HD option now reserves:
  - the frame-buffer block (0x21C0000 at 1080i, 0xE10000 at 720p) in the lower 64MB, falling back to the upper 64MB;
  - the resource heap (0x1F40000 + 16MB) above 64MB.
- Each block is given back right before the game asks for it (0x1D9507 frame buffers, 0x644F0 resource heap size).
- Meant to fix the "dirty disc" error seen at 1080i on a 128MB console (the later version, patched with v4.1), where the frame buffers could not be placed. Not yet confirmed on a 128MB console.
- On 64MB nothing is reserved: tested on hardware with a readout build.

**Build.**
- HD code is 0xB8E bytes and still fits below the 60 FPS code (0x630C00; later version 0x631C00).
- Hooks: the v4 list plus fz_spr (0x276E38, sprite ortho size; it never acts on the retail game) and fz_tb.
- The later version maps 3 more code sites (0x2689DA XGetVideoFlags, 0x276E38, 0x1E9A3E) and 2 data addresses (+0x5E0).
- The 60 FPS and overlay bytes are unchanged, so files saved by v4 / v4.1 without HD still open normally. Files saved with HD ticked are listed as known older builds.
- The patched game sites of HD + 60 FPS + overlay are exactly those of the hardware-tested v2zb build without its diagnostic readout (33 regions, both versions).

## Patcher v4.2: Forza 60 FPS timing
- The measured time step (mode 3, 0x1A650) is `rdtsc` ticks × 1/733,000,000 (double at 0x487898). On an overclocked or upgraded CPU the TSC runs faster, so every step came out too long: about 9% at 800 MHz and 1.9x at 1.4 GHz. (The stock game is not affected, because races use the fixed 1/30 s step.) The CPU-side measurement also jitters against what the screen shows, which looked like stutter around 30 FPS. The old 1/30 s cap also slowed the game whenever a frame took 3 vblanks.
- v4.1.2 times the steps from the display instead:
  - The game's vertical-blank callback (0x62780, registered at 0x6283E) gets a call-style hook (`fz_vbl`, 6 bytes, replaces `mov edx,[0x58DB68]`). It counts into `fz_vcnt`, which unlike [0x58DB68] is never reset (0xAF37A resets that one).
  - `fz_dt` (0x92D4F) takes d = vblanks since the previous race frame (at most 8).
  - avg += (d − avg)/8. E (real − game, in vblanks) += d.
  - step = avg + (E − avg)/16, clamped to [0.1, 3] vblanks. E −= step, then E is clamped to ±4 vblanks, so a hitch is not paid back with a burst.
  - dt = step × vblank length. The length is 1/59.94 s, or 1/50 s when KeTickCount (kernel export 156) shows at least 18.3 ms per vblank over a growing window from the first race frame. The default is 1/60 s for the first 0.5 s, and readings outside [12, 25] ms are ignored. Snapping to 50 / 59.94 Hz keeps a timer that is a few % off, for example on an overclocked console, from skewing the speed.
  - The step is clamped to [1/500, 0.0505] s (3 vblanks at 59.94 Hz).
  - The game's measured step is used only until the vblank counter runs.
- Harness `test_fz_dt3.py` (fake vblanks and KeTickCount):
  - steady 2 vblanks → 0.0334 s each frame;
  - 2/3 alternating → 0.0409 / 0.0425;
  - 1/2 → 0.0242 / 0.0258;
  - game / real time 0.9993–1.0001 without a hitch;
  - 50 Hz detected, and the period stays 1/59.94 s with a KeTickCount 9% fast or 8% slow;
  - a 12-vblank hitch is paid back over about 10 frames, capped;
  - registers, the FPU stack and esp are preserved.
- The 60 FPS code (0x225 bytes) is at 0x631D80 (later version 0x632D80), behind the overlay. The HD and overlay bytes are unchanged. Files saved with 60 FPS ticked by v4 – v4.1.1 are listed as older builds. The later version maps 0x62780 → 0x62330 and [0x58DB68] → [0x58E148].

## Patcher v4.2: Halo NTSC original release and revision 1
- Three NTSC releases, all dated 2001-10-12, same size (2,535,424 bytes):
  - original: MD5 e7b18148a665a13c6ed710f710e5c44b, certificate version 1;
  - revision 1: MD5 5bcda9f44b0d67e8d60f133b6b0b973a, certificate version 8;
  - revision 2: MD5 7f6cc2900594c9e46c927d2d304b43da, certificate version 9. This is the one supported since v2 (`halo.json`).
- They differ only in the XBE header: the signature (0x4–0x103), the certificate timestamp (0x17C), the certificate version (0x224) and a 256-byte key block (0x248–0x347). Every other byte, the code included, is identical.
- No patch run touches those bytes, and every run's original bytes match all three files. So `make_halo_revs.py` writes `halo_orig.json` and `halo_rev1.json` with `halo.json`'s runs and their own MD5 and combinations.
- Each combination is cross-checked against the revision 2 build with that release's header bytes copied in.
- Revision 2 keeps the id `halo`, so files saved by earlier versions and its known older builds still match.
- The mirror test (`test_gui_mirror.py`) recognises all 16 states of each release as the right release, and every transition gives the expected MD5.

## Patcher v5.0: RalliSport Challenge 2
- XBE MD5 c2fb6e94e29af83252e1742ea9bbb973 (2004-04-02, title 4D530039, XDK 5849). Two options: HD (code at 0x5BF000) and the overlay (0x5C1000); the last section grows to 0x5C3000. They share only the section header bytes.
- **Frame buffers.** The renderer (init 0x117AA0, object 0x488350) allocates its colour, depth, second colour and aux targets as one block from the game heap and hands them to D3D as BufferSurfaces. `rs_fbsz` (0x117DE7) redoes the sizes: 720p / 1080i with no multisampling, pp flags progressive or interlaced + widescreen. D3D's render-target scale (0x364D5B: 2.0/1.5 at 720p, 3.0/2.25 at 1080i) maps the game's 640x480 layout onto them.
- **Memory auto-detect** (`rs_entry`, XBE entry, as Forza / Conker): on 128MB+ the kernel's contiguous-memory clamp is lifted (0x3FDF → 0x7FCF, cold reboot on exit) and the 64MB-limit flag is cleared.
  - 64MB: 720p, colour buffers R5G6B5 (game format code 8, pp LIN_R5G6B5, colour tiles pitch 0xA00), dithering on every frame (NV097_SET_DITHER_ENABLE through 0x364320; the game never sets it), double buffering, stock 1MB push buffer. Depth stays D24S8: the game uses stencil (terrain shadows). Big tracks read whole resource files into physical memory while they load; at 32-bit the kernel ran out ("Heap 0 is out of memory", car skin low.res, 438272 bytes, 0 free pages). Lowest free on Cooper Hill at 16-bit: about 2MB.
  - 128MB+: 32-bit, triple buffering (third buffer at the end of the block, wrapper copied from the second one's (+0x298), pp.BufferSurfaces[2]; GPU tile region 2; `rs_ucb` teaches updateCurrentBuffers 0x117840 the third buffer, which otherwise ends in "Unknown render target set"), 2MB push buffer, 1080i when enabled (no colour/depth tiles at 1920 wide: 7680 bytes is not a tile pitch). Fallbacks: double buffering, then 720p, then 480p.
- **2D at HD.** The game writes its own viewport constants and scales 2D by the multisample factor (renderer+0x20/+0x24): `rs_ss` (0x117384) uses the render-target scale instead. The minimap composite (0x24FF90/0x24FFAA) reads 1.0 and the name tags (0x27F4FD–0x27F527) read `rs_lvp` (the viewport in 640x480 units).
- **Terrain shadows.** The shadow pass (0x29CB89) draws into the 640x512 aux target with the main depth/stencil buffer; at HD it gets its own screen-sized buffer (`rs_shrt`, readers `rs_p1`–`rs_p5`) in races, allocated after 30 frames of the pass when its size + 2MB is free, released after 8 frames without it, and given back on a failed heap request (`rs_amin` / `rs_shdrop`, needed when leaving a race: Menu.res is 25MB in one piece).
- **Game speed.** The game times frames with rdtsc × 1/733e6 (0x3B88B8), QueryPerformanceFrequency 733,333,333 (0x825C7) and a 733 MHz stopwatch (0x15EE4). `rs_tsccal` measures the TSC against KeTickCount and rewrites the three constants every 0.5 s.
- The per-frame work (`rs_tsccal`, shadow-buffer release, dithering) hooks the game's only call to Swap (0x1185C5); the overlay hooks Swap's entry (0x36D720).
- Harness `test_rs_v1p.py … rel`: modes, video-flag decisions, the fallback ladder, third buffer / tiles / push buffer, the entry point on a fake kernel, updateCurrentBuffers, the per-frame hook: ALL OK.

## Patcher v5.0: Forza later version taken out
- `forza46.json` (XBE 0x46) is removed until its 1080i "dirty disc" error on 128MB consoles is understood (a file missing from the disc index at 1080i, see the readout rounds). The first version's data is regenerated byte-identical to v4.2.

## Patcher v5.1: Conker: Live and Reloaded
- XBE MD5 bef7653560b9638667ea8f72ed63bfd4 (XDK 5849, LTCG). Four options, each in its own block of the grown last section (.XTLID, grown to 0x8B9000, flags 7): HD 0x892000, 60 FPS 0x8B6000, CPU speed fix 0x8B6200, overlay 0x8B6C00. They share only the section header bytes.
- **Method (as Forza): D3D's render-target scale.** The game keeps its 640x480 layout, viewports and screen-sized effect targets; `cn_scale` (0x5383CB) gives the back / front buffer 2.0 / 1.5 so D3D maps the layout onto 1280x720. CreateDevice (`cn_cdev2`, 0x3FB415) asks for 1280x720 progressive widescreen and falls back to the game's 480p settings if 720p fails; Reset (`cn_reset`, 0x2A79BA) keeps the HD pp. 720p only (XGetVideoFlags 720p bit); no 1080i.
- **Draws that bypass the viewport.** Conker builds its vertex programs at run time; screen-space ones write `oPos = v0` and never read c-38, so D3D's scale does not reach them (`cn_vsraw` detects them from the microcode). Their positions are multiplied by the current render-target scale:
  - DrawVerticesUP 0x53A600 (`cn_up`): the 2D library 0x356AA0–0x359E00, the sprite / text batch 0x37C7C0, the fade quad, the effect sprites 0x15D5A2, and any screen-space caller whose vertices lie inside 704x544 (copied to a 128KB buffer; some callers redraw from a persistent array);
  - the XMV movie quad (`cn_vid3`, 0x252C7F), the inline full-screen quad 0x1F68AC (640.0 / 480.0 loads → `cn_fw` / `cn_fh`), the transition / loading copy quad (`cn_trq` 0x2ACEEE, texture extents from the texture size) and the loading progress bar (`cn_pbar` 0x2AD6E6);
  - the per-camera screen effects 0xFBA60–0xFD720 (camera-cut blink bars, fades, iris wipe): every vertex goes through the writer 0xA7660 (`cn_fxv`), plus a 16-vertex frame written inline at 0xFD2D7 (`cn_fx16` at its closing BEGIN_END 0xFD708);
  - the depth-of-field composite (`cn_dofw` / `cn_dofh` 0x4039B9 / 0x403A4F) and its blur texture at half size (`cn_dofsc` 0x403065); a stale scale on the loading screens is refreshed at 0x3FB4C3 (`cn_spl`).
- **Front-buffer alias.** The game's front-buffer texture (0x3EAE50) gets the 16-bit format / pitch when the buffers are 16-bit (`cn_fba` 0x3EAEF7). It re-reads the surface's Data on every call, so it also follows the buffer rotation of triple buffering.
- **Memory** (`cn_entry`, XBE entry, as Forza): on 128MB+ the kernel's contiguous-memory clamp is lifted (0x3FDF → 0x7FCF, cold reboot on exit) and the 64MB-limit flag is cleared.
  - D3D takes its frame buffers and push buffer from the game's main heap (the game's XMemAlloc 0x2AF430 sends D3D's physical allocations to the heap object [0x84A188]), so the HD buffers are paid for in the heap.
  - 64MB at 720p: R5G6B5 colour (D24S8 depth kept: the game uses stencil), dithering (NV097 method 0x310 once per frame, from the game's 7 Swap calls: `cn_swapw`), double buffering (the stock count), D3D push buffer 768KB → 1MB (`cn_pbsz` 0x3FB3F4), main heap 0x2070000 + 3MB. An 8MB block is held from entry until CreateDevice (`cn_fbres`); if the heap does not fit next to it, it is given back and the heap allocation retried.
  - 128MB+: 32-bit, main heap +24MB (anywhere in RAM; it holds the frame buffers and the screen-sized effect buffers), 4MB push buffer, triple buffering. D3D allocates max(BackBufferCount, 1) + 1 colour buffers (0x53F345 → [dev+0x1A10]); the game asks for 1, i.e. double buffering, so `cn_tbset` asks for 2 at CreateDevice (720p, and 480p when 720p is not enabled), and `cn_reset` keeps it through every Reset. If the triple-buffered device fails, it retries double-buffered, then 480p.
  - Upper-64MB textures are locked through a cached view and XMV frames written back (`cn_wc` 0x53FF9C, `cn_gnf` 0x4E2801).
- **60 FPS** (option): `cn_ival` (0x2A78D5) turns presentation intervals 2 / 3 into 1, and 0x2A7CE9 (je) is NOPed so the frame step is always vblanks / refresh rate, never rdtsc at 733 MHz.
- **CPU speed fix** (option): 71 places convert TSC deltas with ×3 / 2200 (733 MHz). `cn_cpufix` (from the boot call 0x2A6833 → 0x2A6D90) measures the CPU clock once against the 3.375 MHz ACPI timer (KeQueryPerformanceCounter / Frequency, 100 ms) and rewrites the 2200 divisors; XAPI QueryPerformanceFrequency (0x42E14C, a constant 733,333,333 in XDK 5849) returns the measured rate.
- Harness: `test_cn_p51.py` (option blocks against their sources, hook sites, CreateDevice / Reset / push buffer / main heap size on 64MB and 128MB including both fallbacks, the Swap wrapper); the HD code is the source tested in `test_cn_v3*.py` / `test_cn_p5n.py`. The GUI mirror checks all 16 states and 256 transitions.

## Patcher v5.1: CPU speed fix for the Test Drive games
- Both games time themselves with the stock 733 MHz clock and ran about 1.9x too fast at 1.4 GHz. The new `cpu` option (ticked by default) measures the CPU clock once at startup (100 ms against the ACPI timer, accepted between 300 MHz and 3.5 GHz, else 733 MHz).
  - Eve of Destruction: XAPI QueryPerformanceFrequency (0x17043F) returns the measured rate.
  - Off-Road Wide Open: the game's two float conversion factors (0x17A364 = 1/rate, 0x17A368 = 1000/rate) are written on the first timer read (0x124344).
- The code sits after the overlay in the same grown section (TDEoD 0x2EB800, TDWO 0x54C800), so the overlay and the CPU fix share only the section header bytes. Files saved by v4.2 are recognised by their state (the old-builds list is the one v4.2 shipped).

## Patcher v5.1: RalliSport Challenge 2 CPU speed fix as its own option
- In v5.0 the HD option recalibrated the game's three 733 MHz constants every 0.5 s (`rs_tsccal` from the Swap-call hook). Like the other games, this is now the separate `cpu` option (ticked by default), and HD no longer contains it.
- `rs_cpuinit` (block 0x5C2800, after the overlay; the section still grows to 0x5C3000, so the three options share only the section header) is called where the main thread calls `main()` (0x702FD → 0x2AD390). It measures the TSC once against the ACPI timer (`cs_cal`, as the Test Drive games and Conker), then writes 1/rate to 0x3B88B8 (seconds per tick: the frame step and 8 other users), the rate to 0x825C7 (XAPI QueryPerformanceFrequency's immediate) and the MHz to 0x15EE4 (the stopwatch's `push 733`). At a measured 733 MHz the game's own constants stay.
- Harness `test_rs_cpu.py` (hook, 1.4 GHz / 800 MHz rewritten, 733.33 / 733.0 MHz untouched, registers and stack at `main()`); `test_rs_v1p.py … rel` for the HD option without it.
- CPU-speed check of the other games: Halo's QPC / QPF go to the kernel (ACPI timer), and its game code has no rdtsc; Forza's race step does not use the TSC (only about 19 UI / network timeouts, and its 60 FPS option times steps from vblanks). Neither needs the option.

## Patcher v6.0: 4x4 EVO 2
- XBE MD5 2e5ea975896dbf4039f4124e9e56bc6c (title 54540001, XAPI 3911, D3D8 3925). Two options in the grown last section ($$XTIMAGE, to 0x667000, flags 7): HD 0x665000, overlay 0x666000. They share only the section header bytes.
- **Method: D3D's supersample scale.** The game keeps 640x480; CreateDevice (`ev_cdev`, calls 0x83D42 / 0x83D6C) asks for 1280x720 and the back buffer gets scale 2.0 x 1.5 (`ev_scale` 0x123CF9), with the viewport held at 640x480 on the back buffer (`ev_vp` 0x12474D). 720p only (`EV_MAX720`): at 1080i a 64MB console runs out of memory and the frame rate is already below 60 at 720p.
- **Memory.** The game's malloc takes nearly all of 64MB (about 4MB free at stock, 0.6-0.8MB at 720p R5G6B5). 64MB: R5G6B5 + D24S8, dithering (NV097 0x310 each frame from `ev_present`), double buffering. More than 64MB (MmQueryStatistics): X8R8G8B8, BackBufferCount 2 (triple; retry with 1), push buffer 2MB / kick-off 128KB ([0x1341A4] / [0x1341A0]). The XBE's 64MB-limit flag is cleared; D3D's surface headers mask addresses with 0x03FFFFFF, so frame buffers stay below 64MB and no kernel patch is used.
- **Software screens** (intro, loading): the game locks the back buffer and writes 640x480x32 through a row table. The lock / unlock / present callbacks (pointers at 0xDF79B+6, 0xDF7A5+6, 0xDF769+6) go to `ev_lock` / `ev_unlock` / `ev_present`: a 640x480x32 buffer from MmAllocateContiguousMemory, stretched to 1280x720 (fast 2x / 1.5x path, R5G6B5 or 32-bit), freed after 30 idle presents or at once when under 4MB is free.
- **Real 16:9.** The camera build (0x5EBCE and its twin 0x5EFF4) uses the zoom [0x43E270] as the horizontal scale; at HD on the back buffer it is zoom x 0.75 (`ev_zoomA` / `ev_zoomB`, `ev_zoom` at 0x5EC11 / 0x5F02B), so the view is hor+ and culling follows. Cameras on textures are left alone.
- **2D.** All 2D goes through one 4-instruction vertex shader (0x1B4F58, `mov oPos, v0`), which D3D's scale does not reach. It is replaced (CreateVertexShader push 0x835FE) by an 11-instruction one with constants c90-c93: uniform scale 1.5, centred (+160), with the outer 8 units pinned to the screen edges so full-screen quads still cover 16:9.
- **Race HUD to the edges.** The four calls of the race function 0x3EDA0 are wrapped (`ev_racewrap`, flag `ev_race`). While it runs, the 2D draw callback (0x82680, pointer at 0xDF881+6 -> `ev_tldraw`) measures each draw's x range: wholly left of 300 -> drawn from the left edge, wholly right of 340 -> from the right edge (c91-c93 reloaded), anything else centred.
- **Per-frame hook.** The stand-alone test builds ran the dither method from the overlay's Present-call hook (0x7FACE); in the patcher it runs from `ev_present`, so the overlay alone owns that call.
- No CPU speed fix option: the game's timer is the kernel's performance counter (ACPI timer); there is no rdtsc in the game code.
- Harness `test_ev_v2.py ... wide hud anchor patcher`: detection, CreateDevice formats on 64MB / 128MB with fallbacks, lock / unlock / present and the stretch, dithering, zoom, shader constants, anchoring: ALL OK. The GUI mirror checks every state and transition.

## Patcher v6.1: two more Forza XBEs
- **`forza_disc`**: MD5 f20e294c5da2619f55e93c6080f2a3b7, the untouched disc XBE of the first version (cert version 1, same timestamp). The file accepted so far (1fcc446a…) is this one with 7 bytes changed: certificate allowed media 0x00000202 -> 0x400001FF and `test al,1 / jnz` at file offset 0x434746 NOPed. No patch touches those bytes, so every option combination differs from the `forza` one in exactly those 7 bytes. Tested at 720p on a 64MB console (HD + 60 FPS, with and without the overlay).
- **`forza46`** (MD5 5f276ca6…, cert version 0x46) is back, built by the same address remap as in v4.2. One change: on 128MB+ the boot code writes renderer max width 0x500 instead of 0x780 (`max720` in the variant config; 2 bytes of the HD block), so the game's mode table never picks 1080i, where this version stops with a "dirty disc" error. v4.2's files of this version are listed as older builds. Tested at 720p on a 64MB console with the v4.2 bytes (the 2 changed bytes only run on 128MB+).

## Patcher v6.2: narrower overlay box, 4x4 EVO 2 1080i on 128MB+, Forza 0x46 1080i back
- **Overlay box** (all games): the background rectangle is 3 digit slots wide instead of 5 (left = right edge - 3 x advance - margin), and `bg_left` moves it further left when any row's rectangles start before that (a fourth digit, e.g. 101.1). The FPS row's rectangle buffer is 48 entries instead of 64 so the overlay still fits Forza's block. Every option combination with the overlay changes; the v6.1 files are listed as older builds in every game file.
- **4x4 EVO 2**: `EV_1080` instead of `EV_MAX720`. More than 64MB and 1080i enabled: 1920x1080 interlaced, scale 3.0 x 2.25, X8R8G8B8, BackBufferCount 2, 2MB push buffer; a failed CreateDevice retries double-buffered, then 720p. The software-screen stretch has a 1080-line path (3x across, 9 rows per 4 source rows). 64MB is unchanged. D3D's buffers and textures all sit below 64MB in this game, so triple-buffered 1080i (about 33MB) leaves little room there: untested on hardware, and a stand-alone 1080i test build (double-buffered) did not boot for the tester, cause not yet known.
- **Forza 0x46**: the 720p cap of v6.1 is removed; HD bytes are again those of v4.2 (HD and HD + 60 FPS files are byte-identical to v4.2's).

## Patcher v6.3: CPU speed fix measured through the game's own clock
- **Report.** Test Drive: Off-Road Wide Open with the CPU fix on a Cerbios console overclocked to 785 MHz: about 3x game speed at 30 FPS; normal with the fix off. Diagnostic builds (yellow row = a value from the fix): the measured rate was right (785), and the game's frame time ([0x18D5D0]) was not constant but rose about 51 ms every second, wrapped after a 32-bit overflow and rose again; the step clamp (0.1 s) gave the 3x.
- **Cause.** The frame step (0x124340) is clock(now) - clock(last frame). v5.1 replaced the first read (call 0x124580 at 0x124344) with a routine that ended in its own rdtsc; the second read (0x124371) stayed the game's. On that console the game's reads return a rescaled clock (Cerbios's support for upgraded / overclocked CPUs; about 745 MHz against the raw 785), an rdtsc in our added section does not, so the difference of the two grew with time. Two wrong explanations were tried first (one constant of 900 corrected; the game needing the stock 0.045% bias): both builds behaved the same.
- **Fix: the game's own reader everywhere** (`CS_READER` in `CS_CAL`). The 100 ms calibration against the kernel's performance counter reads the clock through game code (low 32 bits, loop-count give-up), so the rate is that of the clock the game gets, rescaled or not. Stock console: 733.33 -> nothing written. Raw faster CPU: its rate. Rescaled clock: the small remainder is corrected.
  - Off-Road Wide Open: reader 0x124580; `cs_wo` ends in `jmp 0x124580`. The three factors exist once per source file: 1/733e6 (0x30BB8082, 225x), 1000/733e6 (0x35B71B7F, 450x), 1e6/733e6 (0x3AB2D0DA, 225x); .rdata (0x173120, 0x14D24 bytes) is scanned and all 900 rewritten (the patterns occur nowhere else). Within 0.5% of 733,333,333 nothing is written.
  - Eve of Destruction (0x17042E), RalliSport Challenge 2 (0x825AC), Conker (0x42E13B): reader `cs_rdq` calls the game's XAPI QueryPerformanceCounter.
- **Audit.** RalliSport Challenge 2: 0x3B8908 (float 1000/733e6; 0x236232, 0x237407) and 0x3B88C0 (double 733e6; 0x2BC84A) were not covered; `rs_cpuinit` writes five values now. Conker: the 71 `push 2200` sites are all there are. Eve of Destruction: everything, its raw reader 0x2C460 included, derives from QueryPerformanceFrequency.
- **Stock snap.** `cs_cal` returns exactly 733,333,333 when the measured rate is within 0.5% of it; every game's fix then writes nothing (TDEoD returns the stock frequency, Conker's divisor stays 2200, RSC2's rounded MHz stays 733, TDWO skips the scan). Confirmed reading on the 785 MHz Cerbios console: the game's clock measures 733.
- **Rule for every future game's CPU fix.** (1) Never execute rdtsc in added code: read the clock only through the game's own code (its reader function or its XAPI QueryPerformanceCounter), for the calibration and for anything that replaces a game read. (2) Calibrate that clock against the kernel's performance counter and snap to stock within 0.5%. (3) At stock, write nothing. A BIOS that already rescales the game's clock (Cerbios does; others may) is then left alone, and a faster CPU without such a BIOS is corrected. (4) Scan the whole original XBE for every form of the 733 MHz clock (integer, float and double; seconds, ms, us; ticks per second) and for every rdtsc, and correct all of them together.
- Tests: `test_cs.py` (calibration through a reader that runs at half the real rate gives the reader's rate, for both the QueryPerformanceCounter stub and 0x124580; `cs_wo` returns the reader's value; 900-constant scan bounds; 736 MHz writes nothing), `test_rs_cpu.py`, `test_cn_p51.py`: ALL OK. On hardware: Off-Road Wide Open confirmed normal on the 785 MHz Cerbios console (test build D); the other three not yet.

## Patcher v7.0: OutRun 2006: Coast 2 Coast
- XBE MD5 e97913b618884f5b26a73a005e72320e (title 53450088, XDK 5849, D3D8 5849 not LTCG: the same D3D code as Forza). Three options, one block each in the grown last section (.XTLID, to 0x666000, flags 7): HD 0x663000, overlay 0x664000, CPU fix 0x665C00. They share only the section header bytes; the entry point stays the game's.
- **Method: D3D's render-target scale** (as Forza / Conker). The game keeps 640x480. `ou_cdev` (the one CreateDevice call, 0x1AC37; the game never calls Reset and never reads its presentation parameters 0x3FAF50 again) asks for 1280x720 or 1920x1080; `ou_scale` (0x1A8BCF in the scale function 0x1A89C0) gives the HD back buffer the scale HD / 640x480 over the whole surface, so viewports, pretransformed quads, scissors and clears all land on it. The two camera functions ask XGetVideoFlags for the widescreen bit (calls 0x10D5D0 / 0x10E8EB -> `ou_vflags`): at HD they get 16:9 (the game's own aspect constants 0x2A0CD4 / 0x2A0CC4).
- **The game's memory is two fixed heaps**, made on first use before main(): A = 11.3MB (0xB4CCCD) of virtual memory (0x8ACE0, pointer [0x5AE7FC]) for general allocations, B = 42.88MB (0x2AE147A) of contiguous memory (0x8AD40, XPhysicalAlloc(size, -1, 0x80, 0x404), pointer [0x5AE800]). The game replaces XMemAlloc / XMemFree (0x20D80 / 0x20EB0): every XTL allocation above 1KB (allocator ids 0x80-0xBE except XACT) comes from heap B, so D3D's frame buffers and push buffer, textures, sound and movie buffers are all in B and free system memory stays at about 1.4MB whatever the mode. Measured in a race at stock: B lowest free 1.1MB of 3.2MB spare, A lowest free 1.9MB.
  - First 720p build (the game's 32-bit triple-buffered setup, +9.2MB): crash after the first logo with "1.4MB free" on the counter: heap B was full, not system memory.
  - R5G6B5 frame buffers: runs, but the scenery is white (the game needs destination alpha). So 32-bit only.
- **64MB** (`OU_LEAN`, hooks 0x8AD04 / 0x8AD25 / 0x8AD67 / 0x8AD88 / 0x1AC21; decided once in `ou_meminit` when an HD mode will be used): heap A -1.0MB, heap B +1.9MB (the 0.9MB difference comes out of the unused system memory; if the larger block cannot be had, the game's size), push buffer 1.5MB instead of 2.5MB, A8R8G8B8 + D24S8 with one back buffer instead of two. With double buffering and vsync a late frame waits a whole refresh (60 -> 30), so the presentation interval is ONE_OR_IMMEDIATE (0x80000001) when the device is double-buffered: a late frame is shown at once and can tear. Hardware-tested at 720p on a 64MB console (Cerbios): 60 FPS in most scenes.
- **More than 64MB.** D3D 5849 addresses 128MB itself (DMA limit 0x7FFAFFF), but retail kernels hand out contiguous memory below 64MB only (`mov reg, 0x3FDF` in MmAllocateContiguousMemoryEx), and with that limit lifted for the whole run heap B itself would move above 64MB. So only the frame buffers go up, and the kernel is changed only while that is needed:
  - `ou_uptest` (from `ou_detect`, when MmQueryStatistics reports more than 0x4000 pages): finds the constant, writes 0x7FCF (CR0.WP off, interrupts off for the write), takes and frees one page above 64MB, writes 0x3FDF back. `ou_big` = 1 only if that page could be had; a kernel without the constant is just tried. A console where it fails is treated as 64MB (lean pools, double buffering).
  - `ou_cdev` lifts the limit again around the HD CreateDevice calls and sets `ou_cdnow`; D3D's three frame-buffer allocations in its swap-chain setup 0x1B13F0 (colour block 0x1B16B3, multisample block 0x1B17B1, depth 0x1B1871; each a call of the game's XMemAlloc) go to `ou_fballoc`, which then calls XMemAllocDefault (0x44C1A -> XPhysicalAlloc: top down, above 64MB). The game's XMemFree already returns blocks outside heap B to the system. Afterwards the limit is 0x3FDF again: the kernel is unpatched while the game runs and after it exits, so no cold-reboot patch is needed.
  - Heap B keeps its size and place (on such a console it is asked for below 64MB explicitly: highest address 0x03FDFFFF), heap A and the push buffer are the game's, the device is the game's own (BackBufferCount 2, interval 1). 1080i when the dashboard allows it, else 720p. Ladder: triple -> double (ONE_OR_IMMEDIATE) -> next mode down -> the game's 480 call from heap B. If the system cannot give a block, D3D returns E_OUTOFMEMORY and the ladder steps.
  - `ou_wc` (0x1B2788): a lock with D3DLOCK_TILED (0x40; XMV, and the game's dirty-disc screen 0x35CC0, whose XFONT text is drawn straight into the back buffer) returns 0xF0000000 | address, a window that covers the lower 64MB only; above 64MB the plain address is returned.
  - Not tested on a 128MB console (harness and design only).
- **Overlay**: rows FPS, lowest free system RAM, lowest free space of heap B (yellow) and of heap A (white) (`ou_heapwalk`: free blocks of the heap's block list, bounded). It alone owns the frame's Swap call (0x1A952).
- **Game speed.** The main loop (0x20A60) runs as many 1/60 s steps per frame as have passed (0x20880, from XAPI QueryPerformanceCounter 0x44A1D = rdtsc and QueryPerformanceFrequency 0x44A2E = constant 733,333,333), so the speed does not depend on the frame rate but does depend on the CPU clock. **CPU speed fix** by the v6.3 rule: QueryPerformanceFrequency (jmp at 0x44A2E -> `cs_qpf`) returns the rate of the game's own QueryPerformanceCounter, measured once for 100 ms against the kernel's counter and snapped to 733,333,333 within 0.5% (stock consoles and BIOSes that rescale the game's clock: the stock value). Whole-XBE scan: the only 733 MHz constant is that one; the other rdtsc (0x1B2D40, D3D's vblank period measurement) compares cycle counts with each other and needs nothing.
- Tests: `test_ou_v2.py` on all 7 option combinations (blocks equal their source, hooks, everything else untouched; CreateDevice ladder for 64MB / 128MB / 128MB without usable upper memory / a kernel without the limit, with the limit value and `ou_cdnow` during and after each call; heap sizes and the below-64MB request; frame-buffer allocations; tiled lock; scale; cameras; heap walk; QueryPerformanceFrequency on a counter at half rate): ALL OK. `test_gui_mirror.py`: 1680 transitions.

## Patcher v7.1: 4x4 EVO 2, the XBE as it is on the disc
- A tester's XBE (MD5 98332fb86ce01370b242607322168672) was refused. It differs from the file the patcher knew (2e5ea975896dbf4039f4124e9e56bc6c) in 10 bytes; header, certificate and time stamps are the same.
- **Which one is the original: the section digests.** Every XBE section header carries the SHA-1 of the section (over the 4-byte raw size followed by the raw data), and the header holding them is signed. The tester's file matches in all 23 sections. The known file fails in `.text` and `.rdata`: it is a copy that was hex-edited before the patch work started on it. (The same check on the other supported files: all match, except the first Forza file, whose XONLINE section is the already known disc-check change.)
- **The 10 bytes** are two search-and-replace edits; the edited copy has no 4/3 float and no 88.0 float left anywhere:
  - 4/3 -> 16/9 at 0xF973E (`mov [camera+0x14], imm`: the zoom of camera types 5, 10, 11 and 12; other types use 1.0, type 16 uses 8/3. [camera+0x14] goes to the zoom [0x43E270] through 0x5EA20, and the zoom is the projection's horizontal scale, with the vertical one = zoom x viewport width / height) and at 0x1A40C0 (a threshold in 0xE6D90 that picks FogS.raw or FogR.raw). So the edit does not widen anything: those camera types are zoomed in by 4/3, and a fog table choice moves.
  - 88.0 -> 1.0 at 0x19A114 (0x84D70: a wheel effect scaled by speed, clamped to and divided by this value) and 0x19A144 (0x84960: a threshold for spawning one).
- **The patch does not depend on them.** No patch site touches these bytes, and the 16:9 view comes from the patch's own hooks (`ev_zoom`: horizontal scale x 0.75 at HD), relative to whatever zoom the camera has. `evo2_build(hd, ovl, retail)` builds from either file: every expected-bytes check passes on the disc XBE, the option groups are byte-identical between the two games, and each of the four outputs differs from its counterpart in exactly the 10 bytes. `test_ev_v2.py ... orig=` passes on the disc build.
- Patcher: `evo2_disc` = "4x4 EVO 2" (the disc XBE); `evo2` keeps the edited copy with unchanged outputs, renamed "4x4 EVO 2 (copy with a 16:9 hex edit)" with a note in its text. The GUI tells patched files of the two apart by putting the patched bytes back and comparing the MD5. On the disc XBE the patched game keeps its own zoom, fog and wheel effects, so those four camera types show more than on the edited copy. Not yet run on a console.
- For new games: check the section digests of the XBE first.
