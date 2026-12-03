# BBC Micro hardware facts, measured

*Part of the beeb-port-kit by Kieran Connell (KC), MIT licence. For an experienced 6502
programmer starting a BBC game port.*

This is a reference of facts about the BBC Micro's hardware, the MOS, DFS, the beebasm
assembler and the emulators, collected during two C64-to-BBC ports: **Paradroid** on a BBC Model B
([paradroid-beeb](https://github.com/kieranhj/paradroid-beeb)) and **Edge Grinder** on a BBC
Master 128 ([edge-beeb](https://github.com/kieranhj/edge-beeb)). Every entry states the fact,
then how and when it was established, then links the file in the port where the measurement is
written up. Nothing here comes from recall or from a manual alone; where a port recorded something
as inferred, emulator-only, or untested on real hardware, the entry says so. The two ports use
jsbeeb (through an MCP that can set breakpoints, read memory and registers, and count cycles) as
the primary instrument, with b-em and b2 as cross-checks and a real Master 128 where noted. Dates
are the ports' own; a fact whose write-up carries no date is marked with the layer it came from.

A few entries carry a third source: **1942** (BBC Master 128, September 2026), the first port built
*with* this kit rather than distilled into it. Its repository is private (the game was released
on 2026-10-23), so those entries name the layer
and the measurement rather than a link, and they say when the kit re-ran the check itself.

A fourth source is **Stryker's Run** ([strykers-run](https://github.com/kieranhj/strykers-run),
BBC Master 128 and a Model B with sideways RAM, October 2026): not a port but a 1986 BBC game
rebuilt byte for byte from a disassembly and then made to run faster, so its facts are about the
MOS and the Master under a game that was written for them. Its measurements are on jsbeeb 2.5.0
(2026-10-16 to 10-18) and 2.10.x (from 2026-10-21), Master 128, MOS 3.20, Acorn 1770 DFS, unless
the entry says otherwise.

A fifth source is two **Amstrad CPC demos** by Vanity, ported in November 2026: **Isometrikum**
(Model B + 32K sideways RAM and the Master, stock and VideoNuLA colour sets; then crunched to a
7,582-byte executable) and **Square Roots** (the same, built overnight from the first). Their
repositories are private (the originals are not ours to redistribute), so entries cite their paths
(`isometrikum/docs/layer-3-display.md`). Their measurements are on jsbeeb 2.10.2 through
jsbeeb-mcp 4.3.0, models `B-DFS1.2` and `Master`. Both went out as Bitshifters WIPs (Isometrikum
2026-11-07, Square Roots 2026-11-08) and **their Master builds have run on KC's real Master 128**;
**neither has been seen on a real Model B or a real VideoNuLA**, and the entries that depend on
those say emulator-only. `docs/cpc-demo-porting.md` is the guide.

A sixth source is **phX** (Condense, CPC 6128, 2018; ported to the **Master 128 only**, November
2026): a multi-part, multi-load, cycle-exact raster demo whose BBC side drives the 6845 at its knife
edges (one-scanline frames, RVI, mid-line palette, mode and shadow switches) and loads its
double-sided disc in four windows behind static screens with its own 1770 driver. Its repository is private (cited by path,
`phX/docs/layer-3-6845.md`); its measurements are on jsbeeb 2.10.2 (the MCP's pin), jsbeeb main
2.21.1 and 2.22.1 (see the version note in §11), beebjit, and **KC's two real Master 128s** - the
original with a Sony RGB CRT and a Cherry Master with a CUB RGB CRT - through a hardware-test disc
(`phX/docs/hwtest.md`) photographed by KC. Real-Master entries are by eye on a CRT: to a pixel or a
character, not a cycle.

The rule the whole document exists to serve is **measure, do not recall**. Paradroid's `CLAUDE.md`
tells the story: an early file, `src/hal_video.asm`, was written from remembered CRTC arithmetic,
with `TODO: verify in emulator` comments and a half-finished derivation in the middle of it, and it
survived in the tree for months looking like working code. It was deleted, and the replacement was
built one register at a time with the emulator open: set the registers, look at the screen, read
memory back, confirm, then build on it. Several of the facts below contradict what either port's
author believed beforehand (a scanline is 128 CPU cycles, not 64; `R6 = 0` is not a blank; the
display wrap sizes are not powers of two; jsbeeb does boot an unpadded disc image). Each of those
cost a wrong build before it cost a measurement. ([Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md))

---

## 1. The 6845 CRTC

### Start address and pixel arithmetic

- **CRTC start address = screen address / 8.** A buffer at `&5800` is `R12/R13 = &0B00`.
  Measured: Layer 3 (August 2026), jsbeeb, by programming R12/R13 and checking what displayed. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **One CRTC address unit is 8 bytes, which is one byte per scanline of an 8-scanline cell.** In
  MODE 0 that is 8 pixels, in MODE 1 4 pixels, in MODE 2 2 pixels. Horizontal hardware scroll
  granularity is therefore half a MODE 1 character (4 px), not a whole one, and a quarter of a
  MODE 2 character.
  Measured: Layer 3, jsbeeb, horizontal scroll stepping 10 steps in 10 frames at 4 px. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **A hardware-scrolled area is a one-dimensional ring through memory, not a 2-D grid.** A
  character leaving the left edge reappears one row up on the right. Drawn as a flat grid it is
  corruption that scales with the offset; treated as a circular strip the redraw per step
  collapses to one column or one row.
  Measured: Layer 3, jsbeeb (at 80 px offset the right quarter showed the wrong rows). [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **R12/R13 form one 14-bit value across two writes**; if the CRTC samples between them the display
  shows one frame at a half-updated address. Write both in vertical blanking.
  Measured: Layer 3, jsbeeb. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)

### Write windows per register

A frame built from several CRTC cycles (a "rupture") has to write each register inside a
particular cycle. These are the rules that held after two wrong builds:

| Register | Write it | Symptom when wrong |
|---|---|---|
| R4 | inside its own cycle, before C4 reaches the new value | the previous cycle trips over it (a stretched cycle; the tail cycle of Edge Grinder's titles hung `field_wait` with the field counter frozen) |
| R7 | before the counter reaches the row it names: inside the current cycle if C4 has not yet passed that row, otherwise the previous cycle (KC, 2026-09-07; the ports wrote "previous cycle", which is the safe form of the same rule) | that row's compare has already happened, **VSync never fires**, the chip free-runs on the last cycle's shape and the picture rolls |
| R6 | the same rule as R7: before C4 reaches the row (KC, 2026-09-07) | display enable is a flip-flop cleared on match; raising R6 afterwards does not bring the cycle's display back |
| R12/R13 | inside the **previous** cycle | latched at cycle start |
| R5 | anywhere in the cycle, but **not near a boundary** | see the R5 trap below |

Measured: Layer 3 (August 2026), jsbeeb; reconfirmed on the Master 2026-09-02, where R7 can also
be left constant if only one cycle ever reaches it.
[Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md),
[Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md),
[Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md),
[Edge layer-6e-titles.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-6e-titles.md)

- **A cycle's total rows must sum to 39 (312 scanlines) or the picture rolls.** `38 x 8 + 8 = 312`
  was confirmed by counting VSyncs: 1,000 fields in 39,936,000 cycles exactly.
  Measured: Layer 3, jsbeeb. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **R7 written for the panel cycle must go in at VSync, not at the first timer fire.** With VSync
  moved to tail row 4 or 5, a 7-row panel cycle reached the stale R7 before fire 1 and fired a
  second VSync of its own, re-entering the handler mid-frame; the play area went black.
  Measured: 2026-08-21, jsbeeb, found by building it. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **Where VSync falls in the frame decides where the picture sits on the tube.** Moving VSync
  earlier in your frame moves the picture down; only the front/back porch split changes.
  Measured: 2026-08-21, by eye on b-em and jsbeeb (`FRAME_DROP_ROWS`). [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)

### The R5 trap

- **Never write R5 near a cycle boundary.** The vertical adjust counts up and compares against R5;
  change it after the count has passed the new value and the match never happens, so the adjust
  runs on to its 5-bit wrap, about 29 extra scanlines. In Paradroid it stretched a 64-scanline
  panel cycle to 85. R5's legal window is the whole cycle: use the middle of it.
  Measured: Layer 3, jsbeeb. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **R5 is sampled at each cycle's end**, so a value must be in place between the sample it must not
  disturb and the one it serves.
  Measured: Layer 3, jsbeeb (three-cycle smooth vertical scroll). [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **The specific worst case: a fire that lands in the adjust's own last scanline.** In the
  two-cycle scroll frame below, whose cycles carry `line` and `8 - line`, the first timer fire
  after VSync is placed at the first visible line - and at `line` = 0 that is the blanking of the
  *preceding* adjust's last scanline, precisely where an R5 write must not go. Rich
  Talbot-Watkins's demo writes the scrolling cycle's R5 in that fire and gets away with it by
  instruction ordering (R8, then the timer, then R4, then R5); 1942 writes it in the middle of the
  cycle instead, which is what the rule above already says, and that write is the whole reason its
  frame has a second timer fire at all.
  Measured: 1942 Layer 2b, 2026-09-08, jsbeeb 1.25.0, Master; Rich's ordering read off the
  detokenised listing of his demo (lines 510-580).
- **Timer fires that must land in a cycle should overshoot the boundary by a few rows.** Sized to
  reach the boundary exactly, IRQ latency alone carried them into the previous cycle.
  Measured: Layer 3, jsbeeb, with a `DEBUG_RASTER` tint at each interrupt entry. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)

### The vertical total adjust displays, and where that puts the scrolling area

The adjust (R5) is how a rupture scrolls vertically by single scanlines: two cycles whose adjusts
sum to 8 keep the field at 312 lines while the boundary between them slides. These are the facts
that decide what the technique costs. The primary source is Rich Talbot-Watkins's own write-up,
*Line by line vertical scrolling on the Beeb* (`BEEB\Notes\Vertical Rupture.txt`) and his working
demo `smoothscroll.ssd` (`$.TEST25`, tokenised BASIC; detokenise it and read the register writes -
the comments in the listing are the specification).

- **`R6 = displayed rows + 1`, because the vertical total adjust counts as one more character row
  for the R6 compare.** Set R6 one higher than the cycle's row count and display enable survives
  into the adjust, and the CRTC fetches the *next* buffer row's top `line` scanlines - which is
  exactly the bottom sliver a 1-scanline scroll needs. Rich's demo sets `R6 = 24 + 1` for a 24-row
  window and his write-up says why ("total screen rows + 1 to account for the fractional row which
  comes from R5").
  Measured: 1942 Layer 2b, 2026-09-08, jsbeeb 1.25.0, Master, by a buffer oracle that scores the
  adjust's own scanlines separately against an independent model of what the CRTC must fetch:
  **0 wrong of 14,784 pixels fetched by the adjust**, at all eight values of `line`. Re-run here
  the same day, same result. The field stays 312 lines with it: 3,993,600 cycles over 100 fields =
  39,936.00 each. Rich's demo was booted here too (jsbeeb 1.25.0, Model B): it runs, and its own
  field measures 39,936.0 cycles over 50 fields.
  Measured again on a **Model B**, 2026-09-08, jsbeeb 1.25.0, by the kit's own worked example
  (`template/examples/vscroll`, and `template/docs/vertical-scroll.md` for the numbers): a 15-row
  play cycle with `R6 = 16`, **0 of 38,400 pixels wrong at all eight values of `line`, 0 wrong of
  19,840 pixels fetched by the adjust**, one unbroken lit run of 152 scanlines, 39,936.00 cycles a
  field.
- **Put the scrolling area FIRST in the frame.** The pair of adjusts is `line` on the scrolling
  cycle and `8 - line` on the other. With a static panel *above* the scrolling area the
  `8 - line` lands *between* them, where it is visible and has to be blanked: a gap of up to 8
  scanlines. Put the scrolling area first and the same adjust falls at the end of the panel cycle,
  which is **top border**, where there is nothing to see - and the first visible line then sits at
  a *fixed* distance from the VSync edge whatever `line` is, because the `8 - line` of border and
  the `line` scanlines blanked at the top of the scrolling cycle always sum to 8. Nothing slides,
  and there is no gap.
  Measured: 1942 Layer 2b, 2026-09-08, jsbeeb 1.25.0, Master - the port built both shapes. Rich's
  shape: 2 CRTC cycles, 3 T1 fires, 272 lit lines in a 272-line span with no gaps, 40 lines of
  blanking. The Paradroid-shaped first cut of the same port: 3 cycles, 6 fires, a 296-line span
  with two visible 8-line gaps, 16 lines of blanking.
- **Only ONE R8 edge in such a frame has to land on an exact scanline** - the unblank at the first
  visible line. The panel-first shape needed four, because each of its two gaps has two edges.
  Measured: 1942 Layer 2b, 2026-09-08, by counting the scanline-exact writes in the two builds.
- **Paradroid deliberately refused to depend on the displayed adjust, and it cost a row of play
  area.** Its layer-3 write-up: *"18 cycle rows rather than 17 is deliberate. It makes row 16
  non-displayed, so display-enable turns off by ordinary means and we never depend on the murky
  "R6 > R4" behaviour where the VADJ scanlines themselves are displayed."* That is a true record of
  that port and it is still true of it. Two other constraints stand behind it: Paradroid's 10K wrap
  makes its strip exactly 16 rows, so there was no spare row for the sliver to come out of (see the
  display window rules below), and its panel is above the play area, which is what forces three
  cycles - *"two cycles would leave the variable adjust between VSync and the panel, sliding the
  panel up to 7 scanlines"*. **Neither cost is intrinsic to the technique**; both follow from that
  port's frame shape.
  Source: [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md).
- **What Rich's shape assumes, and what has not been measured.** It assumes the scrolling area can
  come first - a port whose panel must sit at the top of the tube cannot have it - and it assumes
  `R6 > rows` displays the adjust on the CRTC you are running on. That second one is measured on a
  Master and on a Model B, but **in jsbeeb 1.25.0 only**: not on b2, not on beebjit, and not on
  real hardware. Rich's demo is a Model B program that relies on it and runs, which is evidence
  about the 6845 but not a measurement of the sliver. Cross-check it on your own target before you
  spend the row it saves (procedure 11 in [verification.md](verification.md)).

### R8: blanking, skew, the cursor, interlace

- **R8's display-skew bits (`&30`) blank the display; `&00` turns it on.** It is the chip's own
  display enable, so there is no ULA serialiser artefact at the transition, and a write takes
  effect immediately: one landing in the displayed part of a scanline cuts that scanline part-way
  across.
  Measured: Layer 3, jsbeeb. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
  **On a real Master, R8 = 0 (display on) mid-line comes on part of a character EARLY**: written
  at C0 24, a strip of character 23 shows, on both of KC's Masters (phX hardware-test card 6, band
  A). jsbeeb 2.10.2 and 2.21.1 put the edge exactly at the character written (`R8 = &30` at C0 62:
  the last character shown is 61; `R8 = 0` at C0 24: the first is 24, 200 of 200 lines); jsbeeb
  main 2.22.1 (#1868) models R8's display enable one character early. The strip's width in pixels
  is not recorded (phX's second hardware disc, card N, was built to measure it and has no result
  yet). An R8 write in the blanking is unaffected.
  Measured: 2026-11-14, jsbeeb and KC's two real Masters. `phX/docs/layer-3-6845.md` (tests 2, 6),
  `phX/docs/hwtest.md` "Results", `phX/BUGS.md` header.
- **`R6 = 0` is NOT a blank: it leaks one row.** The row counter is compared at the end of a row,
  so row 0 displays whatever R6 says. Paradroid showed a 640-byte stripe of play buffer for the
  3.7 s of a screen transition, and a top row full of a ZX0 stream at boot. Use R8.
  Measured: 2026-08-31, jsbeeb, twice (boot and teardown), screenshotted. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md) [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **`R1 = 0` also blanks, and kills the row itself**, so it does not leak; Paradroid used it at boot
  before every blank moved to R8.
  Measured: 2026-08-31, jsbeeb. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md)
- **R8 blanking does not hide the CRTC cursor.** A one-frame white dash appeared during loading
  with `R8 = &30`: the MODE 7 prompt cursor blinking. `R10 = &20` alongside the blank fixes it.
  `VDU 22` resets both R8 and R10.
  Measured: 2026-09-02, jsbeeb. [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)
- **Interlace must be off (`R8 = 0`) for a rupture.** The OS leaves MODE 1 at `R8 = 1` (interlace
  sync), which offsets VSync by half a scanline on alternate fields; timer intervals from VSync then
  land the split in a different place every other field, an intermittent glitch along the top of
  the play area.
  Measured: Layer 3, jsbeeb: consecutive fields render identically with interlace off. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)

### The display window and the hardware wrap

- **The display window must fit inside ONE hardware wrap.** The address translator subtracts its
  mode amount once, when MA12 goes high; it does not iterate. A window larger than the wrap span
  fetches from `&8000` upwards (ROM) at some scroll positions and shows garbage on the last rows.
  With the 10K wrap and 80-unit rows the strip is exactly 16 rows, so 16 displayed rows is the
  ceiling **in Paradroid**, and 1-scanline vertical scrolling cost it one row of play area: with no
  spare row, the sliver had to come out of the visible 16. That is the wrap's cost, not the scroll
  technique's - a strip with a spare row takes the sliver out of the displayed adjust instead and
  pays nothing (see the vertical total adjust above).
  Measured: Layer 3, jsbeeb: at `scrollS = 10200` the model predicted garbage from unit 5 of the
  bottom row onward, and that is where it started. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **A 16K play buffer with 640-byte rows does not wrap on a row boundary** (16,384 / 640 = 25.6), so
  a sprite's columns can straddle `&8000` and stop being 8 bytes apart.
  Established: 2026-09-03, by arithmetic and a sprite test in jsbeeb (decision 21). [Edge decisions.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/decisions.md)

### Overscan: 272 lit lines in a 312-line field

- **A 50 Hz field can light 272 lines, not 256, and the overscan comes out of blanking, not out of
  the field.** 1942 runs a 256-line playfield (two CRTC cycles, the PLAYFIELD FIRST) and a 16-line
  panel below it with 40 lines of blanking against PAL's nominal 25, about 15 lines of margin.
  Field length unchanged: **3,993,600 cycles over 100 fields = 39,936.00 a field.** With the
  playfield first, the smooth scroll's `8 - line` adjust falls in the TOP border, so the first lit
  play line sits a fixed distance from VSync and the slide is unseen; a panel above the playfield
  puts that adjust in a visible gap and costs 16 lines of blanking (1942's first cut). `R7` moves
  the picture up and down the tube for free; light the panel's first and last lines so a real
  display shows the extent. **jsbeeb shows overscan happily, which proves nothing about a TV.**
  Measured: 2026-09-07/08, jsbeeb; **played on a real Master 128 and display 2026-09-28 onward**
  (KC). 1942-beeb (private) decisions 14, 16, 18, 19, 71, `docs/layer-2-display.md`,
  `docs/layer-2b-scroll.md`.

### Switching between frame shapes

- **Writing a new R4/R5/R6/R7 set mid-frame costs malformed fields.** Paradroid measured
  38,378 / 49,154 / 6,168-cycle fields (300, 384 and 48 lines) across a switch into the rupture, and
  one 376-line field on the way out. Aligning the writes to row 0 of a fresh frame (wait for VSync,
  spin 8 rows) made every field 39,93x.
  Measured: 2026-08-31, jsbeeb, `run_frames(1)` stepping with `cycles_run` per field. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **A field of the right length can still be misplaced.** With the CRTC free-running in a 13-row
  tail shape whose VSync is at row 5, it VSyncs every 104 lines; the first VSync after an aligned
  switch came at line 104 instead of 312, one short field and one roll. **jsbeeb showed no fault;
  b2 rolled and KC photographed it.** The fix suppresses VSync (`R7 = 255`) across the intermediate
  cycles.
  Measured: 2026-08-31, b2 (photograph), then arithmetic; jsbeeb cannot see this one. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **Changing between a two-cycle and a four-cycle rupture from main-loop code costs one malformed
  field** (272 lines against 312) when R7 and the display wrap are written outside the VSync handler.
  Measured: 2026-09-04, jsbeeb, stepping fields. [Edge layer-6e-titles.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-6e-titles.md)
- **Leaving the CRTC in a rupture shape with nobody servicing the timers** runs the picture at
  roughly double rate: 14 CRTC frames of ~18,500 cycles in a 258,364-cycle window between
  `SetupRupture` and `InstallIrq`. Switch the CRTC on next to the IRQ that drives it.
  Measured: 2026-08-31, jsbeeb, `elapsed_cycles` and `frame_count` (which counts CRTC frames). [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **The 6845 decides a CRTC frame has ended at its last scanline's character 1 (C0 = 1)**, so in a
  one-row frame R4 must be rewritten before that row's scanline 7, not at the row's end. Stryker's
  Run's HUD is a one-row frame (H, R4 0) followed by the 24-row scrolling frame (M: R4 `&25`, R6
  `&18`, R7 `&1F`; 39 rows in all, as the one 25-row frame was), driven by User VIA T1 firing three
  times a field, each fire re-armed from T2's count. jsbeeb models the Hitachi part's latch.
  Measured: 2026-10-23, jsbeeb 2.10.2 (`tools/rupture.mjs`: every CRTC and ACCCON write by the
  6845's own counters); KC saw the rupture right on b2 2026-10-23, and the Master release
  (2026-10-24) has since run on a real Master 128.
  [strykers-run BUGS.md #15](https://github.com/kieranhj/strykers-run/blob/main/BUGS.md), [decision 67](https://github.com/kieranhj/strykers-run/blob/main/docs/decisions.md)

### The 6845's knife edges on a Master (phX)

Measured by a probe that records every byte the video fetches with the CRTC's counters and every
CRTC and `&FE21` write with its C0 (`phX/tools/probe_6845.mjs`), jsbeeb 2.10.2 Master, 2026-11-14,
unless the entry says real; each result from a run where every write of a register landed at the
same C0 every line. `phX/docs/layer-3-6845.md`.

- **CRTC writes land on 1 MHz boundaries**: every one recorded at an even C0, and moving the code
  one cycle moved no write (R8 at C0 62 in 200 of 200 lines both ways). **A back-to-back `sta
  &FE01` costs 6 cycles.** (tests 2, 7)
- **R1 written mid-line** ahead of the character counter ends the display there (R1 = 80 at C0 62:
  last character 79). Written to a value the counter has already passed (R1 = 40 at 62), the compare
  is missed and the line displays on to character 103. (test 3)
- **One-scanline CRTC frames (R4 = 0, R9 = 0) with R12/R13 per line work for all 268 lines**, the
  address stepping one cell on 267 of 268 line changes; **R12/R13 written anywhere from C0 96 to 126
  take effect on the next CRTC line**. (test 1)
- **Entering one-line frames has to happen in the current frame's LAST line, after C0 = 1** (jsbeeb
  latches "last line" there). R4/R9 = 0 written one line early: the frame never ends, C9 runs past
  R9 (8-15 blank), C4 to its 7-bit wrap, and the one-line frames start ~148 lines late. R5 written
  during the vertical adjust does the same, so the tail around one-line frames has **no adjust**.
- **On a real Master the last-line latch holds at C0 54**: the next frame's R4 written in the last
  line at C0 54 is safe on both of KC's Masters (hardware-test card 8; jsbeeb latches at C0 = 1).
- **C9 16-23 display as RA 0-7; C9 8-15 are blank** on jsbeeb's chip (Evil Influences' RVI shows a
  C9 of 16 as scanline 0).
- **jsbeeb's raster row (`video.bitmapY`) steps at HSync** (R2 = 100, width 8: about C0 104), not
  at C0 = 0: a harness grouping by raster row puts C0 104-127 with the NEXT line's display.
- **The ULA's teletext bit (`&FE20` = `&F6`) delays display enable by 2 characters** while it is on
  (jsbeeb).
- **R0 = 0 freezes the column counter; phX's VSync lock holds R0 = 0 for two lines and then writes
  R0 = 127**, so the 6845 restarts from a 1 MHz access and its phase against the 1 MHz clock is the
  same every boot (after funky-fresh's sync). `phX/docs/part-bobs.md`. What R0 = 0 does to DRAM
  refresh is not measured.

### RVI on the Master (phX)

- **Each R0 write of a burn has one 1 MHz slot.** In jsbeeb, R0 = 1 must land at C0 = 0 (or 1) of
  the line it shortens; a write one slot early or late, or any R0 written below the current C0,
  misses the compare and C0 runs on to its 8-bit wrap (values to 244 recorded), costing that line
  and the next. Writes 6 cycles apart (`sta`/`stx`/`sty &FE01`) each land in their slot. The same
  slots hold on KC's real Masters: the Clown's burn (R0 = 1 then 127, card 9) and three long-line
  forms (cards C, D, E) hold every field. jsbeeb also runs Evil Influences' full RVI
  (R0 = 1 then 95 per line, every line a one-row frame).
  Measured: 2026-11-14, jsbeeb 2.10.2 and 2.21.1; KC's two Masters. `phX/docs/layer-3-6845.md`.
- **Burnt lines display their characters 0..R0 while R1 is above R0**: the Clown's 2-character
  lines each show their character 0, 1-4 us left of the picture (4 stray bytes a burnt unit in
  jsbeeb). On the real Masters the strays show on the CUB and not on the Sony (below). The cures
  measured in jsbeeb: a black column in memory (phX's choice), or the teletext-bit blank (costs the
  unit's first visible line characters 0-3: nothing fits between R0 writes 8 cycles apart).
- **A burn straight after the long line leaves HSync running through the burnt lines** (they never
  reach C0 = R2: one HSync per 128 characters) and lights the back porch: see the clamp below.
  **Keep the back porch black** (phX decision 41), from HSync's start to ~8 characters after it.
- **A frame may not END on a 2-character (R0 = 1) line**: KC's test (card L) lost sync on the Sony
  and bent on the CUB; jsbeeb never ends such a frame either (C9 stays 1). End every RVI frame on
  its long line. Measured: 2026-11-15, real Masters and jsbeeb. `phX/docs/hwtest.md` "Results:
  tests I-L".

### MA13 (teletext) addressing in a 2 MHz mode (Master)

- **Alternate characters fetch another byte.** MODE 1 with MA13 set (R12/R13 `&2028`, MA11
  clear) reads the 1K at `&7C00`, RA ignored; the characters of one 1 MHz phase read
  `&7C00 + (MA AND &3FF)`, the others the same with **MA6 flipped on one scanline and MA6 and MA7
  flipped on the next** (`XOR &40` / `XOR &C0`; never MA7 alone). Which RA parity takes which was
  not read. Bits 8-9 never flip.
  Measured: 2026-11-15, KC's Master (Sony RGB), hardware-test card J, photographs read.
  `phX/docs/hwtest.md` "Results: tests I-L", `phX/docs/part-bobs.md`. BeebWiki's *Address
  translation* has the MA6 half (the refresh fetch); the MA7 half is new. **beebjit models MA6
  only; jsbeeb 2.10.x and b2 neither**; jsbeeb main 2.22.0 (#1859) models the flip: phX's Bobs,
  re-laid for it, read 640 of 640 there and 0 of 640 on the pin (2.10.2).
- **The flip follows the 1 MHz clock, not C0**: after phX's VSync lock the even characters flip;
  one 127-character line swapped them for good (card J's P key). **Every odd-length line since the
  boot moves the phase**: a part that depends on it keeps every line even. "Mostly" the same at
  each power-on (KC): to confirm over more power-ups.

### Monitors (what a real RGB CRT shows)

KC's two Masters and monitors, 2026-11-14, hardware-test cards 1-5 and C-H (`phX/docs/hwtest.md`
"Results"). **No emulator models a monitor's clamp or its visible window**: jsbeeb draws every
displayed character at full colour wherever it falls.

| | Sony RGB CRT (original Master) | CUB RGB CRT (Cherry Master) |
|---|---|---|
| Visible, R2 = 103 | characters 0 to ~92.5; lines 0 to ~264 | characters 0 to ~94.5; lines 0 to 267 |
| Visible, R2 = 105 | ~1 to ~93.5 | all 96 characters, both edges just on |
| Black-level clamp | **taken in the back porch just after HSync**: non-black there shifts every colour of the line (white as blue or magenta) | not disturbed by a lit back porch |
| RVI strays 1-4 us left of the picture | not seen with the picture's colours | seen |

(R1 = 96, 268 lines, R7 putting line 0 32 lines after VSync's start.) The clamp was separated from
the other explanations by three cards: the burnt lines shown black (right), HSync whole inside a
112-character line with the porch lit (wrong), the Clown's geometry, lit only from C0 120 (right).
Neither monitor shows characters 96-99 of an R1 = 100 line at any R2 tried. Design for the
narrower window and a black back porch.

---

## 2. Video ULA and the palette

- **Palette register `&FE21` takes `(logical << 4) OR (physical EOR 7)`.** The logical field is a
  content-addressable match: in a 4-colour mode only bits 7 and 5 are compared, so bits 6 and 4 must
  be written in every combination (four entries per logical colour) or the colour comes out split.
  Measured: Layer 3, jsbeeb; output identical to the `VDU 19` version. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **The MOS's default MODE 2 palette is logical n to physical n for all sixteen**, and
  `(n << 4) OR (n EOR 7)` reproduces it exactly. Logical 8-15 can be mapped back onto 0-7 without
  the flash bit, giving a second black that a sprite engine using 0 as its transparency key can use.
  Measured: 2026-09-05, jsbeeb. [Edge layer-8b-nula.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-8b-nula.md) [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)
- **A `&FE21` write from main-loop code lands wherever the raster is.** If a panel has its own
  palette applied at VSync, a mid-frame write leaves the panel in the wrong palette for the rest of
  the field: a one-frame flash, about one transition in three in Paradroid.
  Measured: 2026-08-31, jsbeeb, stepping a field at a time. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **A palette write can glitch a few displayed pixels at the beam position on the write line**
  (short dashes at flash peaks, over black). Stated in the intro's write-up as real-hardware
  behaviour shared with every mid-frame palette split; not separately measured. [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **A per-scanline loop that opens with a write to `&FE21` is stable**, stated in Edge Grinder's
  titles write-up as being because the write is on the 1 MHz bus and stalls the CPU to the same
  phase each iteration. **KC disputes the reason (2026-09-07): writes to the Video ULA's palette
  register are NOT cycle-stretched to 1 MHz.** The loop's stability is observed; its explanation
  is unmeasured and probably wrong. To measure: time `STA &FE21` against `STA &FE4F` with a
  breakpoint pair. [Edge layer-6e-titles.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-6e-titles.md)
  **jsbeeb agrees with KC** (read 2026-10-06, 1.25.0 and 2.3.1): its `is1MHzAccess` makes
  `&FE20-&FE3F` a 2 MHz access, on the Master too, so in the emulator nothing realigns such a
  loop. A pass that takes a cycle extra (an indexed load crossing a page) carries into every
  later write on the line, and the loop is only as stable as its passes are equal. Found by the
  skeptic in Edge's BANK1 review, where moving `ttl_pal` would move the credit bars; Edge's
  `bank1.asm` comment was corrected (`7363c8b`).
  **Measured on hardware 2026-11-14 (phX), and KC is right: `&FE21` is a 2 MHz access.** On both
  of KC's real Masters a back-to-back `sta`/`stx &FE21` run changed colour every 4 cycles (stripes
  on the ticks' spacing, hardware-test card 6 band C), and a palette write landed the same way at
  an odd (C0 43) and an even (C0 54) character (bands B, B'): not stretched to a 1 MHz cycle.
  jsbeeb agrees (4 cycles; `lda # : sta` 6). So about 21 independent palette writes fit a
  128-cycle line, 32 of preloaded values. `phX/docs/hwtest.md` "Results: real Master 128",
  `phX/docs/layer-3-6845.md`.
- **A palette (`&FE21`) or ULA control (`&FE20`) write takes effect EARLY on a real Master**, and
  the two measurements of how early do not yet agree - record both:
  - **KC's eye (2026-11-14, both Masters)**: about **one MODE 2 pixel (0.25 us, half a character)**
    before the character it is written in, the same at odd and even C0; `&FE20` the same (card B:
    the mode change a little left of the tick, as beebjit shows it). jsbeeb 2.10.2 and 2.21.1 put
    both at the character written, offset 0.
  - **jsbeeb main 2.22.1 (#1868, from the jsbeeb maintainer's own Master)**: `4 - p` texels (1/16
    us) into the character BEFORE the one written, p the pixel width - **MODE 2 a whole character,
    MODE 1 three pixels, MODE 0 five texels**. phX's sine scrollers calibrate to it: their expected
    pictures shifted 3 MODE 1 pixels give 632 of 632 fields on 2.22.1 (-4, -2, 0: 141, 142, 46).
  - Unresolved: phX's second hardware disc (card N) was built to settle it and has no recorded
    result. Either way, **a write meant for the blanking right after the display can recolour the
    last displayed character**: start such writes a character or two later (phX's logo moved its
    writes from C0 100 to 102: 0 of 400 fields right on 2.22.1 before, 400 of 400 after), or write
    an entry that character cannot show.
  `phX/docs/hwtest.md`, `phX/BUGS.md` header and #1, #2, #7, `phX/CLAUDE.md` Traps.
- **ACCCON's D (`&FE34` bit 0) mid-line acts AT the character written**, odd or even C0, cleanly,
  on both real Masters and in jsbeeb (card A) - unlike the palette. It changes which memory the
  fetch reads, so it is character-aligned. See §4.
- **Why a palette write glitches pixels, and why all sixteen entries must always be programmed**
  (KC, 2026-09-07, from the ULA's design rather than a measurement): pixels are shifted out one
  bit at a time at the 16 MHz pixel clock, and the resulting bits are masked and looked up in
  the palette registers. A write that lands mid-pixel changes the lookup part way through, and
  because the lookup is always through all sixteen entries the whole table has to be set
  whatever the bits per pixel.
- **The MOS keeps a copy of the ULA control register at `&0248`** (`MOS_ULA_COPY`), and its flash
  timer EORs the flash bit into it and writes `&FE20` from it. A game that sets `&FE20` itself
  while the MOS's IRQ still runs (a loader, a title screen) must write `&0248` too, or the next
  flash tick puts the old mode's ULA byte back.
  Established: 1942-beeb (private) `src/lib/beeb.h.6502`, 2026-09.
- **A game that gives the machine back to the MOS for a load has to stop the flash first, and
  clear a count already running.** The MOS's flash writes `&0248` to `&FE20`: run during a load
  after the game had set its own mode, it put the ULA on MODE 7's clock and halved the CRTC's
  (5 vsyncs in 10 fields). OSBYTE 9 and 10 with X = 0 stop new flashes, but a count already
  running when the game took IRQ1V stays frozen (`&0251` read 20) and runs out in the first load;
  OSBYTE 193 with X = Y = 0 clears it. Only all three calls together kept 10 vsyncs in 10 fields
  after every load.
  Measured: 2026-11-03, jsbeeb (Master, MOS 3.20), Super Sprint ([super-sprint-beeb](https://github.com/tom-seddon/super-sprint-beeb)); jsbeeb only.
  [super-sprint-beeb 7ef8a09](https://github.com/tom-seddon/super-sprint-beeb/commit/7ef8a09)

### Byte layouts

- **MODE 1**: pixel n takes bit `7-n` (high colour bit) and bit `3-n` (low bit). Solid colour
  0/1/2/3 = `&00`/`&0F`/`&F0`/`&FF`. A character is 16 bytes: the left half's 8 scanlines then the
  right half's. Within a row-aligned buffer,
  `addr = base + (y DIV 8)*640 + (x DIV 4)*8 + (y MOD 8)`. **Adjacent 4-pixel columns are 8 bytes
  apart, not 1**; consecutive bytes within a column are consecutive scanlines. This cost a build.
  Measured: Layer 3, jsbeeb. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **The ULA indexes the 16-entry palette with bits 7, 5, 3, 1 of the byte as it shifts out, and
  shifts in 1s**, so in MODE 1 a byte's 2nd-4th pixels use other entries than a naive reading
  gives (all four entries of a colour must be set, as above). phX's MODE 1 Bobs encode their
  colours on it (cell bytes `&0F`, `&AF`, `&07`, `&2F` with pens on entries 3/7 and 1/15).
  Measured: 2026-11-15, KC's real Master (hardware-test card K: no wrong pixel) and jsbeeb
  (`table4bpp`). `phX/docs/hwtest.md` "K".
- **MODE 2**: 2:1 pixels, two per byte, 640 bytes per character row (`R1 = 80`), 32 bytes per
  character cell; a CRTC unit is 2 px. The right-hand pixel of a byte lives in bits 6, 4, 2, 0
  (the four bits of its logical colour), the left in 7, 5, 3, 1.
  Established: Layer 1 (2026-09-02), by exporting column planes and checking the plot in jsbeeb. [Edge layer-1-graphics-pipeline.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-1-graphics-pipeline.md) [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)

### VideoNuLA (Edge Grinder's `-Nula` build)

- **By default the NuLA composes both tables**: logical -> `&FE21` -> physical -> `&FE23` -> 12-bit
  RGB. `&FE22 = &11` (control 1, parameter 1) selects logical colour mapping and makes `&FE21`
  ignored. Without it, a title screen's per-scanline `&FE21` pulses wrecked the game's colours
  (a blue background instead of black).
  Measured: 2026-09-05, **real hardware first** (KC ran the CPC build), then jsbeeb; encoding
  cross-checked against the VideoNuLA User Guide's worked example. [Edge layer-8b-nula.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-8b-nula.md)
- **Palette entries go to `&FE23` as two bytes each, `[index<<4 | red]` then `[green<<4 | blue]`,
  in that order.** `&FE22 = &40` resets extended features first.
  Measured: 2026-09-05, jsbeeb, against the reference library's default table byte for byte. [Edge layer-8b-nula.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-8b-nula.md)

### VideoNuLA for an Amstrad CPC original (the CPC demos)

- **Palette mode 1 shows a CPC screen byte for byte.** `&FE22 = &40` (reset, which also resets
  the two-write protocol), then `&FE22 = &11`, then 16 entries to `&FE23`: entry L = the CPC
  colour of pen `swap03(L)` (bits 0 and 3 swapped - CPC mode 0 and MODE 2 order a pixel's bits
  differently), CPC levels 0/1/2 as NuLA 0, 8, 15. Disable interrupts between an entry's two
  bytes if an IRQ also writes the palette.
  Measured: 2026-11-08, jsbeeb (emulator only; no real NuLA has seen it). isometrikum
  `docs/layer-7-colour.md`
- **Detecting a NuLA by timing.** A stock ULA decodes only A0, so `&FE22` is `&FE20`. Count MODE 7
  fields with ULA control `&10`, write `&44` to `&FE22`, count again: a NuLA takes it as a reset
  and the rate holds; a stock ULA takes `&44` as control with the clock bit clear and runs at half
  rate. jsbeeb: stock 9,452 then 18,909 loops (0.50), `video_nula` 9,453 then 9,452 (1.00); decide
  NuLA when 4E >= 3G. **Interrupts off, polling the CA1 flag**: with the MOS running its own
  `&FE20` writes made a NuLA read 29/57 (stnicc-beeb's BASIC loader read 30/30 on the same machine).
  Measured: 2026-11-08, jsbeeb, both models. isometrikum `docs/layer-7-colour.md`, `src/main.6502`
- **CPC mode 0 is MODE 2's pixel format**: the same pixel clock and shape, the left pixel in bits
  7, 5, 3, 1, so masks `&AA`/`&55` and sprite bytes carry over; pen p is logical colour `swap03(p)`.
  One CRTC character is 2 bytes on the CPC and 1 on the BBC, so the BBC steps a byte natively and
  needs no R3 half-step. Established: 2026-11-07, isometrikum `PROPOSAL.md` section 2, checked byte
  for byte by its harnesses.

---

## 3. The System VIA

### The display wrap (addressable latch lines 4 and 5)

The hardware wrap is what is added back when the display address passes `&8000`. The four sizes
are **not powers of two**:

| Line 4 | Line 5 | Wraps `&8000` to | Size | Notes |
|---|---|---|---|---|
| 0 | 0 | `&4000` | 16K | |
| 1 | 0 | `&6000` | 8K | |
| 0 | 1 | `&3000` | 20K | the MOS's own setting for MODE 2 |
| 1 | 1 | `&5800` | 10K | Paradroid's play strip |

Written as `lda #4` / `lda #12` to `&FE40` for line 4 clear/set, `#5` / `#13` for line 5.
Measured: 2026-09-04, jsbeeb (the 10K case independently in Paradroid's Layer 3).
[Edge layer-6e-titles.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-6e-titles.md),
[Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md),
[Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)

### Timers

- **T1 in continuous mode, not T2, for raster timing.** T2 is one-shot only, so the interval
  starts when the handler writes `T2C-H` and every interrupt's service latency feeds into the next
  interval. T1 auto-reloads from its latch at underflow, so the period is exact however late the
  service; restart it at VSync and the fires stay phase-locked. A latch write takes effect one
  reload later, so intervals are set one fire ahead.
  Established: Layer 3 (August 2026), jsbeeb, after T2 was tried first. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **T1 ticks at 1 MHz; a scanline is 64 ticks (`SL = 64`).**
  Measured: 2026-09-02, jsbeeb (see the timing constants in section 8). [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **A `&FE44` read at a fixed point in a VSync-locked loop is NOT random.** Under the MOS, System
  VIA T1 runs the 100 Hz tick: 20,000 cycles, exactly half a frame, so the sampled byte is
  near-constant and drifts only with interrupt jitter. It cost Paradroid's loading intro its
  lightning randomness. Use a stepped PRNG with the timer as seed only.
  Measured: 2026-08-26, jsbeeb (KC saw near-constant flashes; logging the trigger confirmed it). [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md) [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **User VIA T1C-L is only a usable seed if it is free-running.** Code that had retuned it to
  continuous mode with a `&00FF` latch handed the game a counter that spanned 0-255 every 257 us,
  phase-locked to a deterministic boot: the same value every time.
  Measured: 2026-08-30, jsbeeb. [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **A T1 difference used as a stopwatch is only modular while the counter does not pass zero
  between the reads.** When it does, that sample gains ~65,536 ticks (131,000 cycles), and because
  the reload point drifts slowly the bad readings come in consecutive runs. Paradroid's
  `DEBUG_TIME` reported 2,903 cycles for code measured at 1,009 by breakpoints.
  Measured: 2026-08-26, jsbeeb. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **T2's two bytes are read one after the other and the counter can roll between them**, so an
  elapsed reading can come out 256 us smaller than the mark before it; an unsigned maximum then
  stores a ~65,000 us junk value. A frame longer than 65.5 ms wraps the counter outright. Reject a
  sample whose subtraction borrows.
  Measured: 2026-09-04, jsbeeb; three readings of three were junk before the fix. [Edge performance.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/performance.md)

### VSync

- **The VSync CA1 interrupt is serviced about 4 scanlines after the VSync edge.** The timer chain
  itself is exact (breakpoint bisection put fire 1 at 78.3-79.3 scanlines after handler entry
  against a design figure of 78); the whole error is in where VSync itself sits.
  Measured: Layer 3, jsbeeb. Note the scanline component cannot be read from screenshots better
  than +/-2; it was KC spotting two wrong lines on b-em that pinned it. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **Polling `&FE4D` bit 1 for VSync races the MOS**, whose own handler clears the flag when it
  services VSync; chain on IRQ1V instead while the MOS is alive. Stated as the reason for the
  design; not separately measured. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **With interrupts down, polling the System VIA's VSync flag directly works** (Edge Grinder's
  memorial fade does exactly that before `install_irq`).
  Measured: Layer 9d (2026-09-05), jsbeeb. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **Chaining to the MOS loses vsyncs.** A handler that finds no vsync and chains the interrupt (the
  100 Hz tick, a User VIA timer) to the MOS can have a vsync arrive in the ~30 cycles before the
  MOS's dispatcher reads the VIA; the dispatcher tests vsync first, acknowledges it, and the game
  never sees that field. Stryker's Run's original lost 12 fields of 1,000 (no palette split in
  them). Fix: clear bit 1 of the MOS's System VIA IRQ mask (`&0279`, OSBYTE `&E9`) for as long as
  the game owns vsync - take vsync before masking, unmask before handing it back - and 0 of 1,000
  since. Zeroing the keyboard polling byte `&0242` (OSBYTE `&B2`) stops the tick's key scan.
  Measured: 2026-10-16, jsbeeb 2.5.0 (`tools/split.mjs`). [strykers-run BUGS.md #3](https://github.com/kieranhj/strykers-run/blob/main/BUGS.md), [decision 14](https://github.com/kieranhj/strykers-run/blob/main/docs/decisions.md)
- **Taking IRQ1V outright**: disable every interrupt source on both VIAs except System VIA CA1 and
  T1, or anything unserviced holds the IRQ line asserted forever. The MOS saves the interrupted A in
  `&FC` but not X or Y.
  Established: Layer 3, jsbeeb. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)

### Reading the keyboard direct

- **The sequence**: port B's low nibble is the addressable latch, `(value << 3) | line`. Drop line
  3 (the keyboard write-enable) and the hardware's free-running column scan stops. `DDRA = &7F`
  makes PA0-PA6 outputs carrying the internal key number (PA0-PA3 column, PA4-PA6 row) and leaves
  PA7 an input carrying the answer. Write the key number to **`&FE4F`** (the no-handshake register;
  `&FE41` strobes CA2), read PA7 back. Testing Z (internal `&61`): key up reads `&61`, key down
  reads `&E1`. It tests one named key; there is no iteration.
  Measured: 2026-08-26, jsbeeb, ported from Thrust's `test_inkey`. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **69 cycles direct against 243 through `OSBYTE &81`**, `JSR` to `RTS` inclusive. The OSBYTE
  figure was taken twice by different routes (a poll-loop rate and a `DEBUG_TIME` bracket, 238 and
  237); the direct figure is a breakpoint pair differencing `elapsed_cycles`.
  Measured: 2026-08-26, jsbeeb. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **The 26 masked cycles (`PHP`/`SEI`/`PLP` round the sequence), twelve times a pass, cost a
  T1-driven rupture nothing**: 25.0 Hz before and after, panel boundary clean while scrolling.
  Measured: 2026-08-26, jsbeeb. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **Port A is shared with the SN76489 write path.** A sound write from the IRQ that saves and
  restores DDRA and ORA around its strobe does not disturb a foreground keyboard poll: key up,
  0 of 8,192 polls read down with 225 IRQ writes interleaved; key held, 8,192 of 8,192 with 192
  interleaved. The sound strobe touches only latch bit 0, never the keyboard-enable bit.
  Measured: 2026-08-21, jsbeeb, `tools/sndtest.asm`. [Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md)
- **Phantom keys.** The matrix has no diodes, so five keys held at once can phantom a sixth, and
  asking about one key at a time does not save you from it: Z, X, K, M and L together triggered a
  debug key on C. Reported by KC on real hardware; addressed by gating every debug key on CTRL.
  A phantom that lands on a play control is still open. [Paradroid human-notes-status.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/human-notes-status.md)
- **`DDRA` need not be restored** after a direct read while nothing else assumes it; the MOS sets
  it in its own scan and the sound driver saves what it finds. Stated with the reason; not
  measured as a fault. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)

---

## 4. Master 128 only

### Shadow RAM and ACCCON (`&FE34`)

- **The shadow display bit (D, bit 0) flips cleanly inside the VSync handler**, so a main/shadow
  double buffer can be swapped in vertical blanking with the scroll address.
  Measured: 2026-09-02, jsbeeb: 10 game frames in 20 fields with `FRAME_LOCK = 2`. [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)
- **The display bank can be switched INSIDE a frame**, taking effect at the next character fetch: a
  VSync-synced delay loop flipping D put main RAM above the switch and shadow below it, with a step
  part way along the scanline the write landed in. Place the write in horizontal blanking, or in a
  row nobody fetches. **jsbeeb only; b-em has NOT been checked.**
  Measured: 2026-09-04, jsbeeb. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md) [Edge layer-6e-titles.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-6e-titles.md)
- **The hardware wrap applies inside whichever bank is displayed.** With D = 1 and the wrap at 8K, a
  display crossing `&8000` lands on shadow `&6000`, not main. One ring per bank.
  Measured: 2026-09-04, jsbeeb. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **Nothing displayed below `&3000` while D is set** (until 2026-10-23 this entry said "nothing
  displayed may live below `&3000`", the reason untested). jsbeeb (1.x, 2026-09) displayed a panel
  at `&2000` under both shadow states; b-em showed garbage on alternate frames. KC's hypothesis
  (2026-09-07): with the shadow bit set, a CRTC address below `&3000` reads ANDY and HAZEL rather
  than main RAM, which would explain b-em's alternate-frame garbage.
  Measured: 2026-09-02, jsbeeb and b-em (KC), decision 17. [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md) [Edge decisions.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/decisions.md)
  **Confirmed 2026-10-23 (Stryker's Run): with
  D set, a CRTC address below `&3000` reads ANDY (`&8000-&8FFF`) and HAZEL, not main RAM**, and
  jsbeeb 2.10 does model it (`videoRead` ORs `&8000` into the address when D is set). Stryker's
  Run's HUD row, a CRTC frame read from `&0B80`, showed ANDY's sprite bytes on every shadow field
  until D was cleared from the vsync through the HUD's frame and set in the horizontal blank after
  it. Displaying below `&3000` works with D 0 for those lines; b2 showed it right after the fix.
  Its checks had missed it for a day because they timed the writes rather than what the video
  read, and the screenshots happened to be main-screen fields. [strykers-run BUGS.md #15](https://github.com/kieranhj/strykers-run/blob/main/BUGS.md)
  **And on a real Master (phX, 2026-11-15)**: hardware-test card I sets D = 1 over CRTC addresses
  `&1800-&1AFF` with main RAM there blue and HAZEL `&C800-&CAFF` green; KC's Master showed the
  lines **green**: with D set the 6845 reads HAZEL below `&3000`, as jsbeeb and b2 have it. b-em's
  alternate-frame garbage was b-em's. `phX/docs/hwtest.md` "I", "Results: tests I-L".
- **ACCCON's X puts shadow under the CPU for all of `&3000-&7FFF`, not just the screen.** A
  renderer that draws into shadow with X set reads shadow's copy of any code or data that lives in
  `&3000-&3FFF`, so that must be mirrored into shadow or kept below `&3000`, and anything the
  interrupt reads must be below `&3000` (the interrupt can land mid-draw). Stryker's Run keeps its
  interrupt's variables below `&3000` and audits the rest: `tools/shadowaudit.mjs` records every
  read in `&3000-&3FFF` with X set and calls it stale where shadow's byte differs from main's.
  Measured: 2026-10-16, jsbeeb 2.5.0. [strykers-run decision 23](https://github.com/kieranhj/strykers-run/blob/main/docs/decisions.md), [docs/step2-layer2.md](https://github.com/kieranhj/strykers-run/blob/main/docs/step2-layer2.md)
- **The shadow screen is 20K of RAM nobody is looking at while main is displayed**, so with
  D = 0 and X = 1 (CPU sees shadow) it is a free staging area for compressed streams at boot.
  Measured: 2026-09-04, jsbeeb. [Edge layer-9-loader.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9-loader.md)
- **The mid-frame D flip works on a real Master**, which upgrades the jsbeeb-only entry above.
  1942 keeps its 2-row panel in SHADOW only: a fourth rupture fire, in the horizontal blanking
  of cycle P's last scanline (line 280), sets D for the panel's 16 lines and the VSync hook clears
  it every field, so main RAM's copy of those 896 bytes is free for code. Its oracle hooks every
  ACCCON write with the CRTC's counters beside it: the fire landed at `horizCounter` 74-82 in 792
  of 798 fields and 90-112 in six (R1 = 56), and the panel's pixels on screen matched shadow's
  bytes with main's copy poked to a pattern, 0 of 3,584 on 80 samples.
  Measured: 2026-10-07, jsbeeb (`tools/verify_panel.mjs`); **real Master 128 2026-10-13** (KC:
  "the panel looks good on real hw"). 1942-beeb (private) decision 141.
  **To the character, on two real Masters (phX, 2026-11-14)**: D = 1 written mid-line at C0 48
  and at C0 59 (odd) switches the display at exactly that character, with no glitch character,
  and D toggled in the blanking every line alternates whole lines cleanly mid-field (hardware-test
  card A; jsbeeb the same). An odd C0 means `&FE34` is a 2 MHz write. phX's spectrum analyser
  builds its bars on it. `phX/docs/hwtest.md` "A", `phX/docs/layer-3-6845.md`.
- **Never read ACCCON back; compose every write.** With X (CPU bank), D (display bank) and Y
  (HAZEL) each owned by a different party - the drawer, the VSync take, the panel fire - one
  writer ORs the parts together (`acc_x OR buf_live OR pan_on`) and is masked across its own
  compose-and-store. And **X names the back buffer only while drawing**: any game state inside
  `&3000-&7FFF` read with X still on the back buffer is the other buffer's copy (1942 ignored a
  stage-end hold on every other tick that way). A value the boot leaves in one of the ORed parts is
  ORed into every write: 1942's `pan_on` lived on a MOS vector byte, was non-zero at boot, and put
  `game_init`'s state into shadow - every enemy block of every stage came a block early.
  Measured: 2026-09-10 to 10-07, jsbeeb. 1942-beeb (private) decisions 43, 141; `BUGS.md` #47.
- **The other method: change one bit in place with `tsb`/`trb`** (phX's rule: "only `tsb`/`trb` or
  read-modify-write - Y must never drop", since its disc layer lives in HAZEL). A `tsb`/`trb` on
  `&FE34` reads ACCCON back, but as one instruction: an IRQ cannot land between its read and its
  write, so an interrupt that changes ACCCON and restores it on exit cannot be undone by it. A
  multi-instruction `lda`/`ora`/`sta` must be masked, as 1942's composer is. The two methods agree
  on the point that matters: no party may write a stale copy of another party's bit. phX runs
  this way through the whole demo, played on KC's real Master. `phX/CLAUDE.md` Traps.
- **Never set ACCCON bits 5-7 (TST, IFJ, IRR).** jsbeeb ignores them, so a stray value there
  passes every emulator check; what a real Master does with them was not observed (phX's
  analyser draw once wrote CRTC R0 values into ACCCON). phX's `tools/acccon_watch.mjs` (the kit's
  `template/tools/acccon_watch.mjs`, whose header gives what each bit does) checks every ACCCON write over the whole demo. `phX/CLAUDE.md`
  Traps (B7 step 0).
- **A late frame flipped mid-field shears sprites, never a double-buffered scrolling background.**
  Both buffers hold the same level bytes at the same addresses, so a flip part way down the field
  cannot mark the scenery, while every sprite jumps at the cut. Flipping at once instead of
  holding a whole field for the next VSync was played and kept; text on screen is the exception
  (a sheared caption reads as broken, so text frames wait for VSync).
  Measured: 2026-09-11 and 09-20, jsbeeb; KC's eye. 1942-beeb (private) decisions 64, 65, `BUGS.md` #59.

### ANDY

- **ANDY is 4K at `&8000-&8FFF`, selected by ROMSEL bit 7, and overlays ONLY that 4K.** Writing
  `&AA` to `&8000` with bank 4 selected and `&55` to `&8000` with `&84` selected gives back `&55`
  under `&84` and `&AA` under `4`; `&9000` is the selected bank either way. **The test has to be
  machine code**: BASIC is itself the ROM at `&8000`, so paging ANDY in from a BASIC session removes
  the interpreter mid-statement and hangs.
  Measured: 2026-09-04, jsbeeb, from 6502 in main RAM. [Edge layer-7-music.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-7-music.md) [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **The loader cannot write into ANDY while the filing system is running**; Edge Grinder loads the
  ANDY stream before its last file and unpacks it afterwards.
  Established: Layer 7 (2026-09-04), jsbeeb. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **The MOS uses three of ANDY's sixteen pages, each only when one particular thing happens.**
  Whether a port can use all 4K depends on whether its game ever does those things once ANDY is
  filled. The page map:

  | Page | Written by | Free for a game that... |
  |---|---|---|
  | `&80` | the soft-key buffer: `*KEY 1 HELLO` put "HELLO" at `&8022` | never issues `*KEY` after filling it |
  | `&81`-`&87` | nothing tried (1,792 bytes) | always |
  | `&88` | **`&8800`-`&882F` on every mode change and every soft BREAK**: 48 bytes of MODE 1's colour patterns and pixel masks. `&8830`-`&88FF` untouched | fills ANDY after its last mode change and reloads after a BREAK |
  | `&89`-`&8E` | nothing tried (1,536 bytes) | always |
  | `&8F` | user-defined characters: `VDU 23,224,...` wrote 8 bytes | never defines a character after filling it |

  **None of these wrote to ANDY:** 26 OSFILE loads (every file on a disc, twice), `*CAT`, the
  MOS sound for a second (`SOUND 1,-15,100,20`), PRINT, and half a second idle.
  **So all 4K is usable** by a game that fills ANDY after its one mode change, never calls
  `*KEY` or `VDU 23` afterwards, and reloads from disc after a BREAK. The kit template qualifies
  (one `VDU 22`, before `install_irq`; nothing through the MOS's VDU afterwards). 1942 loads its
  text code at `&8000` on that basis. A game that changes mode during play, or keeps the MOS's
  VDU driver running for text, has `&81`-`&87` and `&89`-`&8E`: 3,328 bytes. It can use page
  `&88` from `&8830`, and `&8F` if it never defines characters.
  **Not measured, and each could move the map**: real hardware (1942's use of it plays on a real
  Master 128, but the map was not re-measured there); MOS 3.5; ADFS and MMFS; any
  user-defined character other than 224; the soft-key buffer's full length. **Two traps in the
  measurement**: a fill over page `&80` corrupts the key buffer, so a later `*KEY` fails with "Bad
  key" (test keys on a fresh machine first). jsbeeb's `run_until_prompt` also stops at BASIC's
  `INKEY` (use `run_frames` for a timed wait). The routines and the BASIC that drove them are in
  1942's `docs/andy.md`, ready to retype on a real machine.
  Measured: 2026-09-11, jsbeeb Master 128 (MOS 3.20, 1770 DFS), from machine code in main RAM
  paging ANDY as `unpack_andy` does, a fill and a check around each event. 1942-beeb docs/andy.md
- **Code that reads ANDY lives in main RAM**: with ANDY paged, the first 4K of the paged sideways
  bank is hidden. The kit's IRQ never touches ROMSEL, so it can't unpage ANDY under a running
  routine. An IRQ that pages anything has to save and restore ROMSEL, ANDY bit included.
  Established: 2026-09-11, 1942 port. 1942-beeb docs/andy.md

### HAZEL

- **HAZEL (`&C000-&DFFF`, ACCCON bit 3, Y) is the filing system's workspace.** Take it and BREAK
  must clear memory: a soft BREAK out of the game gave `Acorn MOS` with no DFS banner and `*CAT`
  returned nothing. `OSBYTE 200, X=3` at the top of the program makes BREAK a power-on reset (bit 1)
  and disables ESCAPE (bit 0); afterwards BREAK gave a clean `Acorn 1770 DFS` and SHIFT+BREAK
  reloaded the game. Load HAZEL's contents LAST and touch the disc no more. This is Edge
  unpacking over all 8K from `&C000`, DFS's own pages included; the window below is different.
  Measured: 2026-09-04, jsbeeb, before and after. [Edge layer-7-music.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-7-music.md)
- **`&C300-&DEFF` is usable with DFS still working (pop-beeb's range), but how much of it depends
  on what the program still asks of the filing system.** Every byte of the window was filled
  with `page EOR offset` from main-RAM code (SEI, ACCCON Y on, copy down, Y off), then checked
  after each kind of call:

  | after | written inside `&C300-&DEFF` |
  |---|---|
  | OSFILE load (A = `&FF`), 8 KB file, 4 times | nothing |
  | OSFILE save (A = 0) and delete (A = 6) | nothing |
  | any `*` command (OSCLI) | `&DC00` up: the command line (4 bytes for `CAT`, 20 for `SAVE TMP 3000 +800`) |
  | `OPENIN` + `BGET` | 32 bytes of `&C3` per open channel, plus one whole page per channel from `&C400` up: five channels took 159 bytes of `&C3` and all of `&C400-&C8FF` |
  | soft BREAK | 10 bytes of `&C3`, 237 of `&DA` |

  DFS worked throughout with the whole window overwritten, including `&D900-&DBFF`, which hold
  DFS data at rest after boot (`&DB00` looks like a ROM-paging stub): two full loads, `BGET`,
  save, delete, `*CAT`, and a soft BREAK that came back with the `Acorn 1770 DFS` banner and a
  working `*CAT`. `&C000-&C2FF` and `&DF00-&DFFF` hold DFS data at rest and change during calls;
  they were never overwritten and are not usable.
  Choosing the window by what runs after HAZEL is loaded:
  - **OSFILE loads, saves and deletes only**: all of `&C300-&DEFF`, 7K.
  - **plus `*` commands**: lose `&DC`.
  - **plus open files** (`OPENIN`, `BGET`, and presumably OSGBPB and `OPENOUT`, not tested): lose
    `&C3` and a page per channel from `&C4`.
  - **data that must survive a soft BREAK**: lose `&C3` and `&DA`.
  1942-beeb uses `&C400-&D9FF`, which clears everything except open channels; it never opens one.
  Measured: 2026-09-11, jsbeeb-mcp 3.4.0 / jsbeeb 1.25.0, Master 128 (MOS 3.20, Acorn 1770 DFS),
  MODE 7. The OSFILE-load, `*CAT` and soft-BREAK figures match 1942-beeb's independent run the
  same day byte for byte (1942-beeb `docs/hazel.md`, 20 OSFILE loads over its own disc). Channels,
  saves and deletes are this run's alone.
  **Not covered, and each could move the map:** real hardware (1942's `&C400-&D9FF` plays on a
  real Master 128, but the map was not re-measured there); **MOS 3.5** - pop-beeb 1.2 moved off
  `&DA` for "DFS versions in MOS 3.5+" and pokes `&DAD3`/`&DAD4` to keep DFS 2.45 believing it is
  active (`disc/readme.txt`, `pop-beeb.asm`); **MMFS** - pop-beeb guards `&DAC0` because "Can't use
  page `&DBxx` with MMFS FFS"; ADFS; writes through open channels. [pop-beeb](https://github.com/kieranhj/pop-beeb)
- **OSFILE cannot write into HAZEL** (the MOS would be overwriting its own workspace from
  underneath itself); stage in RAM and copy or unpack up with Y set. Stated as the reason for the
  staging design. [Edge layer-7-music.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-7-music.md)
- **`&FFFE` on this Master reads `&E59E`**, above HAZEL's `&DFFF`, so paging HAZEL in cannot break
  interrupt dispatch.
  Measured: 2026-09-04, jsbeeb, read out of the machine. [Edge layer-7-music.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-7-music.md)
- **Sideways bank `&BFFF` and HAZEL `&C000` are adjacent and both visible at once** (different
  registers, different windows), so a pointer walking off the end of a bank lands in HAZEL and a
  data stream can lie across the join. Two of Edge Grinder's eleven music streams do.
  Measured: 2026-09-04, jsbeeb: SN76489 captures match the reference VGM across the join. [Edge layer-7-music.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-7-music.md)
- **The MOS user-font page `&0C00` and `&0800-&0BFF` (sound, serial, soft keys) are yours once the
  MOS interrupt is gone**; `&0400-&07BF` (language workspace) once `*RUN` has handed over. Both
  verified by sentinel.
  Measured: Layer 2 onward (September 2026), jsbeeb. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **After `OSBYTE 140` HAZEL is all yours but two ranges the call itself touches.** With the DFS
  detached, `&C000-&C2FF` (the DFS's pages above) hold nothing anyone reads: 1942 puts its own
  disc loader and catalogue cache there. **`*FX 140` itself writes `&DA00-&DAE0`** (222 bytes, the
  DFS tidying its workspace - the same page a soft BREAK writes), so anything unpacked into `&DA`
  must be unpacked AFTER the call. And **HAZEL can stay paged for the whole of play**: put Y into
  the base every run-time ACCCON write ORs in, and HAZEL code and data need no paging and no mask
  (the MOS code underneath is not used by a game that owns its IRQ). Measured across 42 OSFILE
  loads, every seam kind and a whole-game run.
  Measured: 2026-09-17 and 09-24, jsbeeb Master 128 (MOS 3.20, Acorn 1770 DFS); played on a real
  Master from a Gotek 2026-09-28 and from a real drive 2026-10-12 (KC). 1942-beeb (private)
  `docs/hazel.md` (last two sections), decisions 96, 116.
- **A game that reads "spare" ROM space as data may be reading HAZEL.** The Master MOS leaves
  ACCCON's Y set through a game that never touches it, so `&C000-&DFFF` is HAZEL, not the MOS ROM.
  Stryker's Run's mountain layer takes its data from `&C300` (the enhanced version's author
  presumably meant the MOS ROM): on a Master that is whatever the DFS left there, so the mountains
  depend on the machine's last disc activity (jsbeeb boots with HAZEL zeroed, and after a release
  disc's menu different bytes picked a different sprite); on a Model B it is the MOS ROM. Watch
  who reads HAZEL before calling it free, and fill it alike in both machines of an A/B check.
  Measured: 2026-10-17 to 10-25, jsbeeb (`tools/hazelwatch.mjs`, `tools/hazelreach.mjs`: 1,242 reads
  of `&C301-&C56C` over the whole world). [strykers-run BUGS.md #9](https://github.com/kieranhj/strykers-run/blob/main/BUGS.md), decisions 31, 70, 80

### Real hardware

- **A real Master 128 runs the Paradroid port** (shadow RAM, a different `PAGE`, the 65C12 the port
  does not use), the first time either port ran on hardware rather than an emulator. Real B, B+,
  DFS 2.26 and second processors remain untested.
  Reported: 2026-09-06, KC, real Master 128. [Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md)
- **1942 plays on a real Master 128 from a Gotek (2026-09-28) and from a real 5.25" drive 1 at
  `*CONFIGURE FDRIVE 3` (2026-10-12)**: shadow double buffering, a mid-frame D flip, HAZEL and
  ANDY paged through play, its own 1770 driver, background disc reads in play. **Everything real
  hardware found that jsbeeb did not** is in this file's §6 (the 1770's head settle, the drive and
  step rate, BREAK) and in 1942's `BUGS.md` #85, #87, #90, #92: a garbage line under the panel on
  the title-to-game transition, a lock-up on stage 28, BREAK not clearing RAM. **The lesson for the
  next port: put real hardware in the loop at the first layer that touches the disc, the CRTC or
  BREAK, not at release** - 1942's first real-hardware play was day 22 of 47.
  Reported: KC, real Master 128, 2026-09-28 to 10-23.
- **Every build since that went out as a release or a Bitshifters WIP has run on a real Master
  128**: Edge Grinder (WIP 2026-09-06; its VideoNuLA build also met a real NuLA, `docs/gotchas.md`
  "I cannot measure this"), Stryker's Run (released 2026-10-24), Isometrikum and Square Roots (WIPs
  2026-11-07 and 11-08) and phX (below). Their Model B builds (Stryker's Run Redux Lite, the CPC
  demos') have not been seen on a real Model B, nor the CPC demos' VideoNuLA set on a real NuLA.
  Reported: KC, 2026-11-27.
- **phX took that lesson from its first day**: KC's real Master was in the loop from the disc
  driver's step (its decision 36) and a hardware-test disc of 21 programs (then a second of four)
  asked the knife-edge questions before the parts that stand on them were built. What it found that
  jsbeeb 2.10.2 did not: the palette and R8 writes early (§1, §2), the MA13 flip (§1), the monitors'
  clamp and windows (§1), the 1770's early READ ADDRESS INTRQ (§6). Cards 1-9 and A-E were run on a
  second Master (the Cherry, CUB monitor) and agreed on every chip fact.
  Reported: KC, two real Master 128s, 2026-11-14 to 11-17. `phX/docs/hwtest.md`.

### Target configurations (paradroid-beeb issue #18)

The template's boot, before and after four defaults: the host's addresses, OSBYTE 114,1, every
CRTC register, and `claim_nmi` (joined 2026-09-13 by `release_fs`, OSBYTE 140, which the
results below predate). Each result is a fresh jsbeeb machine, SHIFT+BREAK, then 400
frames. It **plays** when the panel and strip are drawn, `frame_count`/`field_count` are
advancing and `&0D00` reads `&40`.

| Machine | Before | After |
|---|---|---|
| B, DFS 1.20 | plays | plays: `field_count` +50 and `frame_count` +25 over 50 frames, `&0D00` = `&40` |
| B + 65C02 second processor | **black**. MODE 7 never left: `Game` loaded into the parasite | plays |
| Master + 65C102 second processor | **black**, the same | plays |
| Master after `*SHADOW` and a soft BREAK | **wrong picture**: a blue strip, no panel; ACCCON `&1B` (D and E set, the display in shadow) | plays; ACCCON `&18` |
| Master after `*CONFIGURE TV 252,0` and a hard reset | plays | plays. **This test can't tell before from after**: the template already rewrote R7 and R8, which are what `*TV` moves |

- **The second processor needs the host bits in TWO places.** The catalogue (`dfs.to_host`) is
  not enough on its own when the loader passes its own address. With only the catalogue fixed,
  both Tube machines reached MODE 1 and then hung in the first load. The B was at `&0701`
  inside the Tube host code with S = `&0B`, just after writes to `&FE4B`-`&FE4E`. The Master
  was at the MOS IRQ entry. `&0D00` still held DFS's code. `load_stream`'s OSFILE block
  carried `&0000xxxx`, a parasite address. `&FF` in its bytes 2 and 3 fixed both machines.
  Edge's loader has the same block, so a Master + 65C102 would presumably break it too. That
  is inferred, not measured.
- **OSBYTE 114 is safe to call on a Model B**: its OS 1.20 passes the unknown OSBYTE to the ROMs
  and nothing claims it. It is `*FX 114` that says "Bad command", not the call (hexwab, #18).
  The plain B plays with it in the boot.
- **A `*RUN` boot (disc option 2) is entered with interrupts OFF, before any language starts.**
  A breakpoint on the template's release `!BOOT` stub at `&0900` read P = `&35` (I set) on
  `B-DFS1.2` and `Master` alike, with only the machine and DFS banners on screen. The stub still
  prints (OSASCI) and `*RUN`s the game (the DFS loads with interrupts masked). But on the **Model
  B the BREAK beep never ended**: after 400 frames channel 0 still sounded, 523 Hz at attenuation
  2. The debug build's `*EXEC` boot, which starts BASIC with interrupts on, left every channel at
  15. The Master was silent either way. The fix is `install_irq` writing attenuation 15 to all
  four channels (Edge's `sn_write` sequence); afterwards the release B read 15 on channel 0 and
  played. Measured: 2026-09-11, jsbeeb.
  **The same bites a boot program that waits for a key**: phX's hardware-test menu, `*RUN` from
  `!BOOT`, waited in OSRDCH for ever until it did `cli` (jsbeeb Master). `phX/docs/hwtest.md`
  "Traps found on the way".
- **On the Master, `&028C` is not the current language ROM**: under a `*RUN` boot it read `&FF`,
  and restoring ROMSEL from it paged ANDY (bit 7) over the DFS. Save ROMSHAD (`&F4`) instead.
  Measured: 2026-11-14, jsbeeb Master (MOS 3.20). `phX/docs/hwtest.md` "Traps found on the way".
  Whether `&028C` holds `&FF` at other moments is not measured.
- **OSBYTE 126 would not have stopped that beep: at a `*RUN` boot no ESCAPE is pending.** At
  the stub's first instruction, `&FF` (the ESCAPE flag) read `&00` and `&0276` (ESCAPE effects)
  read `&00` on `B-DFS1.2` and `Master` alike. On the B, channel 0 was already sounding at 523
  Hz, attenuation 2; on the Master every channel was already silent. In OS 1.20, OSBYTE 126 at
  `&E65C` does nothing without an ESCAPE: `BIT &FF : BPL` returns X=0. Only when one is pending,
  and `&0276` is 0, does it `CLI`, close EXEC files and purge every buffer. Purging a sound buffer
  goes `&E1AD` → `&ECA2`, whose first act is `JSR &EB03`, "silence the channel". So it silences
  sound only as a side effect of an ESCAPE. The llm-beeb-wiki's `os/escape.md` agrees ("Stops
  any sound currently playing", among the ESCAPE effects), and notes that `OSBYTE &E6, X=&FF`
  turns those effects off. **Write the chip instead**, as `install_irq` now does: it doesn't
  depend on the ESCAPE state or the effects setting. hexwab (paradroid-beeb #18) recommended
  OSBYTE 126 for the boot beep; on this evidence it does nothing at this point in the boot.
  Measured: 2026-09-11, jsbeeb, breakpoint at `&0900` on the template's release image. Code read
  from `bbc-documents/B/os/os.txt` (OS 1.20). MOS 3.20 not disassembled.
- **Not measured here**: a real second processor, a real `*SHADOW` machine, B+, other DFSs,
  softloaded filing systems (Paradroid's ZMMFS handling), a real machine's BREAK beep under a
  `*RUN` boot.
  Measured: 2026-09-11, jsbeeb (`B-DFS1.2`, `Master`, both with `tube`), the kit template. [paradroid-beeb #18](https://github.com/kieranhj/paradroid-beeb/issues/18)

---

## 5. Model B sideways RAM

- **Do not assume banks 4-7.** KC's own emulator had sideways RAM in slots 0-3; a game that assumed
  4-7 unpacked its banks into slots that were not there, every `*LOAD` appeared to succeed, and the
  first call into bank code crashed. On a machine that has 4-7 (jsbeeb, the development desk) the
  assumption is right by coincidence.
  Measured: 2026-08-29, KC's emulator configuration. [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **Probe at boot, with stnicc-beeb's method**: sixteen DISTINCT values, because a board decoding
  three select bits answers for N and N+8 with the same RAM (bank aliasing); a second, latched pass
  for Solidisk boards, which want the index in the User VIA and `&FE32` too, run only when the first
  pass found fewer than four. **Probe only banks the MOS found no ROM in** (`&02A1`, the ROM type
  table): the probe writes a byte at `&8008`, and doing that to a live utility ROM or a sideways-RAM
  filing system hangs a working machine. Select the bank (`STY ROMSEL`) before reading the byte you
  save, or stage 3 restores bank 0's byte into every RAM bank.
  Built and measured: 2026-08-29, jsbeeb `B-DFS1.2` (eight RAM banks, picks 4-7) and a Master. [Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md)
- **ROMSEL (`&FE30`) is WRITE-ONLY on a Model B: read ROMSHAD (`&F4`) instead.** A test that read
  `&FE30` back to see which bank was paged got `&FE` on jsbeeb's `B-DFS1.2` and the right answer
  (4) on its Master, which has a readable copy. The MOS keeps its own copy in ROMSHAD on both, and
  that is the byte an IRQ handler saves and restores anyway.
  Measured: 2026-09-11, jsbeeb, `lib/test/run_test.6502` after `load_bank`.
- **Take the four highest-numbered RAM banks**: the banks that matter to other people sit low, and
  on a machine with exactly 4-7 the answer is unchanged.
  Decided: 2026-08-29 (KC). [Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md)
- **A ROM image in sideways RAM can be the fourth bank, if the game fills it last.** ZMMFS copies
  MMFS into the highest free RAM bank and marks it in `&02A1`, so a B with four banks and ZMMFS
  has three clean ones. With exactly three, `swram_probe.6502` takes the highest marked bank that
  passes MMFS's own RAM test (flip `&8006`, read it back, flip it back). The game then owes two
  things: fill that bank after its last filing-system call, and zero its `&02A1` byte first.
  Built by Paradroid 2026-09-10 (issue #18 item 9).
- **The kit's probe, on `lib/test/probe_test.6502`**, a fresh jsbeeb machine for each:

  | Machine | Printed | Handover at `&0A00` |
  |---|---|---|
  | `B-DFS1.2` | `Sideways RAM found: 7 6 5 4 3 2 1 0` / `Using banks: 4 5 6 7` | `A5 04 05 06 07` |
  | `Master` | `found: 7 6 5 4` / `Using banks: 4 5 6 7` | `A5 04 05 06 07` |
  | `Master`, bank 7 marked as a ROM image | `found: 7 6 5 4` / `Using banks: 4 5 6 7` / `(The last holds a ROM image, which will be overwritten)` | `A5 04 05 06 07`; bank 7's `&8006` put back as it was (`&82`); its `&02A8` byte still `&82`, because zeroing it is the game's job |
  | `Master`, banks 6 and 7 marked | `found: 5 4` / `...found 2` / `(Set LK18 and LK19 west?)` | untouched (`00`), so no magic byte |

  **A test ROM image needs a service entry that returns.** Marking a `&02A1` byte makes the MOS
  call that bank's `&8003` with every service call. A bank of zeros BRKs there, the BRK is
  offered to the same bank as service call 6, and the machine loops at `&8003` before the
  probe runs. `60` (RTS) at `&8003` and a type byte at `&8006` are enough; Paradroid planted a
  full header. **A load from jsbeeb's 1770 DFS takes more than 50 frames**: a `*RUN` still in
  DFS's NMI code at `&0D3F` is loading, not hung.
  Measured: 2026-09-11, jsbeeb. The Solidisk refusal and a real ZMMFS machine are not tested.
- **A bank-number handover at `&0A00` (the printer buffer) survives BASIC dispatching the next
  exec line, DFS loading over `&1100-&2FFF`, and MODE 1's clear of `&3000-&7FFF`.** It does NOT
  survive a program that unpacks tables over `&0400-&1BFF`; that is how the 4-7 assumption crept
  back in.
  Measured: 2026-08-29, jsbeeb (`&0A00` reads `FF` after both refusal paths; the trap found on
  KC's emulator). [Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md) [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **Only one bank is visible at a time, and the IRQ fires with whatever the foreground has
  paged.** An IRQ that needs a bank must save the ROMSEL shadow (`&F4`), page, and restore both;
  writing the shadow first is what keeps the claim consistent.
  Established: 2026-08-21, jsbeeb (Paradroid's sound tick, ~60-80 cycles of overhead). [Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md)
  **Measured, the paging alone costs 16 cycles**: phX's music tick (save `&F4`, page bank 4 into
  ROMSEL and `&F4`, restore both) went from a mean of 152 to 168 cycles, worst 524 to 540, 1,299 of
  1,299 ticks identical. Measured: November 2026, jsbeeb Master (`verify_music.mjs`).
  `phX/docs/memory-map.md`.
- **Bank code may call main RAM freely; main RAM may call into a bank only with that bank paged**,
  and a bank routine may not call main-RAM code that pages a different bank and restores somebody
  else's. Both ports broke the second rule within a day of writing it down.
  Established: 2026-08-29 (Paradroid's resident depacker) and 2026-09-06 (Edge's `bank_call`). [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md) [Edge layer-9h-keyredef.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9h-keyredef.md)

- **No other machine's shadow RAM double-buffers like the Master's.** The B+'s CPU accesses to
  `&3000-&7FFF` follow the displayed screen, so it cannot draw one screen while showing the other;
  the Integra-B's 20K is the CPU's only, the video always showing main RAM. So a Master game that
  double-buffers in shadow goes to a Model B as one screen raced against the beam: Stryker's Run's
  Model B build draws in the 112 blank lines between frames (R4 38, R6 25, R7 32: 14,336 cycles) and
  behind the beam, the scroll's new column the left one a row down (no hidden column), the player
  redrawn before the beam reaches it or it shakes by a column. On a Model B `&FE34` is ROMSEL's
  shadow, not ACCCON: every ACCCON write has to go. OSBYTE 0 with X = 1 names the machine (1 a B,
  2 a B+, 3 a Master 128; 5, the Compact, from the AUG only).
  Established: 2026-10-24 to 10-25 (the B+ and Integra-B from their documentation; neither jsbeeb
  nor b2 emulates the Integra-B, BeebEm does); the Model B build played by KC in b2 2026-10-25.
  [strykers-run docs/briefs/model-b-lite.md](https://github.com/kieranhj/strykers-run/blob/main/docs/briefs/model-b-lite.md), decisions 51, 76-79

---

## 6. The MOS and DFS: workspace you can reclaim, and the traps

**READ THIS BEFORE THE TABLE (hexwab, paradroid-beeb #18, 2026-09-13).** Most of the table below
is workspace the filing system still owns, and there are **two ways to take it, for two different
jobs**:

- **A loader**, which still has to load, cannot shut the filing system down. It borrows the
  workspace and must **own the machine** while it does: claim the NMI (`OSBYTE 143,12,255`, `RTI`
  at `&0D00`) and let **no OS code run at all** - no OS call, no MOS interrupt handler. Regaining
  control is the only way the filing system could discover the theft, and the NMI is the route it
  keeps.
- **A game that has finished loading** calls **`OSBYTE 140`** - what `*TAPE` ends up calling,
  without the OSCLI in the middle - while the workspace is **still intact**. The filing system
  detaches every hook it holds and tells whatever hardware it was driving to stop raising NMIs.
  Only then is the workspace yours, `&B0-&CF` in the zero page included, and only then is an OS
  call safe afterwards. **The price is that nothing may load again, and that is what decides
  which of the two answers is yours**: `OSBYTE 140` selects the TAPE filing system and there is
  no safe way to put the previous one back, so it is only for a port that reads the disc at boot
  and never again. One that loads between levels, streams off the disc or saves anything is the
  loader case for its whole life - it keeps the filing system, owns the machine, and makes no OS
  call at all. That constrains the design, so settle it early.
- **A third answer, on a Master: call `OSBYTE 140` after the boot's last filing-system load and
  then drive the 1770 yourself.** 1942 caches the catalogue at boot and loads every later file -
  stage seams, a set of four stages, the boss, the front end, and rationed sector-a-tick reads
  during play - through its own NMI-driven sector reader (`lib/qdisc.6502`, after scarybeasts'
  quicdisc). No OS call follows, so the filing system's workspace and HAZEL are free, and the
  loads run unmasked with the rupture and the sound going. The cost is MMFS and any filing
  system but a real 1770 (1942 decision 120), and the traps in "Driving the 1770 yourself" below.

A filing system is *entitled* to hook `OSBYTE`, `OSWORD` and the vectors and to find its workspace
intact when one of them is called. Acorn's DFS hooks none of them, which is the only reason a game
that skips `OSBYTE 140` appears to work - see the Opus DDOS entry below. `lib/loader.6502` has the
contract in full; `release_fs` and `claim_nmi` are the two calls.

| Range | What it is | Yours when | Trap |
|---|---|---|---|
| `&00A8-&00AF` | the MOS's own zero-page scratch | after `OSBYTE 140` | not the filing system's, so 140 is not the whole story: an OS call may use it |
| `&00B0-&00CF` | the FILING SYSTEM's zero page | after `OSBYTE 140`, and not before | Paradroid used it without the call and ran only because Acorn's DFS did not mind |
| `&0100-&017F` | bottom half of the stack page | measured untouched through play, deck load, console and game over including `*LOAD`s | not loadable from disc; paths not exercised invalidate the measurement |
| `&0400-&07FF` | language workspace | after `*RUN` (Edge, verified by sentinel) | Paradroid's briefing lives here; the ceiling is `&0800` |
| `&0800-&08FF` | MOS sound: `&800-&83F` workspace, `&840-&87F` channel queues, `&8C0-&8FF` envelopes | only while you own IRQ1V | see below |
| `&0800-&0BFF` | sound, serial, soft keys | once the MOS interrupt is gone (Edge, sentinel) | |
| `&0A00` | printer buffer | survives BASIC exec, DFS loads, `VDU 22` | inside pdloader's tables |
| `&0C00-&0CFF` | user-defined characters | once the MOS is not printing | |
| `&0D00-&0D5F` | NMI routine (DFS) | never while the disc is in use | |
| `&0D9F+` | extended vector table: the route ANY sideways ROM takes when it claims a vector, filing system or not | never safely, if you make OS calls afterwards | `OSBYTE 140` does NOT make it yours - it is the MOS's, not the filing system's. Paradroid buries it and is still carrying the question (#18, open) |
| `&0DF0-&0DFF` | ROM private workspace | excluded | |
| `&0E00-&10FF` | DFS shared workspace | after `OSBYTE 140`, or while you own the machine | nothing may be LOADED there. **And it need not end where DFS's does**: OSHWM is the only thing that says where this machine's filing system stops |
| `&1100-&18FF` | DFS random-access buffers, untouched by `*LOAD`/OSFILE | immediately - Paradroid RUNS here; worth 2K below `PAGE = &1900` | **`*EXEC` writes here** and so does closing an exec file, so a game living here must boot by `*RUN`. Acorn-DFS-specific either way: put code as high as you can afford |

Measured: Paradroid Layers 3, 11e, 13 (2026-08 to 2026-08-31), jsbeeb; Edge Layer 2 onward.
[Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md),
[Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md),
[Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md),
[Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)

- **The MOS plays your data as notes.** Hand IRQ1V back with a charset over `&0800-&08FF` and the
  MOS's 100 Hz sound driver finds its queue pointers and buffers full of bitmaps: a quiet, rising
  sequence that a game's own mute cannot touch (chip read CH0 att 14, CH1 att 13, periods falling
  401 -> 146 -> 95). Zeroing `&0800-&087F` stopped it instantly. **Sound suppression (`OSBYTE &D2`)
  does NOT stop it**: it gates new `SOUND` commands, not a draining queue. `OSBYTE &0F, X=0` (flush
  every buffer) BEFORE uninstalling the IRQ is the fix.
  Measured: 2026-08-26, jsbeeb. [Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md)
- **The MOS's 100 Hz IRQ writes `&0800-&08FF` while it owns the machine**, so a compressed stream
  staged there at boot is corrupted mid-decode: one byte changed sends the depacker off a wrong
  offset (542 wrong bytes across the credits, found by diffing the depacked screen, not by looking
  at it). `&1100` is the safe staging address.
  Measured: 2026-08-30, jsbeeb. [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **`VDU 22` clears `&3000-&7FFF`**, what the OS thinks is its screen, so data loaded above `&3000`
  is wiped before it can be read; it also re-enables R8 and the cursor. **The same goes for
  CODE**: a `*RUN` image loaded before the boot's mode change loses everything at or above
  `&3000` before it is ever executed, so the code ceiling is `&3000` even on a machine whose
  screen ends up in shadow. 1942 found it by not booting, with no diagnostic, because the code
  that would have raised one had been erased (`BUGS.md` #17). And on a Master the mode change
  lights the display for about five fields with whatever main RAM held: zero `&3000-&7FFF` first.
  Measured: Layer 3 (Paradroid), 2026-09-02 (Edge), jsbeeb. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md) [Edge layer-9-loader.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9-loader.md)
- **OSFILE writes a file's catalogue addresses back into its parameter block after a load**, so
  reset load/exec before every call or the second file lands wherever the first said.
  Measured: Layer 2 (2026-09-02), jsbeeb. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
  **A save writes back too**: after OSFILE with A = 0, XY+10 holds the file's length and XY+14
  its attributes in place of the start and end addresses, so a block saved twice (a scores file)
  needs them put back. A `&100`-byte save left `&100` and 0 on DFS, `&100` and `&33` on ADFS
  (the Master Reference Manual, J.11-9, says the same).
  Measured: 2026-11-17, jsbeeb 2.18.0, Super Sprint ([super-sprint-beeb](https://github.com/tom-seddon/super-sprint-beeb)). [super-sprint-beeb upstream-notes.md](https://github.com/tom-seddon/super-sprint-beeb/blob/main/docs/upstream-notes.md)
- **ADFS knows a changed floppy by its free space map's id alone** (sector 1's bytes 251-252), so a
  port that asks for a disc swap on ADFS (a save disc, a second disc) has to say `*MOUNT` or run
  it. After a swap with the motor stopped first, as a person's: a disc with another id gave error
  200, "Disc changed", to `*INFO` and `*SAVE` (but not to `*CAT`), and `*MOUNT` cleared it; a disc
  with the same id but another directory or another map went unnoticed, `*INFO` and `*CAT` giving
  the first disc's catalogue, so a write would use the first disc's map and directory on the
  second (inferred, not tried). ADFS writes a new low byte of the id on every map write (any `*SAVE`, an overwrite
  too), by timing: from `&5350`, `&91 &DA &A0 &23` with no pause between saves, `&15 &D4 &A3 &41`
  with pauses; the high byte stays. So two copies of one disc image, each written to, share an id
  about 1 time in 256, and an image's own id can't help, as every copy starts the same. The Master
  Reference Manual names the bytes and nothing more (J.10-2); its error list says 208 (J.8-3), its
  table and this measurement 200 (J.8-5).
  Measured: 2026-11-17 and 11-18, jsbeeb 2.18.0, `MasterADFS` (MOS 3.20's ADFS), Super Sprint ([super-sprint-beeb](https://github.com/tom-seddon/super-sprint-beeb)), whose
  time attack disc's merger now says to `*MOUNT` after changing discs. Not seen on real hardware or
  on the Compact's ADFS. [super-sprint-beeb upstream-notes.md](https://github.com/tom-seddon/super-sprint-beeb/blob/main/docs/upstream-notes.md)
- **DFS does not need the MOS to service interrupts, and does not need interrupts at all.** An
  8 KB, 32-sector `*LOAD` completed byte-for-byte in three configurations: IRQ1V pointed at a
  handler that only clears both VIAs' flags and returns (`TIME` unmoved, 232 interrupts through the
  null handler); interrupts masked with `SEI` across the whole call (a counter in the handler proved
  none was taken); and both of those with VSync stopped as well. The 8271 transfers on NMI, which
  none of that touches. This **replaces** the older claim that taking IRQ1V stops the MOS servicing
  the filing system, which was assumed from the fact that both ports load before the takeover and
  was never tested.
  Measured: 2026-09-09, jsbeeb-mcp 3.4.0 / jsbeeb 1.25.0, `B-DFS1.2`, MODE 7, purpose-built
  one-file disc. Load before the takeover anyway, for the reasons that do hold: DFS pages its ROM
  over `&8000`, its workspace is live until the last call returns, and loads cost whole frames.
  **But "masked" holds only while DFS 1.2 doesn't wait for the drive**: its wait loop at `&AB6C`
  is `PHP : CLI : PLP : BIT &FF : BPL` back, a one-instruction window each pass (the ESCAPE
  check). A `SEI`'d OSFILE load, or `*LOAD` through OSCLI, with the motor stopped took 136
  interrupts through IRQ1V, the first returning to `&AB6F`; the same load just after another, the
  motor running, took none. So a handler left on IRQ1V across a DFS 1.2 load has to be ready to
  run, masked or not.
  Measured: 2026-11-18, jsbeeb 2.18.0, `B-DFS1.2`, Super Sprint ([super-sprint-beeb](https://github.com/tom-seddon/super-sprint-beeb)): a counter on IRQ1V, `SEI`, the
  load, the counter and the interrupted address read after; 5K and 13K files alike.
  [super-sprint-beeb upstream-notes.md](https://github.com/tom-seddon/super-sprint-beeb/blob/main/docs/upstream-notes.md)
- **But a null IRQ1V handler is NOT the same as no handler, and on a Master it hangs.** The entry
  above is a Model B with an 8271. On a **Master 128 (MOS 3.20, Acorn 1770 DFS)** the same idea in
  the same shape does not survive, and the rule is narrower than "interrupts are not needed":

  | across a 26-sector `*LOAD` | result |
  |---|---|
  | the MOS running normally | checksum `&7B0F` |
  | `SEI` … `CLI` around the call | `&7B0F`, **byte-identical** |
  | `IRQ1V` on a **null** handler (clears both VIAs' flags, `RTI`) | **HUNG** - the MOS spinning in its service-call dispatcher at `$EE72`-`$EE9C`, `JSR $8003` round every bank |
  | `IRQ1V` on a **chaining** handler (does its work, then `JMP (old vector)`), MOS VIA state untouched | `&7B0F`, byte-identical - our code ran ~307 times, `TIME` advanced 239 cs, and the MOS wrote **35 bytes of `&0800-&08FF`** |
  | the chaining handler **+ System VIA T1's latch changed** | **HUNG**, the same `$8003` spin |
  | the chaining handler **+ T1's interrupt disabled** (IER `&40`) | **HUNG**, inside the DFS ROM at `$8673` |

  So: **either mask, or chain and change nothing.** All three in-between configurations - swallowing
  the MOS's interrupts, a changed T1 latch, T1's interrupt disabled - hung, in three different
  places. **A rupture's own T1 cadence therefore cannot run across a filing-system call.** And a
  chaining handler hands the 100 Hz tick back, so the MOS's sound driver writes `&0800-&08FF`
  again: anything of yours parked there must be saved across the call (Paradroid's own bug, and
  1942's `WAVELO`). The `SEI` run is sound - `TIME` moved 1 cs over a load taking ~150, and `P` on
  return from `OSCLI` still had I set - so the transfer really did run masked; the 1770 transfers
  on NMI, which `SEI` does not touch. **That holds for the 1770 DFS, not for ADFS**: a `SEI`'d
  OSFILE load took no interrupts on the 1770 DFS (`Master` and `B1770`, motor stopped or running),
  but 2 on ADFS (`MasterADFS`), whose wait loop at `&832A` opens the same window as DFS 1.2's
  (`PHP : CLI : PLP : BIT &CD : BNE` back), the first returning to `&832D`. The Master Reference
  Manual says it of every filing system call (J.11): the interrupt status is preserved, but
  interrupts "may be enabled during the call". So on ADFS "mask" is not an option, only "chain and
  change nothing": masking doesn't keep IRQ1V quiet there, so whatever is on it runs. (I set on
  return proves nothing either way: the window's `PLP` puts it back.)
  Measured: 2026-11-18, jsbeeb 2.18.0, Super Sprint ([super-sprint-beeb](https://github.com/tom-seddon/super-sprint-beeb)), as the B's above. [super-sprint-beeb upstream-notes.md](https://github.com/tom-seddon/super-sprint-beeb/blob/main/docs/upstream-notes.md)

  **The cost of a call, which kills the obvious workaround** of loading in chunks and servicing a
  player between them: ~15 centiseconds of fixed overhead plus ~4 a sector, so **a one-sector call
  already blocks for nine fields** (1 sector 18 cs / 9 fields; 2 / 20 / 10; 3 / 38 / 19; 26 / 120 /
  60). Chunking breaks a tune anyway and makes the load longer.

  Measured: 2026-09-13 by **1942-beeb** (`docs/note-to-kit.md`), jsbeeb via jsbeeb-mcp, Master 128
  / MOS 3.20 / Acorn 1770 DFS, MODE 7, its own disc. **1942 is a Master-only port** (its decision
  2), so this is not an excursion onto a machine it does not ship for - **it is its own target**,
  and the masked row is a Master measurement it relies on, corroborated rather than supplied by
  the kit's B run. **Not re-measured here**, and the three hangs are jsbeeb rather than hardware -
  they want a b2 or real-Master run before anything is designed against them. Nothing 1942 ships
  depends on the hangs: its stage-seam load rests on the masked row. Which MOS state machine spins is not
  chased: the dispatcher saves `&F4` and `&FE34` and calls `$8003` in every bank, so it is the
  service-call loop rather than a DFS wait. Worth bisecting which of the two VIA IFR writes does
  it (the System VIA's is the suspect), and worth re-running on `B-DFS1.2` to see whether the B
  survives by luck or by design - **that one is the kit's to do, not 1942's**: a Master-only port
  has no reason to run it, and the kit is what tells a port targeting both machines which rule
  holds where.
- **The MOS's disc code needs VSync - not reproducible on current jsbeeb.** The original: with the
  CRTC's R7 parked where VSync never fires, the second `*LOAD` hung forever in DFS's 8271 status
  poll at `&ACAE`, and bisecting the CRTC writes one at a time showed R7 was the trigger.
  Measured: Layer 3 (August 2026), jsbeeb. [Paradroid bug-map-corruption.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/bug-map-corruption.md)
  Re-tested 2026-09-09 on jsbeeb-mcp 3.4.0 / jsbeeb 1.25.0: R7 = 34 against R4 = 30 in MODE 7 stops
  VSync (System VIA IFR bit 1 never sets again across 3,000 loop iterations, against 78 interrupts
  carrying it before the change) and the same 8 KB `*LOAD` still completed. That is R7 alone in a
  full-length frame, not Paradroid's rupture shape, and a different jsbeeb; treat the hang as real
  but not yet pinned to VSync as its cause.
- **The DFS ROM is paged in at `&8000` during a filing-system call**, so a bank cannot be loaded
  at `&8000` even uncompressed; stage below and copy or unpack.
  Established: Layer 13d (2026-08), jsbeeb. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **DFS throughput is about 0.07 s a sector, plus about 0.7 s once per path for the first access
  after the drive has been idle** (motor spin-up). The same 368-byte file cost 0.181 s or 0.902 s
  depending on nothing but context; every non-first load sat in 0.046-0.091 s/sector with no
  measurable per-file overhead, so merging files buys nothing. Effective raw rate ~5.6 KB/s,
  ~14 sectors/s. **This is jsbeeb's disc model**; the port flagged that a faster reader's gain is
  only real if the model is faithful.
  Measured: 2026-08-29, jsbeeb, breakpoints on the `JSR &FFF7` sites and `elapsed_cycles`. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md)
- **OSFILE loading 21K on the emulated 1770 DFS takes ~130 fields**, with the PC sitting in the DFS
  NMI routine at `&0D50` for most of it. That is not a crash.
  Measured: 2026-09-02, jsbeeb (Master). [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)
- **beebasm lays files on the disc in SAVE order**, which put `!BOOT` and the main executable
  physically last; every boot read the end of the disc and seeked back to track 0. Reordering into
  boot access order was the whole of a 6.01M -> 4.33M cycle saving on the first boot phase.
  Measured: 2026-08-21, jsbeeb. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md)
- **While `!BOOT` is being EXECed, INKEY and OSRDCH read the exec stream, not the keyboard.** An
  intro's INKEY(0) consumed the `*` of the next `*RUN` line. Use the `OSBYTE &7A` keyboard scan for
  "any key". A program that `*TAPE`s must close the exec file first.
  Measured: 2026-08-26 and 2026-08-29, jsbeeb. [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **`*FX 4,1` stops the cursor keys doing cursor editing; `*FX 229,1` stops BASIC eating ESCAPE**
  when measuring keys from a BASIC session.
  Measured: Layer 3 (Paradroid), 2026-09-06 (Edge). [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md) [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **`*TYPE <file>` prints a text file at any prompt, and needs no language ROM**: it is the
  filing system's own command, through OSASCI. That is what makes the build stamp worth keeping
  as a disc file (`INFO`) rather than only as a boot message - the disc can be asked what it is
  a week later. Works on DFS 1.20 and the Master's 1770 DFS; a boot that `*TYPE`s it costs one
  line of `!BOOT` and the sector `INFO` occupies.
  Measured: 2026-09-11, jsbeeb `B-DFS1.2` and `Master` - the kit template's dev disc, typed at
  the BASIC prompt and again from its `!BOOT`. [Paradroid b5ffa94](https://github.com/kieranhj/paradroid-beeb/blob/main/src/main.asm)
- **A filing system may hook `OSBYTE`, `OSWORD` and the vectors, and expects its workspace intact
  when it does.** Paradroid buried the workspace and then called `OSBYTE 229` per game start,
  `OSBYTE &0F` at the game over and `OSBYTE 19` at every rupture align, with no `OSBYTE 140`
  anywhere: fine on Acorn's DFS, which hooks none of them, and **it hung at the deck plan on an
  Opus 1770 with DDOS 3.45**. That is the only real-hardware evidence either way, and it is why
  `OSBYTE 140` is not optional for a game that calls the OS at all.
  Reported: 2026-09-13, hexwab, real hardware. [Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md)
- **`*EXEC` writes into `&1100-&1900`, and so does CLOSING an exec file.** A game running there -
  Paradroid at `&1100`, the kit's template higher at `&1900` - survives only because `*LOAD`, and
  `*RUN` which is `*LOAD` plus a jump, never touch the buffer area. Adding `OSBYTE 140` to
  Paradroid's boot hung the `*EXEC`-booted dev disc dead: black screen, CPU inside the DNFS ROM at
  `&ACB1` with `ROMSEL` 14, while the `*RUN` release disc was fine. Putting `OSBYTE 119` in front
  to close the exec file politely hung identically - the close is itself a write into the region
  it was meant to make safe. **Boot by `*RUN`** (`lib/boot_stamp.6502` builds only that shape).
  Measured: 2026-09-13, jsbeeb `B-DFS1.2`. [Paradroid 61500a8](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md)
- **Nothing guarantees filing-system workspace stops at `&1900`.** `&1900` is Acorn DFS's `PAGE`
  on a Model B; another filing system's OSHWM can be higher (and MMFS in sideways RAM puts it
  *lower*, at `&0E00`). hexwab: *"The safe thing to do is put our code as high as you can; read
  OSHWM to know which workspace regions to save."* Neither port checks, and neither does the kit -
  reading OSHWM at boot and refusing loudly, the way `swram_probe.6502` refuses too few banks, is
  the cheap guard and is **not built yet**.
  hexwab, 2026-09-13, paradroid-beeb #18. Not measured.
- **DFS filenames are seven characters.**
  [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **The DFS catalogue holds 31 files, and on a big port that binds before the sector count.**
  1942's release disc ran 758 of 800 sectors and 31 of 31 entries. Pack per-level data as
  fixed-size chunks of ONE file (a 7-sector chunk a stage) and put small fixed-address pieces
  inside another file at known offsets. **With Baron, the count that binds is Baron's raw image**
  - it writes a DFS file per section - not the final disc.
  Measured: 2026-09-24 to 10-15. 1942-beeb (private) decisions 87, 116, 138, 161.
- **A Model B's DFS hangs loading a `!BOOT` at `&0E00`**: its workspace is `&0E00-&18FF`. A
  machine check in `!BOOT` (OSBYTE 0, X=1: 3 is a Master 128, 5 a Compact) must therefore be a
  small stub loaded HIGH (1942: `&5000`) that copies the real image down and jumps in on the
  machines it accepts, and prints a message and returns to BASIC, the DFS intact, on the others.
  Measured: 2026-10-19, jsbeeb `B-DFS1.2` and `B1770` (hung without the stub, message with it),
  Master (boots). 1942-beeb (private) `tools/make_disc.py` `model_stub()`. **Re-measured by the
  kit 2026-10-25, jsbeeb 2.10.2**: a plain `!BOOT` at `&0E00` hangs both Bs inside the DFS (PC
  `&DC5D` on B-DFS1.2, `&8E14` on B1770); the stub at `&5000` prints its message on both with
  BASIC still answering, and the Master runs the game. The stub is `py/beeb_port_kit/dfs.py`
  `model_stub()`, its test `lib/test/model_stub_test.mjs`.

### What the MOS costs a game that keeps it (MOS 3.20)

- **The 100 Hz tick takes about 16% of the CPU in play**: in Stryker's Run's original, 3,240
  cycles a tick, mostly the sound queues and envelopes (6.8% of all cycles) and, while any key is
  held, a full keyboard-matrix scan every tick (6.3%). **The tick re-enables interrupts** (`CLI` at
  `&E720` around its sound processing), so interrupts nest: a profiler must keep a stack and charge
  each its own cycles. The whole interrupt budget was 21.0% of the CPU, 10.6% once the game owned
  vsync and the MOS kept only the tick (decision 14), 2.2% once the game's own 50 Hz sound driver
  replaced the MOS's (decision 25).
  Measured: 2026-10-16, jsbeeb 2.5.0 (`tools/irqprofile.mjs`, frames 4000-5000). [strykers-run docs/step2-layer1.md](https://github.com/kieranhj/strykers-run/blob/main/docs/step2-layer1.md)
- **MOS 1.20 and MOS 3.20 write the same SN76489 bytes in the same ticks** for the same SOUND and
  ENVELOPE blocks: Stryker's Run's 8 effects fired from BASIC on jsbeeb's `B-DFS1.2` and Master,
  and in the game on the Master. A capture made on one fits the other.
  Measured: 2026-10-25, jsbeeb 2.10.2 (`template/tools/sfxcapture.mjs`).
- **An interrupt the MOS does not recognise is offered to every paged ROM** (service call 5,
  `&EE72`) before IRQ2V: a User VIA T1 palette split cost 1,165 cycles a field that way. Service
  your own timers and RTI yourself; never chain them.
  Measured: 2026-10-16, jsbeeb 2.5.0. [strykers-run decision 15](https://github.com/kieranhj/strykers-run/blob/main/docs/decisions.md)
- **Replacing a MOS call means returning everything it returns, documented or not.** MOS 3.20's
  OSBYTE 19 falls out of its wait through `LDY &0301,X : LDA &0300,X : TAX` (`&F0FF`), and the
  original game kept Y from it across a screen clear; a field-counter wait that kept Y put the game
  over text on the wrong screen.
  Measured: 2026-10-16, jsbeeb 2.5.0. [strykers-run BUGS.md #5](https://github.com/kieranhj/strykers-run/blob/main/BUGS.md)
- **Paged ROMs 9 and 13 read `&0DF0-&0DFF` on a front end the MOS still runs** (Master, MOS 3.20,
  with the DFS and the ROMs jsbeeb's Master carries): a game using that page in play saves and
  restores it around play. **`&0982-&0CFF` (a `!BOOT` and loader's pages) and the filing system's
  zero page `&BC`/`&BD` were measured free in play** by watches over every phase, front end, deaths
  and the whole world included.
  Measured: 2026-10-18 to 10-22, jsbeeb (`tools/zpwatch.mjs` and RAM watches). [strykers-run BUGS.md #12](https://github.com/kieranhj/strykers-run/blob/main/BUGS.md), decisions 59, 67

### BREAK that clears RAM (MOS 3.20)

- **`*FX 200,2` is not enough in a game that runs with VIA interrupts enabled.** MOS 3.20's reset
  (read off `&8046`) clears `&0000-&DFFF`, HAZEL and shadow only if the System VIA's IER reads 0
  or `(&0258 >> 1) = 1`, i.e. `&0258` is 2 or 3. In play the IER is not 0 (`&C2` in 1942), and a
  game that reuses `&0258` (the MOS's low RAM is fair game once the IRQ is yours) loses the
  setting too. **Fix: the BREAK intercept.** `*FX 247` arms a `JMP` at `&0287-&0289` that the MOS
  runs on BREAK; point it at seven bytes that store 2 at `&0258` and `JMP (&FFFC)`, and the second
  reset pass clears. **Nothing may live in `&0287-&0289`** - 1942 put two variables at `&0288` and
  the intercept read `JMP &005D` in play (`BUGS.md` #92, found on real hardware at rc4). A tune
  or title that runs with IER 0 clears anyway.
  Measured: 2026-10-18/19, jsbeeb Master (MOS 3.20) - a soft BREAK in `tools/measure_break.mjs`
  became a hard one - and KC's real Master (rc4). 1942-beeb (private) `src/main.6502` `brk_clear`.
  **Re-measured by the kit 2026-10-25, jsbeeb 2.10.2 Master, IER `&53`** (`lib/break.6502`,
  `lib/test/break_test.mjs`): no `*FX 200` keeps RAM; `*FX 200,2` clears it; `*FX 200,2` then
  `&0258` = 0 keeps it; `brk_arm` then `&0258` = 0 clears it again. The clear also zeroes `&0287`,
  so the intercept must be re-armed by the next boot. The `&8046` reading itself was not
  re-disassembled; the rule is confirmed by behaviour.
- **phX's form of the intercept, and how it was lost on a real Master.** phX (decision 59) drops
  `*FX 200,2` altogether: `*FX 247-249` point the intercept at 8 bytes at `&0D20` that clear the
  System VIA's IER and restart the reset, so the MOS takes every BREAK for a power-on (a soft BREAK
  needed the MOS's HAZEL workspace `&DE00-&DFFF`, the DFS's, page `&0D` and `&0258` back - measured
  in jsbeeb by restoring regions from a cold machine). On KC's Master a BREAK then left the DFS
  unselectable: one of phX's overlays, copied into page 2, overwrote the `JMP` at `&0287` 196
  fields in, so every later BREAK was soft. **Its SHIFT+BREAK check passed throughout**, because
  SHIFT+BREAK reboots the disc either way: test a PLAIN BREAK, at many points of the run (phX's
  `tools/verify_break_plain.mjs`, the kit's `template/tools/verify_break_plain.mjs`: eight, the banner and `*CAT` after each).
  Measured: 2026-11-15/16, jsbeeb Master and KC's real Master. `phX/docs/decisions.md` 59,
  `phX/docs/hwtest.md` "B7".

### MOS low RAM a game that owns IRQ1V and the NMI may use (Master, MOS 3.20)

- **Measured unwritten through a whole driven game, and not read by a soft BREAK**: `&0100-&01BF`
  (the stack peaked 41 bytes deep, at `&01D7`), `&0200-&0217` except `IRQ1V`, `&0220-&027F`,
  `&028A-&029F`, `&02B0-&03FF`, `&0D9F-&0DFF`, and zero page `&A0-&A7` (the MOS's NMI-owner
  workspace) once `OSBYTE 140` has given you the NMI. **What BREAK reads**: `&0218-&021F`,
  `&0280-&0287` and `&02A0-&02AF`, found by filling each block with four patterns, pressing
  BREAK and requiring the MOS banner and `*FX 0`'s `OS 3.20` (with `&0287-&0289` taken by the
  intercept above if you use it). **Until IRQ1V is yours the MOS's 100 Hz IRQ writes
  `&02B1-&02BE`** - a measurement taken after the boot cannot see that, so unpack into those pages
  after the takeover. **While the MOS still owns IRQ1V it writes 27 bytes in `&0240-&02CD`**
  (`&02B6-&02BE` among them) under a program that only spins (kit, 2026-10-25, jsbeeb 2.10.2).
  `lib/test/range_free.mjs` is the instrument, with the game-driving as a module the port supplies.
  Measured: 2026-10-07, jsbeeb Master; 1942-beeb (private) `tools/measure_lowram.mjs`,
  `tools/measure_break.mjs`, decision 141 L2. Not measured on hardware or on MOS 3.5 (1942, which
  uses these pages, plays on a real Master 128).
- **phX's use, after `*FX 140` with its own NMI and IRQ, played on KC's real Master**: the zero
  page all its own but `&A0` (its 1770 NMI's), `&F4` (ROMSHAD, written with ROMSEL always) and
  `&FC` (the IRQ's saved A) - the MOS's `&E0-&FF` included; and `&0D40-&0D9E` of the NMI page for
  overlay code (its NMI routine at `&0D00`, the BREAK intercept at `&0D20`). HAZEL stays paged for
  the whole run, as 1942's. `phX/docs/memory-map.md`, `phX/CLAUDE.md`.

### Driving the 1770 yourself (Master)

The driver is `lib/qdisc.6502`, `qdisc_init.6502`, `qdload.6502` and `qdload_init.6502` (after
scarybeasts' quicdisc; `lib/README.md`). Its test `lib/test/qdisc_test.mjs`, kit 2026-11-18 on
jsbeeb 2.10.2 (the NMI keeping A on the stack, from phX): 164 reads covering every track of both
sides of a patterned double-sided disc, 0 bytes wrong, 0 sentinels moved with a seek before every
read; **36.4 cycles a byte in the NMI** (35.4 on 2026-10-25, before the `PHA`); **a whole-track read
506,810 cycles, a one-track seek 12,151** (2026-10-25). jsbeeb's Master CMOS is `FDRIVE 0`
(byte 11 reads `&25`), so only real hardware exercises the other step rates.

- **A busy 1770 silently ignores a command.** Wait for the status register's busy bit to clear
  before EVERY command, including a FORCE INTERRUPT you think is harmless.
- **On the Master's board the NMI line is DRQ OR INTRQ**, so a SEEK or RESTORE's completion
  raises an NMI as well as every data byte: a byte-store NMI routine left armed between reads
  stores a junk byte at its pointer. Disarm it (first byte `RTI`) between transfers; read the
  status to clear INTRQ.
- **Take the drive and the step rate from the machine, not from a constant.** Before `*FX 140`,
  ask the DFS for the current drive (OSGBPB 5) and read `*CONFIGURE FDRIVE` from CMOS byte 11,
  bits 1-0. **Those bits mean 6/12/20/30 ms on a 1770 but 6/12/2/3 ms on a 1772**, so a driver
  that patches them straight into its commands steps too fast on a 1772 board: clamp 2 and 3 to
  12 ms (`&x1`). 1942 read drive 0 at 6 ms always - right on jsbeeb and a Gotek (which takes any
  rate), a hang on a real drive 0 and garbage on drive 1.
  Measured: 2026-10-11, KC's real Master and drive; the 1772 clamp from scarybeasts, 2026-10-16.
  1942-beeb (private) `BUGS.md` #85, `src/qdcfg.6502`.
- **A read command with E set (`&94`) settles the head 15-30 ms on a REAL 1770, every time,
  motor running or not.** A seam that pays it once a load is invisible; background reads that
  paid it on every sector came late. Issue `&90` (no E) and settle only after a seek. **jsbeeb up
  to 2.3.x settles only after a spin-up**, so no emulator oracle saw it; jsbeeb PR #1226 models
  it, and a harness can emulate it on older versions by adding the delay.
  Measured: 2026-10-10, KC's real Master (`-BgDiag` build). 1942-beeb (private) decision 154,
  `src/bgread.6502`.
  **jsbeeb 2.10.2 does settle: 30 ms on every command with E**, and it skews each track ~3
  sectors on the last (phX, MEASURED), so a loader cannot guess where sector 0 is - phX reads an
  ID after each seek. Its track costs ~12.7 fields on 2.10.2 (the step, a READ ADDRESS with E -
  36-38 ms to the next ID - and a revolution plus a sector). jsbeeb main 2.22.1 reworked the
  1770's timings (#1860); what that does to the settle and the skew is not recorded.
  `phX/CLAUDE.md` Traps, `phX/docs/hwtest.md` "B3".
- **A real 1770 raises READ ADDRESS's INTRQ almost at once after the sixth ID byte**, and jsbeeb
  2.10.2 ~96 us later (94.5 us mean over 32 timed after the sixth DRQ). Because the NMI line is
  DRQ OR INTRQ and the NMI is edge-triggered, an INTRQ that rises while DRQ is still up makes no
  new edge, and one taken by a byte routine still armed is never acknowledged: no NMI comes again.
  phX's first published WIP stopped on its loading card that way on KC's Master, Gotek and real
  floppy alike, while stock jsbeeb loaded it (a jsbeeb patched to raise that INTRQ 4-32 us after
  the sixth byte reproduced the hang; 48 us and later loaded). **Never wait on READ ADDRESS's INTRQ: in the sixth byte's
  NMI, disarm the routine and look at BUSY**; if the command is over, read the status and take the
  next step there. The jsbeeb maintainer's Master, timed by phX's 1770 timing disc for jsbeeb
  #1850/#1852 (FM, from the last byte's DRQ to INTRQ): **READ ADDRESS 33.0 us, READ SECTOR 168,
  WRITE SECTOR 360**; jsbeeb main read 33 / 167-168 / 360-361 on it (2026-11-15). MFM is not
  settled here.
  Measured: 2026-11-15, KC's real Master (a diagnostic disc's readout), jsbeeb 2.10.2 and 2.21.1.
  `phX/docs/hwtest.md` "B7" and "F", `phX/docs/done.md`.
- **Nested NMIs happen, so the NMI routine keeps A on the stack.** A late INTRQ NMI can nest in the
  byte routine: one that saved A in zero page (`&A0`) had it overwritten, and jsbeeb, with its
  READ ADDRESS INTRQ forced to 20 us, died at the next part's entry; and a nested NMI taken as a
  seventh byte stores it past the ID's six (phX puts the byte it lands on back). A chain handler
  entered straight by `JMP` must push A itself.
  Measured: 2026-11-15, jsbeeb with the INTRQ forced early (the real-Master symptom being the hang
  above). `phX/docs/hwtest.md` "B7", `phX/CLAUDE.md` Traps.
- **A disc loader that runs while a demo plays** (phX, every window byte-exact on jsbeeb 2.10.2
  and 2.21.1 and loading on KC's Master): a READ ADDRESS after each seek, then the track in two
  read commands, the second started in the gap before sector 0's ID; each next command issued from
  the NMI chain, because **an IRQ longer than that gap costs a revolution** (a 5K-cycle draw in a
  window did); a warm-up seek about 40 fields before each window; a watchdog over every step (40
  idle fields: seek the track again); reads only behind static screens. A double-sided `.dsd`
  carries side 1 on from the cylinder where side 0's files end.
  `phX/CLAUDE.md`, `phX/docs/hwtest.md` "B3", "B4", "B7", `phX/docs/decisions.md` 32, 58,
  `phX/docs/memory-map.md`.
- **A non-blocking sector reader costs ~35-36 cycles a byte in its NMI routine** and lets play run
  on: 1942 reads one sector a 25 Hz tick during play, walking each track with a coprime skip,
  copying via a fixed staging page because the NMI's target must not move under a ROMSEL or
  ACCCON write. Keep the motor spinning into a load you know is coming (a same-track seek) and
  the spin-up is gone: a set load held the picture 2.87 M cycles against the DFS's 6.75 M.
  Measured: 2026-09-24 to 10-11, jsbeeb (`tools/verify_qdisc.mjs`: every track of both sides
  byte-exact) and real hardware. 1942-beeb (private) decisions 116, 153, 154.

---

## 7. Keyboard internal key numbers

- **Internal key numbers are measured, never recalled.** The scan form is `A%=121:X%=16:Y%=0`
  (OSBYTE 121 scanning from key 16) in a BASIC loop with the key held, proved against a number the
  port already had (Z = 97) before it was trusted. **The MOS scan will not report keys 0-2** (SHIFT,
  CTRL), and `OSBYTE &7A` starts at 16 for the same reason; those were measured through INKEY and
  calibrated on a known key: **internal = (-INKEY) - 1** (Z is INKEY -98, internal 97). Paradroid
  derives the same thing as `INKEY byte EOR &FF`.
  Measured: 2026-09-06 (Edge, jsbeeb Master 128); Paradroid's table agrees on every key and is the
  cross-check, not the source. [Edge layer-9h-keyredef.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9h-keyredef.md) [Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md)

| Key | Internal | Key | Internal | Key | Internal | Key | Internal |
|---|---|---|---|---|---|---|---|
| A | 65 | K | 70 | U | 53 | UP | 57 |
| B | 100 | L | 86 | V | 99 | DOWN | 41 |
| C | 82 | M | 101 | W | 33 | LEFT | 25 |
| D | 50 | N | 85 | X | 66 | RIGHT | 121 |
| E | 34 | O | 54 | Y | 68 | SHIFT | 0 |
| F | 67 | P | 55 | Z | 97 | CTRL | 1 |
| G | 83 | Q | 16 | `/` | 104 | RETURN | 73 |
| H | 84 | R | 51 | `:` | 72 | SPACE | 98 |
| I | 37 | S | 81 | | | ESCAPE | 112 |
| J | 69 | T | 35 | | | | |

INKEY (negative) codes confirmed in Paradroid's Layer 3 through `OSBYTE &81`: Z -98, X -67,
K -71, M -102, UP -58, DOWN -42; CTRL is INKEY -2 (`KEY_CTRL = &FE`).
[Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md),
[Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md)

- **`OSBYTE &7A`'s no-key return is documented as X = 0 (NAUG) but the MOS in jsbeeb returns
  `&FF`**; treat both as idle.
  Measured: 2026-08-26, jsbeeb. [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **Edge-triggered keys must not block waiting for release** where two can be held together, or the
  loop deadlocks swallowing the press.
  Measured: Layer 3, jsbeeb. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)

---

## 8. 6502 cycle facts and measured timing constants

- **A taken branch costs one cycle more when its target is on another page** from the
  instruction after the branch (3 cycles becomes 4), and an indexed read (`abs,X`, `abs,Y`,
  `(zp),Y`) that crosses a page costs one more too. So moving code moves cycles, with no
  instruction changed - which matters in a raster loop or an interrupt with a timed write.
  `python tools/listing.py pages build/game.lst` lists every page-crossing branch in a Baron
  build, by section (`all` lists every branch); the template has 4 of 34, three of them in
  `rupture.6502` (2026-10-06). After beebgame's `tools/pagecheck.py`, whose engine places hot
  code with `PAD` and asserts its hot branches with `SAMEPAGE`; in Baron that is
  `ASSERT HI(branch_end) = HI(target)`. Edge Grinder's BANK1 review is the case in point: its
  credit raster's `ttl_pal` loads cross a page today, and moving them moves the bars.
  Established: the 6502 cycle tables.
- **`LDA abs` is 4 cycles and `LDA zp` is 3, but `LDA abs,X` and `LDA zp,X` are both 4.** Zero page
  went to scalars; indexed tables gained nothing by moving.
  Established: RAM pass (2026-08-25), from the cycle tables, worth knowing before costing a
  zero-page change. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **`LDX zp,Y` is a legal mode**, one byte shorter and a cycle cheaper than `LDX abs,Y`; and
  `ldx zpaddr` is the same two bytes `ldx #imm` was, so moving a constant table into zero page can
  cost nothing at its call sites.
  Established: 2026-09-06, from the listing. [Edge layer-9h-keyredef.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9h-keyredef.md)
- **IRQ latency swings by more than a few cycles**: the 6502 finishes the instruction it is on, and
  a `SEI` window in the foreground (17 cycles in Paradroid's `SetCRTCStart`) adds to it. A CRTC write
  with 3-7 cycles of margin to the end of horizontal blanking overran intermittently and showed a
  character of the next row in the bottom-left corner.
  Measured: 2026-09-06, jsbeeb, phase of the `STA CRTC_DATA` against a `run_frames` anchor,
  differenced mod 128. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **Self-modified base addresses argue against unrolling**: unrolling by eight multiplies the
  addresses that have to be patched, not the loop overhead saved (about 64 cycles a row against 24
  saved). Count the patches first.
  Measured: 2026-09-04, jsbeeb (`scroll_frame` 5,951 us -> 5,106 us by deleting a pass instead). [Edge performance.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/performance.md)

- **Page-crossing indexed reads add up over a whole program.** Stryker's Run's main block slid
  824 bytes and the game got 165 cycles a pass slower with no instruction changed; tables re-laid by
  a per-read count of every indexed access (base and effective address, so each layout's crossings
  can be computed) gave 15.6 cycles a pass back instead. A grind round's byte savings that slid a
  hot branch across a page lost 20-60 cycles a pass.
  Measured: 2026-10-18, jsbeeb 2.5.0 (`tools/passbench.mjs`). [strykers-run decision 40](https://github.com/kieranhj/strykers-run/blob/main/docs/decisions.md), [docs/grind/README.md](https://github.com/kieranhj/strykers-run/blob/main/docs/grind/README.md)

### Measured timing constants

| Quantity | Value | Measured |
|---|---|---|
| One scanline | **128 CPU cycles at 2 MHz** (64 us), not 64 cycles | 2026-08-15, corrected a wrong earlier figure |
| One field | 312 scanlines, **39,936 cycles** | 1,000 fields in 39,936,000 cycles, Layer 3 |
| One 25 Hz pass (two fields) | 79,872 cycles | 128 passes in 10,223,616 cycles |
| MODE 1 scanline | display is cycles 0-79, blanking 80-127 | 2026-09-06 |
| MODE 1 blanking window | ~24 us to land a CRTC write in | Layer 3 |
| T1 tick | 1 MHz; `SL = 64` ticks a scanline | 2026-09-02 |
| A 25 Hz frame in T1 terms | 39,936 us | |

[Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md),
[Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md),
[Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)

### The two ruptures' T1 constants

| Port | Constant | Value | What it gives |
|---|---|---|---|
| Paradroid (three cycles, MODE 1) | `T1_I1` | `(84 + FRAME_DROP_ROWS * 8) * SL - 2 + T1_TUNE` | VSync handler to fire 1; VSync and this move together |
| Paradroid | `T1_TUNE` | `-4 * SL - 32` (was `-22`) | `-4 * SL` for the ~4-scanline CA1 service latency; the sub-scanline part centres fires 2 and 3 in blanking (writes at cycles ~93-99 of 128, 29 cycles of margin, against 116-124 before) |
| Edge Grinder (two cycles, MODE 2) | `T1_I1` | `56*SL - 4*SL - 2` | VSync handler to fire 1 = 6,802 cycles = 53.1 scanlines |
| Edge Grinder | `T1_I2` | `40*SL - 2` | fire 1 to fire 2 = 5,122 cycles = 40.0 scanlines |

Measured: Paradroid Layer 3 and 2026-09-06 (jsbeeb, breakpoint bisection and the `T1_PROBE`
screenshot method); Edge 2026-09-02 (jsbeeb, breakpoints on the two handlers and
`elapsed_cycles`). **Take the phase from the emulator, not from the arithmetic**: the phase is a
property of the whole IRQ path and drifted ~6 us later than the calibration as the handler changed.
[Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md),
[Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md),
[Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)

- **Erring late on the top edge is harmless; erring early shows content from the bottom of the
  window at the top.** Bias late if in doubt.
  Measured: Layer 3, jsbeeb and b-em. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **VSync quantises a step to whole frames**: a redraw a few thousand cycles over the line costs a
  whole extra frame, so a small optimisation can move nothing and the next one everything.
  Measured: Layer 3, jsbeeb (vertical scroll 4 -> 5 -> 10 steps in 10 frames). [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **A phase maximum includes any interrupt that landed inside it.** With six interrupts a frame, a
  644-cycle phase showed a 3,632-cycle maximum. Take worst cases from maxima and typical costs from a
  single-frame sample.
  Measured: 2026-09-04, jsbeeb. [Edge performance.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/performance.md)

### A CPC demo's T1 fires (Isometrikum, MODE 2, R1 = 96)

- **A fire's first CRTC write lands 4 lines after its nominal line** with no correction (the CA1
  flag's timing, the IRQ path, the slide); `T1_SYNC_TUNE = -3*SL`, applied to the next field, puts
  every write 1 line + 5 characters after its line. Fire 0's R4 at 3:9 in 6,384 of 6,399 fields,
  fire 1's at 49:9 in 6,383; the rest up to 54 characters late, each because a bass interrupt was
  already running.
  Measured: 2026-11-07, jsbeeb. isometrikum `docs/layer-3-display.md`, `src/display.6502`
- **A stable-raster NOP slide of 80 us holds one write position in 2,994 of 2,999 fields; 64 us
  splits the writes between two positions 2 cycles apart.** Page-aligned (`ASSERT HI(slide) =
  HI(slide_end)`), entered by a self-modified low byte from `loaded - T1CL`. Only worth it where a
  write window is narrow: Square Roots' windows were whole 512 us rows and the slide was removed.
  Measured: 2026-11-07 (Isometrikum) and 2026-11-08 (Square Roots), jsbeeb.
- **A CPC frame need not be 312 lines.** Square Roots' is 304 (2,127,627 lines in 7,000 fields,
  51.4 Hz, measured on the Python CPC `cpcrun.py`); the BBC runs it as R4 = 37 with a T1 field of 19,456 us
  (304 x 64), and 312 would make the demo 2.7% slower. A harness counting jsbeeb's frames drifts
  against such a frame (gotchas class 5).
  Measured: 2026-11-08, jsbeeb and cpcrun. square-roots `docs/layer-2-music.md`, `docs/layer-3-display.md`
- **Re-arming T1 from a constant drifts; chaining its latch does not.** A fire-0 restart drifted
  70 us a field; each fire loading the latch for the next interval, T1 locked once at install, held.
  Measured: 2026-11-08, jsbeeb. square-roots `docs/layer-3-display.md`

### The software bass under raster fires

- **The User VIA T1 bass toggle is only as punctual as the interrupts in front of it.**
  Isometrikum's VSync music costs 2,337 cycles a field (5.9%), the bass 1.95 interrupts a field at
  152 cycles. Toggles within 8 cycles of the period: 85.5% with two fires, 77.5% with five, worst
  +-4,700 cycles; Square Roots' 69% (worst +-3,500) once its world work ran in the main loop. Letting
  the bass nest (CLI after each fire's CRTC writes) is the unbuilt cure.
  Measured: 2026-11-07/08, jsbeeb (`verify_music.mjs`'s toggles line). isometrikum
  `docs/layer-2-music.md`, square-roots `PLAN.md`

### A whole demo on one cadence, and the SN from an AY (phX, Master)

- **One T1 chain, two latches, a 0-14-cycle slide, for a 10-minute demo**: phX's draw is entered
  at the same beam position (C0 0) every field of 16,302 (the boot's black, every part, the
  restart), every field 39,936 cycles, VSync once a field; only fields with disc NMIs enter late
  (0-35 cycles behind the card, 0-67 in all four windows), because an NMI (35 cycles a byte) can
  delay the IRQ beyond what the slide absorbs - so a part whose draw is line-exact must not run
  while the disc loads. Measured: 2026-11-15, jsbeeb (`verify_frame.mjs`). `phX/docs/design-backbone.md`
  "B3 built", "B4 built", §4.4.
- **AY to SN with no software bass** (phX decision 4: nothing may interrupt a cycle-counted
  line): the bass is SN periodic noise clocked by tone 2, which plays at **N / 15** - so close AY
  periods collapse (13 and 14 both give 2) and an arpeggio there goes flat. Which AY channel is
  the bass changes **within** a tune (decision 65: choose it by section, not by tune). The SN
  write in the tick is **32 cycles a byte** with the next byte read while WE is low (19 cycles
  low, data set 4 cycles before WE falls) - jsbeeb; whether a real SN wants WE held longer is not
  measured. `phX/docs/layer-2-music.md`, `phX/docs/design-backbone.md`.

---

## 9. ZX0, ZX02 and Shrinkler compression

- **ZX02 is the one to use on a 6502, and it is not close.** Daniel Serpell's 6502-tuned fork of
  ZX0: the depacker is 131 bytes against ZX0's 257 and decodes at 53.9 cycles per output byte
  against 115.4 - 2.14x - for +0.11% on the packed size. Per file the ratio loss is under 1%
  except on data that is almost all one repeated run (ZX02's gamma codes are capped at 8 bits),
  where a near-empty 2,560-byte panel went 67 -> 79 bytes. Both upstream READMEs claim ZX02 wins
  on ratio as well; over this corpus it does not, it loses slightly.
  Measured: 2026-09-07, both depackers stepped in py65 over 43 real data files from both ports
  (242,481 bytes), each decode compared with the source file byte for byte; end to end by booting
  the kit template's ZX02 disc in jsbeeb (B-DFS1.2 and Master) and reading `&4A00` back.
  [lib/zx02depack.6502](../lib/zx02depack.6502) [dmsc/zx02](https://github.com/dmsc/zx02)
- **Both formats unpack forwards; a stream may share memory with its output only while the reader stays
  ahead of the writer.** The rule of thumb "the stream must end where the output ends" is not enough:
  the required gap is a property of THIS stream, because a literal run copies 1:1 plus flag bits and
  the writer can gain locally. Walk the decode and track `max(write_index - bytes_consumed)`; for
  Paradroid's font that was 1,566 with the worst point at the very end (ZX0's closing matches consume
  almost no input). Check it every build.
  Measured: 2026-08-29, `make_disc.py`'s `in_place_delta()`, verified by boot in jsbeeb. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md)
- **A full 20K screen cannot be unpacked in place from inside the screen**: the stream's tail would
  run past `&8000`. Stage it below the screen, and split it if the staging area is small.
  Established: 2026-09-04 (Edge) and 2026-08-30 (Paradroid intro), jsbeeb. [Edge layer-9-loader.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9-loader.md) [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **Already-compressed data does not compress again.** A bank whose deck maps and character
  bitmaps were already ZX0 streams packed to 63.9%; four compiled sprite shifts of the same data
  packed to 18.5%.
  Measured: 2026-08-21. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md)
- **Compression roughly pays for a loading picture and no more** on a Master with a 1770 DFS:
  reading 37,632 bytes instead of 91,904 saved about 9 s of disc and unpacking 74,752 bytes plus
  drawing 20K cost almost all of it back (11.1 s -> 10.9 s).
  Measured: 2026-09-04, jsbeeb, `*RUN` to `install_irq`. [Edge layer-9-loader.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9-loader.md)
- **A size-optimised depacker costs about 40k cycles per 1K** on deck maps, rising on less
  compressible data.
  Measured: 2026-08-21, jsbeeb. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md)
  (The 2026-09-07 py65 figures above are higher - 118k per 1K for the same ZX0 depacker - because
  they count every cycle of the decode alone, not a load's wall clock. Compare them with each
  other, not across the two methods.)

- **Shrinkler is the smallest; it is also ~75x slower than ZX02.** Isometrikum's four streams,
  34,311 bytes: 12,271 as ZX02, 10,623 as Shrinkler (`-d -b -p -9`, raw data, no parity context).
  unShrinkler (Dudek and Fusik; `lib/unshrinkler.6502`, `PARITY=0 FAST=0`) is about 320 bytes with
  1.5K of page-aligned workspace and decodes at **~4,000 cycles a byte**: the original's 6.6K in
  13.5 s, the crunched executable in 34 s on both models. ZX02's depacker is 131 bytes at 54 cycles
  a byte. Use Shrinkler only when size is all that counts.
  Measured: 2026-11-08, py65 (the depacker against `template/tools/shrinkler.py`'s transcribed
  decoder) and jsbeeb (the boot). isometrikum `docs/crunch.md`, `tools/shrinklersrc/VENDORED.md`
- **Shrinkler's strongest preset gains nothing over `-9` on 6502 code, and merging streams barely
  pays**: one stream for everything saved ~32 bytes, LOW and PLOT folded into INIT ~25, each eaten by
  the copy code. **Repeated code packs nearly free**, so folding copies into a loop costs bytes
  (+19, +20 measured); deleting and generating at boot are what pay.
  Measured: 2026-11-08/09, isometrikum `docs/crunch.md`.
- **A run of zeros costs almost nothing packed**, so workspace and generated tables can ship as
  zeros inside the stream (the assembler still lays out their labels) and be rebuilt at boot:
  Isometrikum's `genr_*` ranges, 6,124 bytes, took the executable from 10,771 to 9,197.
  Measured: 2026-11-08, isometrikum `docs/crunch.md` round 2a.

---

## 10. beebasm (1.11) gotchas

*The kit assembles with Baron now - `lib/` and `template/` both - and five of these do not apply
to it; `docs/toolchain-baron.md` says which and what replaced them. They stay here because the
two shipping ports are beebasm projects, and because a port that goes back to beebasm meets them
again.*

- **No `IFDEF`, and a symbol defined twice is an error**, so a source file cannot carry a default
  for a command-line symbol: every invocation must pass `-D RELEASE=0` (and every other such flag)
  or assembly stops with *Symbol not defined*. A build that needs one optional flag therefore needs
  every bare invocation to pass it, which is why Paradroid's `!BOOT` wiring became a post-processor
  patch instead.
  Established: 2026-08-26 and 2026-08-29. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md) [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **beebasm writes progress and success messages to stderr.** In PowerShell under
  `$ErrorActionPreference = 'Stop'`, redirecting that stream (`2>&1`) raises `NativeCommandError` on
  a successful build. Redirect stdout alone; check the exit code. From bash, `2>&1` is fine. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md) [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **`SAVE` writes a loose host file whenever there is no disc image to put it in**, so a run
  without a working `-do` drops every SAVEd file in the working directory, and a `-do` path that
  cannot be written leaves a build that looks like it worked. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **`CLEAR` releases beebasm's overwrite check; `GUARD` is what catches an overrun.** `CLEAR A, B`
  over the range an over-long image spills into means the overrun assembles silently and corrupts
  whatever loads there at run time. Keep a `GUARD` at the top of every image. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **An undefined symbol is assembled as an absolute address in pass 1**, then errors on the size
  change in pass 2 when it turns out to be zero page. Declare zero-page slots before the code that
  uses them.
  Measured: 2026-09-04. [Edge layer-9-loader.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-9-loader.md)
- **beebasm will not `INCLUDE` inside a braced `{}` block.**
  [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **A local label inside `{}` shadows a global of the same name, silently.** `sta comp_flag` next to
  a local `.comp_flag` would have stored into code. Assembles cleanly, fails quietly. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **`SKIP` emits nothing, so a listing-based gap finder cannot tell reserved storage from padding.**
  A "739 bytes of alignment holes" claim was four `SKIP`ped tables; the genuine `ALIGN` padding was
  111 bytes, and removing it freed nothing because the next `ALIGN` padded by the same amount.
  Measured: RAM pass (2026-08-25). [Paradroid layer-13-ram-pass.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-ram-pass.md) [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **Spending one byte past an `ALIGN` pad costs 256 at a stroke**; anything assembled before the
  pad rides in it for nothing. Quote a bank's pad and tail as a pair. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **`INCLUDE` and `INCBIN` resolve from the working directory**, so the build must run from the
  project root (or from inside a vendored directory whose `PUTFILE` paths are relative to itself). [Edge layer-0-toolchain.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-0-toolchain.md) [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **The assembler works in one 64K image**: a file assembled at an address after another file's
  `SAVE` lands on the earlier file's bytes, so the order of the two is load-bearing. [Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md)
- **Constant assignments resolve in file order**, so shared constants go in the top file before the
  includes that need them. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **`TIME$` stamps the assembly time**, useful in `!BOOT` so any disc image can be dated.
  [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
- **The symbol dump**: Baron grew one on 2026-09-13 (`--symbols`, waitingforvsync/baron#5), so
  this is no longer a reason to stay on beebasm - the Baron form is
  `python -m beeb_port_kit.listing symbols build/game.symbols.json NAME`. The beebasm one: `beebasm -i src/main.asm -do build/symbols.ssd -D RELEASE=0 -d | tr ',' '\n'
  | grep "'name'"` prints every global label as `'name':decimal`, the quick way to find a variable's
  address for an emulator poke. `-do` is there only to stop the loose files. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md)
- **A mechanical change can be proved mechanical** by reducing both listings to a stream of
  (mnemonic, addressing class) and comparing, or by extracting the files from both SSD catalogues
  and comparing bytes. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md) [Edge layer-0-toolchain.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-0-toolchain.md)

---

## 11. Emulator facts

### jsbeeb (via the MCP)

- **RAM powers up zeroed.** Uninitialised state that is 0 on every emulated boot is garbage on real
  hardware and survives BREAK. It hid a white briefing and a white title in Paradroid, three times in
  two days; the test is to seed the byte before a SHIFT+BREAK autoboot, or to run something that
  writes over the area first.
  Measured: 2026-08-28 and 2026-08-30, jsbeeb. [Paradroid intro.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/intro.md)
- **`run_for_cycles` reports what it actually ran, and runs on from a breakpoint - from
  jsbeeb-mcp 3.4.0.** On 3.3.0 and earlier `cycles_run` was the count *requested*, not the count
  run (a request for 600,000 that a breakpoint stopped after 598 reported 600,000), and a run
  starting with the PC already on a breakpoint returned `cycles_run` 0 having advanced nothing.
  Both were reported from this kit on 2026-09-07 (mattgodbolt/jsbeeb-mcp#25, #26), fixed in #30
  and **released in 3.4.0 the same day**. On 3.4.0: `cycles_run` is the cycles actually executed;
  a breakpoint sets `completed` false with `stopped_reason` `breakpoint`, and the registers at
  the stop carry `elapsed_cycles`, so the second `read_registers` this kit's procedures used to
  do is no longer needed; the next call runs on from where it stopped; and a breakpoint hit
  during an earlier call that did not report it comes back first as `stopped_reason`
  `pending_breakpoint` with `cycles_run` 0.
  Breakpoints DO fire under `run_for_cycles`; an older note saying otherwise was wrong.
  **Do not step frames with `run_for_cycles`**: a frame is 40,000 cycles with interlace on (the
  MCP default) but 39,936 with it off, so a fixed cycle step drifts against the display. Use
  `run_frames`.
  Measured: 2026-08-20 (Paradroid), 2026-09-02 (Edge), 2026-09-07 (this kit, on 3.3.0), and
  **2026-09-07 on jsbeeb-mcp 3.4.0 / jsbeeb 1.25.0 through the MCP**, on this kit's own template
  on `B-DFS1.2`: with an execute breakpoint at `main_loop` (`&194E`), a request for **600,000
  cycles returned `cycles_run` 38,948**, `completed` false, `stopped_reason` `breakpoint`, the
  breakpoint identified, and the registers in the same reply carrying `elapsed_cycles` 10,038,950
  and `frame_count` 255. `elapsed_cycles` went 10,000,002 -> 10,038,950, a delta of **exactly
  38,948** - so `cycles_run` is the truth and the second `read_registers` is genuinely redundant. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md) [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)
- **`run_for_cycles` used to overrun its request after a breakpoint stop**, leaving the unspent
  budget on the CPU: a 3,993,600-cycle request once ran 4,553,339 here, and jsbeeb-mcp's author
  measured a 1,000-cycle request running 75,987 straight after a stop. It was a jsbeeb bug
  (mattgodbolt/jsbeeb#1092), **fixed in jsbeeb 1.25.0 and shipped in jsbeeb-mcp 3.4.0**
  (jsbeeb-mcp#32). Keep counting fields **from `elapsed_cycles` and never from the number
  requested** anyway - the rule cost nothing, this kit had it for a year before it had a cause,
  and it is why the overrun never corrupted a measurement.
  Measured: 2026-09-06 (this kit, on 3.3.0), 2026-09-07 (jsbeeb-mcp#30's notes), and **the fix
  measured 2026-09-07 on 3.4.0 / jsbeeb 1.25.0**: stopped on the breakpoint above, so with the PC
  sitting on it, a 1,000-cycle request ran **exactly 1,000** (`completed` true) and
  `elapsed_cycles` went 10,038,950 -> 10,039,950. Both faults gone in one call - it neither
  returned 0 having advanced nothing (#26) nor overran (#32).
- **A `run_for_cycles` snapshot can stop the CPU mid-routine**: a buffer dump caught a half-written
  strip and reported 16 differing bytes that were not a bug; an oracle redraw of >500,000 cycles was
  sampled before it finished. Idle a few frames after releasing a key; take both halves of a diff
  inside one pass with breakpoints.
  Measured: Layer 3 and 2026-08-20, jsbeeb. [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md) [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **Screenshots crop to the active display's content bounding box**, so builds are not to the same
  scale, absolute row positions move when the display start moves, and one scanline is about 2
  framebuffer pixels. Judge geometry by poked patterns, and verify against the buffer, not the
  screenshot.
  Measured: Layer 3 (Paradroid), 2026-09-02 (Edge). [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md) [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)
- **`save_state` / `restore_state` rewind memory, registers and the cycle count exactly - but
  not the keyboard.** A restore puts RAM, sideways RAM, video, sound, discs and the CPU back as
  they were, `elapsed_cycles` with them; jsbeeb's own frame counter carries on climbing, and a
  state can be restored into ANY session of the same model, including one that never loaded the
  disc. **A key held with `key_down` stays held across a restore**: restoring a state saved
  before the key, then running 50 frames, scrolled the play area exactly as if the key were
  still down - because it was. `key_up` it yourself as part of the restore - or, **from
  jsbeeb-mcp 3.4.0, `release_all_keys`**, which also drops typing left pending by an interrupted
  `type_input`. **`keyboard_state`** reports every key the machine currently sees held, with its
  matrix column and row, its name, and on a BBC its internal and INKEY numbers; check it before
  any test that assumes nothing is held (jsbeeb-mcp#33).
  Measured: 2026-09-07, jsbeeb-mcp 3.4.0. `key_down key:"X"` reported
  `{col: 2, row: 4, name: "X", internal: 66, inkey: -67}`; `keyboard_state` then listed exactly
  that key with `typing_pending: false`; `release_all_keys` reported it released. The internal
  number agrees with section 7's table, which is a free cross-check of both.
  **jsbeeb 2.0 changed `keyDown`'s TYPE, and it fails SILENTLY.** The same rework, one layer
  down. `MachineSession.keyDown` took a numeric browser `keyCode` in 1.x (16 = SHIFT, 88 =
  X); in 2.x it takes a `KeyboardEvent.code` string naming the physical key (`"ShiftLeft"`,
  `"KeyX"`). **Passing the old number to 2.x matches nothing and does not throw** - the key
  is simply never pressed. In the kit's harnesses that meant SHIFT+BREAK stopped booting the
  disc, so every counter read its power-on value and `verify_dynamic.mjs` printed
  `{"fields":0,"frames":0,"scrollIdle":0,"scrollAfterX":0}` - which reads exactly like a
  regression in the port. Diagnosed by reading `&1900` after the boot: `0d ff 00 00...`
  under 2.3.0 where 1.25.0 had the game's `a2 ff 9a a9` (`LDX #&FF : TXS`).
  Fixed 2026-09-23: `tools/jsbeeb_src.mjs` exports `keys()`, which returns the right form
  for whichever jsbeeb was resolved, and `verify_dynamic.mjs` and `probe_shot.mjs` say
  `K.SHIFT` / `K.X`. Both versions now give the documented 100 / 50 / 0 / 200. `examples/vscroll/tools/verify_vscroll.mjs` was missed - it
  passed `16` (SHIFT) and `40` (DOWN), and under 2.3.1 threw at its first `keyDown` (2026-10-06
  and 2026-10-13) - until 2026-10-21, when it took `K.SHIFT` / `K.DOWN` and passed on jsbeeb
  2.10.2 with jsbeeb 1.25.0's figures (`template/BUGS.md` #2). **An all-zero harness result is a boot that
  did not happen, not a dead game** - check `&1900` before believing it.

  The TYPE CHANGE itself is not a jsbeeb bug - it is in v2.0.0's release notes as a breaking
  change, and the note even names "anything driving jsbeeb headlessly by key code, jsbeeb-mcp
  included". The kit only met it unprepared because the harnesses resolve the highest jsbeeb in
  the npx cache and the MCP was unpinned, so the version moved on its own. Both now pinned: the
  MCP in `.mcp.json`, and since 2026-10-21 the harnesses load the jsbeeb that pin installed.
  What IS reported is the silence: `via.js`'s `set()` ends `if (!mapping) return;`, so a typo,
  a `null` or a pre-2.0 integer all press nothing and say nothing -
  [mattgodbolt/jsbeeb#1172](https://github.com/mattgodbolt/jsbeeb/issues/1172), asking it to
  throw. jsbeeb-mcp already refuses an unknown key name with the full list for the model, so
  the strictness exists one layer up. **Fixed in jsbeeb 2.3.1** (the issue closed 2026-09-23):
  `keyDown(16)` now throws `16 is a numeric key code; since 2.0 keys are named by physical
  position`, and an unknown name throws too. Seen 2026-10-06 with 2.3.1 in the npx cache. So
  silence now means 2.0-2.3.0 only, and `keys()` is still the way to write a key.

  **jsbeeb-mcp 4.0.0 (2026-09-23) renamed the key names** - the machine's own now, digits `K0`-`K9`,
  `CAPSLOCK` not `CAPS_LOCK`, no `BACKSPACE`/`QUOTE`/`EQUALS`, and an unknown name is refused with
  the full list for the model. Re-measured there: `X` gives the same col, row, internal and INKEY
  as above, so **only the names moved, not the numbers**. `skills/beeb-key-numbers` has the set.
  Measured: 2026-09-07, jsbeeb MCP 3.3.0 / jsbeeb 1.24.1, the kit's template. Save at the idle
  state; hold X; 50 frames -> `scroll` 200, `frame_count` 113. Restore -> `scroll` 0,
  `elapsed_cycles` back to its saved value to the cycle, PC and A/X/Y identical. 50 frames again
  with the key still latched -> 200 and 113 again, byte for byte. Restore, `key_up X`, 50 frames
  -> `scroll` 0. The same state restored into a second, disc-less machine and run 50 frames gave
  the same 113: **one boot can seed any number of machines**.
- **`read_memory` returns whatever bank is paged at that instant.** A sample taken inside a sprite
  draw returned bank 5's empty space, which read exactly like the player having been wiped. Check
  `&F4` first. Reading shadow RAM from the CPU side likewise follows the X bit.
  **From jsbeeb-mcp 3.4.0 you do not have to guess** (jsbeeb-mcp#35): `read_memory` and
  `save_memory` report the paging they read under - `romsel`, and `acccon` on a Master - and take
  `bank` or `shadow` to read a particular one whatever is paged in. Prefer that to reading `&F4`
  and hoping.
  Measured: 2026-09-07, jsbeeb-mcp 3.4.0, the kit's template on `B-DFS1.2`. A plain read of
  `&8000` came back with `paging: {romsel: 14}`; the same read with `bank: 12` came back
  `{romsel: 14, bank: 12}` and returned bank 12's contents, not the paged bank's.
  Measured: Layer 7 (Paradroid combat, 2026-08), 2026-09-04 (Edge titles). [Paradroid layer-7-combat.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-7-combat.md) [Edge layer-6e-titles.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-6e-titles.md)
- **jsbeeb WILL boot an unpadded SSD, and padding is not a build step.** An earlier note claimed
  it would not and blamed a hang in the DFS FDC poll at `&ACAE` on an image ending mid-track; KC
  corrected it on 2026-09-01, and the version detail came from jsbeeb's author on 2026-09-07:
  **jsbeeb stopped complaining in 1.9.0**, and **jsbeeb-mcp 3.0.0** is the first release whose
  declared dependency guarantees that fix. Anything at or past those boots a 2,304-byte image as
  happily as a 204,800-byte one.
  Measured: 2026-09-07, jsbeeb MCP (jsbeeb-mcp 3.3.0, jsbeeb 1.24.1). The kit template's
  unpadded `game.ssd` (2,304 bytes) booted on `B-DFS1.2` and `Master`: `!BOOT` EXECed, `PANEL`
  unpacked to `&4A00` byte-identical to its source, 100 fields in 100 frames, 50 loop passes in
  those, `scroll` 0 -> 200 under 50 fields of X.
  **Padding to 200K (204,800 bytes) remains a PUBLISHING convention**: a published size that
  differs from the last publish is a useful signal that the wrong file went out. `py/beeb_port_kit/dfs.py`'s
  `pad()` is there for that, and for nothing else. [Paradroid CLAUDE.md](https://github.com/kieranhj/paradroid-beeb/blob/main/CLAUDE.md) [Paradroid layer-4-player.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-4-player.md)
- **jsbeeb emulates the VideoNuLA palette** (`?&FE23=&78 : ?&FE23=&88` gives mid grey; sixteen
  distinct entries come back under logical mapping). **Its NuLA scrolling and attribute modes are
  NOT emulated.** The belief that a NuLA build could not be tested in jsbeeb is what let a
  palette-mapping mistake reach real hardware.
  Measured: 2026-09-05, jsbeeb, decision 67. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md) [Edge layer-8b-nula.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-8b-nula.md)
- **jsbeeb needs VSync for the 8271 poll - no longer true, if it ever was the cause**: with R7
  parked so VSync never fires, `*LOAD` hung at `&ACAE` (section 6), reproducing from BASIC, so it
  was not the game.
  Measured: Layer 3, jsbeeb. [Paradroid bug-map-corruption.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/bug-map-corruption.md)
  On jsbeeb-mcp 3.4.0 / jsbeeb 1.25.0 the same idea does not reproduce: with VSync confirmed dead
  (IFR bit 1 never sets) an 8 KB `*LOAD` runs to completion. See section 6 for the re-test.
  Measured: 2026-09-09, jsbeeb-mcp 3.4.0 / jsbeeb 1.25.0.
- **`frame_count` counts the CRTC's own frames, not 50 Hz ones**, which is why it climbs 14 in
  258k cycles when the CRTC is left free-running in a short shape.
  Measured: 2026-08-31. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
  **More exactly, it counts C4 = R6 matches and nothing else** (`Video.frameCount`, incremented
  where the vertical display ends, `video.js`): not VSync, not the frame's end. A field whose
  display is cut by R8 and never reaches R6 does not count, and a frame that meets R6 twice counts
  two. **The web front end decays its PAL phosphor by that count** (`web/display.js`, since 2.1.0,
  blending with "lighten"), so on bbc.xania.org a demo whose frames never reach R6 turns white as
  every pixel keeps its brightest colour - while every headless harness passes, because
  `MachineSession` has no display. A real 6845 needs no R6 match. phX's rule: every part meets C4 =
  R6 exactly once a field inside lines R8 already blanks, and its frame checks fail unless the
  count steps one a field.
  Measured: 2026-11-14, jsbeeb 2.10.2 and main 2.21.1. `phX/docs/layer-3-6845.md` "jsbeeb versions:
  the field count, and the web display's phosphor".
- **jsbeeb's `B-DFS1.2` model has eight sideways RAM banks**; a Master model has 4-7.
  Measured: 2026-08-29. [Paradroid layer-13-compatibility.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-13-compatibility.md)
- **`read_sound_state` and the SN76489 write capture are the instrument for sound**: CH0 tone 284 =
  440.1 Hz confirmed the 4 MHz chip clock and `N = 125000 / f`; a 246-cycle window between a volume
  write and a silence write showed up as a 50 Hz crackle in the capture before it was heard.
  Measured: 2026-08-21 (Paradroid), 2026-09-04 (Edge; the crackle was also heard on b2 by KC). [Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md) [Edge layer-7-music.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-7-music.md)
- **jsbeeb steps the drive head a track at a time and reads about 8.8K a second** (~230 cycles
  a byte), so disc layout matters: Baron writes files in source order, which was the reverse of
  Stryker's Run's boot, and re-laying them in load order cut its boot from 120 head steps to 32
  (12.68 s to 12.38 s). Packing the files with ZX02 shrank the disc 40% but saved only ~1 s of a
  12 s boot, the unpack costing ~60 cycles a byte written. Measured: 2026-10-24, jsbeeb 2.10.2.
  [strykers-run docs/done.md](https://github.com/kieranhj/strykers-run/blob/main/docs/done.md)
- **Where the picture is in jsbeeb's framebuffer**: x = (R0 + 1 - R2 - (R3 AND 15) / 2) x a
  character's width - 8, y = (lines - R7 x (R9 + 1)) x 2, a character 8 pixels wide at 2 MHz and 16
  at 1 MHz, a scanline two rows. Every MOS mode 0-2 and 4-5 puts it at (200, 64), 640 x 512, on the
  B and the Master; Stryker's Run's game screen at (200, 112), 640 x 400. Not valid under a rupture.
  Measured: 2026-10-25, jsbeeb 2.10.2 (`template/tools/capture.mjs`).
- **A memory watch sees a zero-page read's address but not its value**, so a liveness count by
  watch counts by address; check the source for indexed accesses that could reach the byte.
  Measured: 2026-10-18, jsbeeb 2.5.0. [strykers-run BUGS.md #12](https://github.com/kieranhj/strykers-run/blob/main/BUGS.md)
- **`B-DFS1.2` is a free NMOS checker**: its 6502 core trips on any 65C02 opcode left in a build, and
  its eight RAM banks let a harness put the game in any four (Stryker's Run's `SWR_POKE`), which is
  how a bank-select or bank-as-data bug is provoked (BUGS #16, #17).
  Measured: 2026-10-24 to 10-25, jsbeeb 2.10.2. [strykers-run docs/briefs/model-b-lite.md](https://github.com/kieranhj/strykers-run/blob/main/docs/briefs/model-b-lite.md)
- **jsbeeb's versions changed load timings**: between 2.5.0 and 2.10.x Stryker's Run's front-end
  harness's key presses, timed by frame, landed on another page. Wait on game state, not frames,
  and date every figure with the jsbeeb it ran on. [strykers-run decision 72](https://github.com/kieranhj/strykers-run/blob/main/docs/decisions.md)
- The MCP timed out on its first connection in one session and was fine after `/mcp` reconnect.
  [Edge layer-0-toolchain.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-0-toolchain.md)

- **jsbeeb 2.10's 6845 starts VSync the instant C4 = R7** (its HD6845SP model, `video.js`), so
  R7 = 0 may be written only once the last CRTC cycle is past its row 0. In Isometrikum's one-row
  case that leaves lines 310-311 and the write landed at 310:39 - the riskiest item there for real
  hardware, not yet tried on one. And a cycle's R4 must be in place before that cycle's row 0 ends,
  because the cycle after may be programmed R4 = 0.
  Measured: 2026-11-07, jsbeeb 2.10.2. isometrikum `docs/layer-3-display.md`, `CLAUDE.md` Layer 3

- **jsbeeb versions: the kit's jsbeeb facts are on the pinned 2.10.x unless an entry says
  otherwise, and jsbeeb main 2.22.x differs on a real Master's behalf.** In November 2026 the
  jsbeeb maintainer, from his own Master and phX's hardware-test reports, changed three
  things on main (2.22.1, c97b2c75): **the MA13 flip** (#1859: §1), **palette, `&FE20` and R8
  writes landing a character early** (#1868: §1, §2) and **the 1770's timings** (#1860: §6). So the
  following are **pin only** - true of 2.10.x, not of main: R8's edge and a palette write "at the
  character written" (§1, §2); MA13 fetching one byte per character (§1); READ ADDRESS's INTRQ ~96
  us after the sixth byte (§6). The 6845's counters, the one-slot RVI writes and the field length
  agree between 2.10.2 and main 2.21.1 for everything phX does. phX runs its suite on both (the pin,
  and main through `JSBEEB_SRC` pointed at a checkout's `src`) and answers a real-Master question
  on main; expected pictures can differ per version (its sine scrollers and Multi-FX carry one set
  for each). `phX/BUGS.md` header, `phX/CLAUDE.md` "Two jsbeeb".
  **Since 2026-11-27 the kit's pin is `jsbeeb-mcp@4.7.0`, jsbeeb 2.28.0**, which carries all three
  changes (read in its source: `video.js` XORs MA7 on a Master's odd raster lines and shows ULA
  writes `4 - p` texels into the character, `wd-fdc.js` raises READ ADDRESS's INTRQ half a byte
  after its last DRQ, #1852). The "pin only" facts above are now facts of jsbeeb 2.10.x, the old
  pin; entries measured on 2.10.2 keep that label. The template's suite (21 lines) and the lib
  tests (10) pass on both; what moved is in `template/docs/layer-0-toolchain.md`.
- **A real Master's RAM powers up with junk, and the junk survives BREAK** (the entry above, from
  Paradroid): phX's fix disc behaved differently on each of KC's runs (three after a BREAK, one
  from cold power-on), so its harnesses take `JUNK=seed` (every RAM junk, a soft BREAK, then the
  boot) and "nothing may read RAM it did not write" is a rule. `phX/docs/hwtest.md`
  "B7", `phX/CLAUDE.md` Traps. The cold run's own causes are not established.

### b-em, b2 and beebjit

**b-em is no longer used (KC, 2026-09-07); the second opinion is b2 or beebjit.** The b-em
observations below are kept as history. To boot a disc: beebjit `beebjit -0 game.ssd -autoboot`
(add `-master` for a Master 128, `-swram 4` per sideways RAM bank), b2 `b2 -0 game.ssd -b`
(`-c CONFIG` picks a saved machine configuration). Both from the tools' own help text, 2026-09-07.

- **b-em shows garbage on alternate frames for a displayed area below `&3000` with the shadow D bit
  set; jsbeeb displays it.** (Until 2026-11 this said "real hardware untested". A real Master reads
  HAZEL there, as jsbeeb and b2 do: §4, phX card I. b-em is the odd one out.)
  Measured: 2026-09-02, b-em (KC) and jsbeeb. [Edge layer-2-display.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-2-display.md)
- **b2 shows a misplaced (right-length, wrong-phase) field that jsbeeb does not**; it is the
  instrument for TV resync questions.
  Measured: 2026-08-31, b2 photograph. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- **b-em caught a two-scanline top-edge error that jsbeeb screenshots could not resolve.**
  Measured: Layer 3, b-em (KC). [Paradroid layer-3-scroll.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-3-scroll.md)
- **b-em has not seen the Master mid-frame bank switch or the titles' four-cycle rupture**;
  decision 17 is why that matters. [Edge layer-6e-titles.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-6e-titles.md)
- **Only b2's debug build carries an HTTP API** (`peek` for buffer diffs, paste, loading a disc),
  documented in `doc/Debug-version.md` in the b2 tree
  (<https://github.com/tom-seddon/b2/blob/master/doc/Debug-version.md>). Paradroid's NuLA plan
  notes that reading the endpoints out of the binary got the port wrong and missed half of them:
  read the document first. [Paradroid nula-plan.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/nula-plan.md)
- **b-em is launched as a Master with `-m3`.**
  [Edge layer-0-toolchain.md](https://github.com/kieranhj/edge-beeb/blob/master/docs/layer-0-toolchain.md)

---

## 12. Things stated in the ports but not measured

Kept separate so they are not mistaken for the rest:

- What the MOS masks for inside `OSBYTE &81` was never measured, so "direct keyboard reads
  interrupt less than the OS did" is not a claim either port makes. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- The SN76489's periodic-noise register path was taken on trust from the verified white-noise
  encoding. [Paradroid layer-11e-sound.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/layer-11e-sound.md)
- The reverse transition out of a rupture (`UninstallIrq` then a plain frame) costs at most one
  field, unmeasured beyond the one 376-line field recorded. [Paradroid raster-timing.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/raster-timing.md)
- The wrap-inside-bank behaviour was measured in jsbeeb only. Edge Grinder's titles stand on it
  (an 8K ring in each bank), and its WIP (published 2026-09-06) has run on a real Master 128, but
  the behaviour was never isolated there. [Edge CLAUDE.md](https://github.com/kieranhj/edge-beeb/blob/master/CLAUDE.md)
  (This entry also listed the Master's mid-frame bank switch and "nothing displayed below `&3000`";
  both are now measured on real Masters - 1942's panel and phX's cards A and I, §4.)
- phX's hardware-test results not yet in: the second disc's cards M (which RA parity takes MA13's
  extra `XOR &80`), N (R8's early edge to the pixel, odd and even, and the palette's) and F/R (the
  1770's end-of-command timings on KC's Master) have no recorded real result; nor has MFM timing.
- The vertical total adjust displaying under `R6 > rows` is a jsbeeb 1.25.0 result on a Master
  (1942 Layer 2b) and on a Model B (`template/examples/vscroll`), both 2026-09-08. Rich
  Talbot-Watkins's demo relies on the same behaviour and runs in jsbeeb too. 1942's scroll stands
  on it and 1942 plays on a real Master 128 (released 2026-10-23); the Model B case has not been
  checked on b2, beebjit, b-em or a real Model B.
- Stryker's Run's main/shadow flip with ACCCON's X set while drawing, HAZEL left paged through
  play, and a front end that runs in the vsync interrupt with interrupts re-enabled were measured
  in jsbeeb only (2026-10); its HUD rupture was seen on b2 and its beam-raced Model B build played
  on b2 (KC, 2026-10-23 and 10-25). The Master release (2026-10-24) has since run on a real Master
  128; the Model B build has not been seen on a real Model B.
  [strykers-run PLAN.md](https://github.com/kieranhj/strykers-run/blob/main/PLAN.md)
- DFS sector timings are jsbeeb's disc model and were flagged as such before any faster reader was
  costed. [Paradroid loader-compression.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/loader-compression.md)
- The keyboard phantom on real hardware was reported, not instrumented, and the redefined-controls
  case remains open. [Paradroid human-notes-status.md](https://github.com/kieranhj/paradroid-beeb/blob/main/docs/human-notes-status.md)
