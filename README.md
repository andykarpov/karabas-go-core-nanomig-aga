# Nanomig AGA (Amiga 1200) core for Karabas Go / Mini / Mini G

[Русская версия](README.ru.md)

An Amiga with the AGA chipset and a 68020 (an A1200 as far as the FPGA allows) for the Karabas Go
family of boards. It is based on the [NanoMig](https://github.com/harbaum/NanoMig) port of the
Karabas boards ([karabas-go-core-nanomig](https://github.com/andykarpov/karabas-go-core-nanomig),
an A500), which is the [Minimig](https://en.wikipedia.org/wiki/Minimig) of the MiSTer project
(Minimig-AGA) with the TG68K CPU. This core adds the AGA chipset, the 68020 mode of TG68K and the
IDE drive of the MiST Minimig-AGA, on the Xilinx Spartan-6 XC6SLX25 of the Karabas boards.

| Board | Core file | Video | Audio |
|---|---|---|---|
| Karabas Go | `nanomig_aga.kg` | VGA, 720x576 50 Hz (31 kHz), 24-bit colour | I2S DAC (PCM5102) |
| Karabas Mini | `nanomig_aga.kg` | HDMI (DVI), 720x576 50 Hz | analog output (sigma-delta) |
| Karabas Mini G | `nanomig_aga.kg` | HDMI (DVI), 720x576 50 Hz | I2S DAC (PCM5102) |

The core file is in `src/`. It contains no Kickstart or other copyrighted data. It works next to
the A500 core (`nanomig.kg`): both can be on the SD card.

**State:** tested on a Mini G (Workbench 3.1 from an HDF, AGA screens of the OS, AGA demos with
sound, the bitfield instructions, 64-pixel sprites). The Go and the Mini builds have not been on a
board yet.

**No floppy drives** (since build 26120303): they made room for the bitfield instructions of the
68020 and the wide AGA sprites. Software runs from an HDF image, see [Hard disk](#hard-disk).

## What it does

- **CPU:** 68020 (TG68K, as a 68EC020: 24-bit addresses) at about the speed of an A1200 (SysInfo:
  1.4 MIPS), with the bitfield instructions. No FPU, no MMU.
- **Chipset:** AGA (Alice / Lisa: 8 bitplanes, 256 colours of a 24-bit palette, HAM8, the 64-bit
  bitplane fetch FMODE 3, sprites of 16, 32 or 64 pixels), or ECS, OCS-A500, OCS-A1000 (OSD item Chipset).
- **Memory:** Chip RAM 512 KB to 2 MB, Slow RAM ("trapdoor" RAM at $C00000) none to 1.5 MB,
  Fast RAM (Zorro II, autoconfig) none, 2, 4 or 8 MB. Chip and Slow RAM are in the SRAM of the
  board, Fast RAM in its SDRAM.
- **Kickstart:** any 256 or 512 KB Kickstart ROM file from the SD card, `/amiga/kick1200.rom` by
  default.
- **Hard disk:** IDE as in the A600 / A1200 (Gayle), one drive: an HDF image on the SD card.
- **Clock:** the battery-backed clock of an A500 with a memory expansion (MSM6242B), kept by the
  clock of the board.
- **Input:** USB keyboard and mouse, two joysticks (the joysticks of the board or USB gamepads).
- **Video:** PAL or NTSC, through the scan doubler of the Minimig (Amber) to 31 kHz, 8 bits per
  colour.
- **Audio:** Paula stereo with the 4.5 kHz low-pass filter of the Amiga.

Left out to fit the FPGA: the floppy drives (ADF images and, on the Go, the physical drive), a
second IDE drive, the CF card slot, CD-ROM (ATAPI), the serial port, HDMI audio (the HDMI output is
DVI: sound comes from the DAC / analog output of the board). Not there either: an FPU, an MMU, the
parallel port, RTG. The A500 core `nanomig.kg` has the floppy drives.

## Getting started

1. Copy `nanomig_aga.kg` (one file for Go, Mini and Mini G) to the root of the SD card of the
   board. The hard disk needs the board firmware
   [v26120223](https://github.com/andykarpov/karabas-go-firmware/releases/tag/v26120223) or later.
2. Put a Kickstart ROM on the SD card as `/amiga/kick1200.rom` (see [Kickstart](#kickstart)).
3. Put an HDF image with Workbench (see [Preparing an HDF image](#preparing-an-hdf-image)) on the
   SD card, for example into `/amiga`.
4. Choose Nanomig AGA in the core menu. The Amiga starts with the Kickstart and waits for a disk:
   open the OSD with **Menu+Esc** and choose the HDF image for HDF0 (or press **Menu+F5**).

"Menu" is the Windows key of the keyboard.

## OSD menu

**Menu+Esc** opens and closes the menu (on a joystick: Start+C). The main page has HDF0 and the sub-menu **System ►**: Enter or Right opens it, Esc goes back. The hotkeys work from any page. The items:

| Item | Page | Values | Hotkey |
|---|---|---|---|
| HDF0 | main | HDF image of the IDE drive | Menu+F5 |
| Kickstart | System | Kickstart ROM file | |
| Chipset | System | OCS-A500 / OCS-A1000 / ECS / AGA | |
| Chip RAM | System | 512K / 1M / 1.5M / 2M | |
| Slow RAM | System | None / 512K / 1M / 1.5M | |
| Fast RAM | System | None / 2M / 4M / 8M | |
| Video | System | PAL / NTSC | |
| Reset | System | resets the Amiga | Ctrl+Alt+Del |

- The defaults are those of an A1200: AGA, 2 MB Chip RAM, no Slow RAM, no Fast RAM, PAL.
- The settings and the chosen images are saved in the core file and come back at the next start.
- Chipset and memory take effect at the next reset (Reset item, Ctrl+Alt+Del or F12).
- In the file browser of an image item, Enter chooses a file, Esc goes back. **Del** or
  **Backspace** on the item, or `[ Eject ]` at the top of the browser, removes the image.
- **Ctrl+Alt+Backspace** (joystick: Start+X) restarts the board and goes back to the core menu.

## Kickstart

The Kickstart is not included: it is copyrighted (it is sold, for example, in Cloanto's Amiga
Forever). The core loads the file of the OSD item Kickstart, `/amiga/kick1200.rom` by default, at
its start and whenever another file is chosen; the Amiga is held in reset while it loads.

- The file has to be a plain ROM image as it is in the chips (big endian, the two 16-bit halves of
  the A1200 already joined), not an encrypted Amiga Forever ROM (which needs `rom.key`) and not a
  byte-swapped one.
- Which one:
  - **3.1 (40.068) of the A1200**: for AGA and Workbench 3. It has the `scsi.device` for the IDE
    drive. 3.1 of the A600 (40.063) works as well. The 3.1 ROMs of the A500 / A2000 / A4000 have no
    driver for this IDE and see no hard disk.
  - Newer Kickstarts (3.1.4, 3.2) of the A1200 should work too; not tested.
  - **1.3** (34.5, A500) should run too (with Chipset OCS or ECS; not tested) for old games, but
    it has no IDE driver; the A500 core `nanomig.kg` is the better choice for those.
- 256 KB (1.2, 1.3) and 512 KB (2.0 and later) files work. A 256 KB Kickstart is mirrored in the
  upper 256 KB, as on the A500.

## AGA and the 68020

- Software for the A1200 runs as on an A1200 with a 68EC020 and no Fast RAM (or with Fast RAM in
  the Zorro II space, if chosen), bitfield instructions (BFEXTU, BFINS ...) included.
- AGA sprites of 16, 32 and 64 pixels (FMODE).
- Tested screen modes: PAL Lores / Hires with 2 to 256 colours, HAM6 and HAM8 (MultiView, demos).
  The output is always the 15 kHz picture doubled to 31 kHz; the 31 kHz monitor modes of the A1200
  (Multiscan, DblPAL, Productivity) have not been tried.
- With Chipset ECS / OCS the core is an A500 / A600 with a 68020.

## No floppy disks

The core has no floppy drives: ADF images cannot be used. DF0 is an empty drive for the Amiga (no
disk). Ways to run floppy software from the hard disk:

- **WHDLoad** installs of games and demos (most A1200 games have one).
- Programs that come as files (demos from Aminet and the like): copy them onto the HDF.
- An ADF as a virtual drive inside AmigaOS (for example `diskimage.device`; not tested here).
- Files can be put onto an HDF on a PC with WinUAE / FS-UAE, or with
  [amitools](https://github.com/cnvogelg/amitools) (`xdftool image.hdf write file`).

## Hard disk

The IDE interface is the Gayle of the A600 / A1200, with the IDE drive of the MiST Minimig-AGA: the
board firmware serves the sectors of the HDF image of the OSD item HDF0 to it (firmware v26120223 or
later). It needs a Kickstart with `scsi.device` (3.1 of the A1200 or A600, 2.05 of the A600).

- An HDF image with an RDB ("full drive" / "RDB" hardfile) has its own partitions and geometry.
  For a plain "partition" hardfile without an RDB the firmware makes up an RDB of one partition, as
  the MiST does (not tested here).
- Choosing another HDF0 image resets the Amiga: it starts from the new image.
- Use partitions within the first 4 GB: `scsi.device` of Kickstart 3.1 cannot go past 4 GB.

### Preparing an HDF image

- **Prepared on a PC (the way to go):** make an HDF and install Workbench in WinUAE or FS-UAE
  (an A1200 configuration: 68020, Kickstart 3.1, the IDE drive of the A600 / A1200 / Gayle, the
  hardfile in "full drive / RDB" mode), then copy it to the SD card and choose it as HDF0. The
  core has no floppy drive, so Workbench cannot be installed from the ADFs on the board itself.
- Copy big images to the SD card with a card reader, not over the USB mass storage of the board.

### Installing Workbench 3.1 in WinUAE

You need Kickstart 3.1 and the Workbench 3.1 ADFs (Install, Workbench, Locale, Extras, Fonts,
Storage).

1. WinUAE: A1200 with Kickstart 3.1; Hard drives, "Add Hardfile", Create hardfile (for example
   512 MB), controller "A600/A1200/A4000 IDE", full drive (RDB). DF0 = Install3.1.adf. Start.
2. On the Install disk: drawer HDTools, HDToolBox. The drive is listed as "Unknown". Change Drive
   Type, Define New, Read Configuration, OK, OK.
3. Partition Drive: for example DH0 of 200 MB for the system and DH1 of the rest, Fast File
   System; MaxTransfer 0x1FE00 is a safe value for IDE (Advanced Options, Change File System).
   Save Changes to Drive, quit HDToolBox, reset.
4. Format DH0:NDOS (menu Icons, Format Disk, name "Workbench", Quick Format) and DH1.
5. Drawer Install3.1, your language, Install to DH0:, put in the disks it asks for.
6. Copy the HDF file to the SD card of the board and choose it as HDF0.

## Keyboard

The USB keyboard is an Amiga keyboard. The keys that differ:

| PC key | Amiga |
|---|---|
| Left Win / Right Win | Left Amiga / Right Amiga |
| Left Alt / Right Alt | Left Alt / Right Alt |
| Left Ctrl | Ctrl (Right Ctrl is not used) |
| End, Insert | Help |
| Page Down | Right Amiga |
| Home / Page Up | numeric keypad ( / ) |
| Delete | Del |
| ` (left of 1) | ` |
| Caps Lock | Caps Lock (a toggle, like the Amiga key) |
| F1 ... F10 | F1 ... F10 |
| F12 | reset of the Amiga while it is held |
| Numeric keypad | numeric keypad |

The Windows keys are also the Menu key of the board: Menu+Esc, Menu+F5 go to the OSD, not to
the Amiga. The key repeat is that of AmigaOS (the keyboard does not repeat keys itself).

Reset: **F12** (held), **Ctrl+Alt+Del** or the OSD item Reset.

## Mouse and joysticks

- The USB mouse is in Amiga port 1 (the mouse port).
- The left joystick of the board (or the first USB gamepad) is Amiga port 2, the joystick port
  that games use.
- The right joystick is Amiga port 1, together with the mouse: port 1 becomes the joystick when
  its fire button is pressed and the mouse again on the left mouse button.
- Buttons: A = fire, B = second fire button, C and Start = buttons 3 and 4.
- USB gamepads are mapped by the firmware (`drivers/*.ini` on the SD card).

## Clock

The Amiga sees the clock of an A500 memory expansion (MSM6242B at $DC0000). It runs from the
battery-backed clock of the board.

- Kickstart 2.0 and later read it at boot. Setting the time in Prefs / Time (or `SetClock SAVE`)
  sets the clock of the board.
- With Workbench 1.3 put `SetClock LOAD` into `S:Startup-Sequence`.

## Building

The core is built with Xilinx ISE 14.7 on Linux: `src/build_go.sh`, `src/build_mini.sh`,
`src/build_minig.sh` (one at a time: they share the work directories). The tops of Go and Mini are
made from the Mini G top by `src/tools/mktops.py`. The board modules are the
submodule `modules/` ([karabas-go-modules](https://github.com/andykarpov/karabas-go-modules)): clone with
`git clone --recursive` or run `git submodule update --init`. The builds need the sibling repo
[karabas-go-tools](https://github.com/andykarpov/karabas-go-tools) next to this one for
`make_core.py`. The simulations (ISim) are in `src/sim`. `CLAUDE.md` has the details of the design
and of the tests.

The board firmware is [karabas-go-firmware](https://github.com/andykarpov/karabas-go-firmware)
(v26120223 or later for the hard disk). Boot block test programs for AGA and the 68020 are in
`src/hwtest`.

## Credits and license

- [NanoMig](https://github.com/harbaum/NanoMig): Till Harbaum.
- Minimig: Dennis van Weeren, Jakub Bednarski and many others; MiSTer Minimig-AGA: Sorgelig and
  contributors.
- TG68K: Tobias Gubener.
- Gayle / IDE of [MinimigAGA-MiST](https://github.com/minimig-dev/MinimigAGA-MiST-TC64) and
  `hdd.c` of [mist-firmware](https://github.com/mist-devel/mist-firmware) (in the board firmware):
  the MiST / minimig-dev developers.
- Amber scan doubler from the Minimig.
- Karabas Go boards and the port: Andy Karpov.

The Minimig, NanoMig, MiST and Amber sources are under the GNU GPL v3, TG68K under the GNU LGPL
v3 (see the headers of the files); see `LICENSE` for the rest.
