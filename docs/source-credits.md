# Source credits and release checklist

## Attribution

- **Course project:** James Shivak and Jivesh, ECE 385, UIUC (Fall 2026). The submitted archive contains a joint work and does not state per-file ownership or an exact upstream commit.
- **GBA core:** [MiSTer-devel/GBA_MiSTer](https://github.com/MiSTer-devel/GBA_MiSTer) publishes a GPL-2.0 license. The inherited core and modified core files are in `rtl/core/`. The specific snapshot/commit and whether each imported file has additional terms need to be confirmed against the original source.
- **Memory request manager:** `rtl/platform/ddram.sv` preserves the Sorgelig (2019) copyright and GPL v3-or-later notice.
- **SD-card support:** `rtl/platform/SDCard.vhd` preserves XESS Corp's LGPL v3-or-later notice. `Common.vhd` retains its header allowing redistribution and modification with that notice intact.
- **Urbana board support:** `gba_urbana_top.sv`, `sdcard_init.sv`, and `VGA_controller.sv` retain ECE 385/Zuofu Cheng or reference-design credits. The archive does not supply a blanket public redistribution grant for these files. The seven-segment display and USB support are also from the board/course ecosystem; check their original terms.
- **USB host library:** `firmware/src/lw_usb/` preserves its original README and file comments. Its exact redistribution terms were not included in the submission.
- **AI assistance:** original source-level comments are unchanged. Documentation, audit helper and smoke tests were added with AI assistance during repository preparation.

Known component license texts are included in `licenses/` for reference; they do not grant new permission or resolve license compatibility for the assembled design.

## What changed during packaging

- Kept one active copy of each GBA RTL and USB firmware source file. The updated-files directory in the original submission was duplicated against the main RTL tree.
- Used the latest submitted copy of `ddram_to_mig.sv` from `GBA_Updated_Files/`; it differs from the platform copy only in whitespace.
- Moved the MicroBlaze main application into `firmware/src/` so its relative lw_usb includes remain valid.
- Excluded all `.bak` backups, the separate robot-arm project, and the embedded BIOS table (its precise provenance was not established). No game ROM or generated binary is supplied.
- Added README, build/architecture notes, a source-import helper, audit and smoke tests. The original active HDL and firmware logic is unmodified.

## Before publishing

This is a repository draft prepared from a class submission. It is fine to review privately; do not assume that making everything public is automatically authorized.

- Confirm with the project partner that the joint project may be shared publicly and agree on attribution.
- Check the course's policy for publishing coursework/reference designs. If redistribution is not allowed, keep those sources local and document how authorized users obtain them.
- Identify the exact upstream GBA revision, retain all notices, check file-specific terms and ensure the assembled repository's distribution terms are compatible (the archive contains both GPL-2.0 and GPL-3.0-or-later references).
- Confirm the USB library and board-support redistribution permissions; do not claim an MIT or Apache license for the entire repository without establishing the applicable terms.
- Leave the BIOS, proprietary game ROMs, generated vendor IP, constraints/BSP of uncertain provenance and private course artifacts untracked.
