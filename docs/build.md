# Build guide

## Prerequisites

- Urbana FPGA board, Spartan-7 `xc7s50csga324-1`.
- AMD/Xilinx Vivado and Vitis matching the original ECE 385 project, plus Urbana pin and timing constraints.
- The ECE 385 board-support project and the original or recreated Vivado IP listed below.
- MicroSD card, keyboard and HDMI monitor.
- A BIOS source you are permitted to use and an authorized/homebrew GBA ROM.

The supplied course ZIP did not include the original Vivado project, XDC files, MIG settings, clock/HDMI IP configurations, block design, Vitis workspace, BSP, bitstream, nor an independently reproducible tool-version manifest. These cannot be reconstructed reliably from RTL alone. Keep those local artifacts outside the repository unless you have permission to distribute them.

## HDL project

1. Create or open the Urbana RTL project in Vivado with the correct part and board constraints. Remove duplicate or old HDL definitions if importing into an existing project.
2. Restore a compatible `gba_bios.vhd` in `rtl/core/` from your original permitted source. The course version's only changes relative to its BIOS backup were these synthesis attributes on the RAM/ROM signal:
   ```vhdl
   attribute ram_style : string;
   attribute ram_style of rom : signal is "block";
   attribute rom_style : string;
   attribute rom_style of rom : signal is "block";
   ```
   Place them in the architecture declarative region before `begin`, if absent. Do not commit the BIOS file. The entity must match the `gba_bios` instantiation in `gba_memorymux.vhd`.
3. In the Vivado Tcl console, source `scripts/add_sources.tcl` (or add files manually). The helper assumes an open project, assigns the five SyncRam/SyncFifo VHDL files to `MEM`, assigns `Common.vhd` and `SDCard.vhd` to `XESS`, and sets the top to `gba_urbana_top`. All remaining core VHDL entities/packages should be in the same default HDL library. Check compile order and cross-language binding in your actual Vivado configuration.
4. Recreate/import the following exact IP module names using the original board configuration. Generate output products and wrappers.

| Module | Required configuration / interface |
| --- | --- |
| `mig_7series_0` | Urbana DDR3 pinout and device; 64-bit application data, 27-bit application address, 8-bit application mask; use the original ECE 385 MIG settings |
| `ddr3_clocks` | Board DDR3 reference/system clocks, core clock (50 MHz), USB subsystem reference clock |
| `video_clocks` | 25 MHz and 125 MHz outputs from the core clock |
| `hdmi_tx_0` | RGB666, sync/active-video inputs, TMDS outputs |
| `mb_block` | MicroBlaze USB subsystem with MAX3421E SPI, GPIO, UART and matching BSP addresses |
| XPM libraries | XPM memories, asynchronous FIFOs and CDC primitives provided by Vivado |

5. Run synthesis and implementation. Review utilization, timing, CDC and reset diagnostics, then generate the bitstream. Export the hardware platform (XSA) for Vitis.

## MicroBlaze firmware

Create the application from the original hardware platform and board support package so the `xparameters.h`, SPI, GPIO, interrupt and timer definitions are generated correctly. Copy the contents of `firmware/src/` into the Vitis application source directory, preserving the `lw_usb/` subdirectory. Build and program the application using Vitis or initialize instruction memory using your existing project workflow.

## Load an authorized ROM

The SD loader expects a raw image starting at sector zero, **not** a FAT-formatted filesystem containing a .gba file. `ROM_BYTES` defaults to 16 MiB in `gba_urbana_top.sv`; adjust the parameter to the size of the image and pad to a sector boundary if necessary. A raw disk imaging tool will overwrite the selected card, so back it up and carefully verify the destination device.

With the board powered off, insert the prepared card and connect the monitor and keyboard. Power up, program the bitstream, and launch the firmware if needed. Wait for DDR3 calibration, SD loading and GBA enable. The normal controls are in the root README.

## Standalone tests

For the two supplied SystemVerilog smoke tests, install Icarus Verilog and run:

```sh
bash scripts/run_smoke_tests.sh
```

These tests are new repository additions rather than original course validation collateral. They require no proprietary IP, but were not simulator-executed in the environment that packaged this repository. They do not validate the full design.
