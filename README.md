# GBA on Urbana FPGA

A mixed-language FPGA port of the open-source Game Boy Advance hardware core from [MiSTer](https://github.com/MiSTer-devel/GBA_MiSTer) to the Urbana board (Xilinx Spartan-7). This project adapts the existing emulation core to the board's memory, display, input, and audio peripherals rather than implementing the GBA CPU and GPU from scratch.

<p align="center"><img src="https://raw.githubusercontent.com/jshivak-public/james-shivak-portfolio/main/public/projects/gba/setup.webp" alt="Urbana FPGA and keyboard connected to an HDMI monitor during the original hardware demo" width="760"></p>

*Original hardware demonstration. This repository is a reorganized source snapshot, not a ready-to-flash project.*

[Hardware demo and engineering write-up](https://james-shivak-portfolio.vercel.app) · [Architecture](docs/architecture.md) · [Build guide](docs/build.md)

## Reported implementation results

| Metric | Original Vivado report / design result |
|---|---|
| LUT reduction | 44.5% (reported relative to the pre-optimization design) |
| Final LUT / BRAM utilization | 80.41% / 89.33% |
| Framebuffer storage | 18 → 9 bits per pixel |
| Worst setup slack | +0.002 ns (very small timing margin) |
| Estimated on-chip power | 1.425 W, low-confidence estimate, not measured board power |

These figures describe the original project, as documented in the engineering portfolio and its report images. They are not fresh synthesis results for this repository.

## Engineering highlights

| Subsystem | Implementation |
| --- | --- |
| External memory | SystemVerilog adapter translating 64-bit core requests into the Xilinx MIG DDR3 application protocol, including two-beat transfers, address alignment, byte masks, and request/ready handshakes |
| Clock-domain crossing | Separate asynchronous request and response FIFOs between the GBA clock domain and DDR3 UI clock domain |
| FPGA memory | Xilinx XPM block-RAM wrappers for internal core memories, replacing platform-specific implementations |
| Framebuffer | 240 × 160 pixels, stored as RGB333 (9 bits/pixel) instead of 18 bits/pixel; 19 RAM banks with independent read/write clocks |
| Display and input | 640 × 480 HDMI output with centered 2× scaling; USB HID keyboard via a MicroBlaze/MAX3421E host, plus onboard switches |
| ROM loading | Raw microSD ROM loading into DDR3; default 16 MiB image |
| Diagnostics | DDR3 calibration, clock lock, memory requests, CPU program counter, pixel output and FPS counter |

## System architecture

```mermaid
flowchart LR
    SD["microSD"] --> LOAD["SD ROM loader"]
    LOAD --> MUX["MIG access mux"]
    CORE["MiSTer GBA core<br/>VHDL"] <--> REQ["Memory request manager"]
    REQ <--> CDC["Async request / response FIFOs"]
    CDC <--> ADAPT["DDR3 / MIG adapter"]
    ADAPT <--> MUX
    MUX <--> DDR["MIG + DDR3"]
    CORE --> FB["Banked RGB333 framebuffer"]
    FB --> VID["VGA timing + HDMI transmitter"]
    VID --> MON["HDMI monitor"]
    USB["USB keyboard"] --> MB["MicroBlaze + MAX3421E"]
    MB --> KEYS["HID decoder + CDC"]
    KEYS --> CORE
    CORE --> AUDIO["Stereo audio modulator"]
```

The provided source is the Urbana integration and adapted core from the original project submission. See [architecture notes](docs/architecture.md) for the memory transactions and clocking details.

## Code walkthrough

<p align="center"><img src="https://raw.githubusercontent.com/jshivak-public/james-shivak-portfolio/main/public/projects/gba/ddr-write.png" alt="Original Vivado waveform showing DDR3 byte-mask and write transaction behavior" width="760"></p>

*Original DDR3 masked-write simulation.*

Start here to review the port-specific engineering:

| File | What to look for |
| --- | --- |
| [ddram_to_mig.sv](rtl/platform/ddram_to_mig.sv) | MIG protocol conversion and byte-enable handling |
| [ddram_cdc.sv](rtl/platform/ddram_cdc.sv) | FIFO-based clock crossings and transaction state machines |
| [ddram.sv](rtl/platform/ddram.sv) | Adapted memory-request arbitration |
| [SyncRamDualByteEnable.vhd](rtl/core/SyncRamDualByteEnable.vhd) | XPM-based dual-port BRAM, with byte writes |
| [SyncRamDual.vhd](rtl/core/SyncRamDual.vhd) | Dual-port memory timing and read enables |
| [gba_framebuffer.sv](rtl/platform/gba_framebuffer.sv) | RGB333 compression and banked framebuffer |
| [gba_video.sv](rtl/platform/gba_video.sv) | Image scaling, position and timing alignment |
| [gba_urbana_top.sv](rtl/platform/gba_urbana_top.sv) | Board-level integration and startup sequencing |
| [lw_usb_main.c](firmware/src/lw_usb_main.c) | MicroBlaze keyboard firmware |

## Repository layout

```text
rtl/
  core/       GBA core and adapted memory wrappers (VHDL)
  platform/   Board integration and peripheral interfaces (SystemVerilog/VHDL)
firmware/
  src/        MicroBlaze application and USB host support (C)
scripts/      Source import helper and archive audit utility
tests/        Standalone RTL smoke tests
docs/         Architecture, build guide and source credits
licenses/     License texts for identified upstream components
```

## Build and run

Target part: `xc7s50csga324-1` (Urbana). The design requires Vivado, Vitis, the original Urbana constraints and board support, and generated AMD/Xilinx IP. See the [build guide](docs/build.md) for the required IP names, VHDL library assignments, source import, firmware and microSD setup.

This is a **source snapshot**, not a standalone Vivado project. Generated IP, bitstreams, board constraints, BSP, BIOS contents, game ROMs and project configurations are not included. The original project was used for the course demo; this reorganized repository has not been independently synthesized, simulated, or run on hardware. Save-state, rewind and persistent game-saving support are not provided by this port.

## Controls

| GBA button | Keyboard | Switch |
| --- | --- | --- |
| A | H | SW0 |
| B | J | SW1 |
| Select | Backspace | SW2 |
| Start | Enter | SW3 |
| Right | Right arrow | SW4 |
| Left | Left arrow | SW5 |
| Up | Up arrow | SW6 |
| Down | Down arrow | SW7 |
| R | L | SW8 |
| L | K | SW9 |

SW13 disables keyboard input. SW14 shows FPS on the seven-segment display; otherwise SW15 selects pixel address/data instead of the CPU program counter. Keep SW0–SW9 and SW13 low for ordinary keyboard operation.

## Source credits

The underlying GBA core is from [MiSTer-devel/GBA_MiSTer](https://github.com/MiSTer-devel/GBA_MiSTer). The port also uses ECE 385 board-support/reference code, XESS SD-card code and an adapted lightweight USB host library. This is a joint class project; the source archive does not identify an individual author for every change. Existing notices and AI-assistance comments are retained.

See [source provenance and release checklist](docs/source-credits.md) before making this repository public. No new blanket license is assigned to this multi-source snapshot.

*Documentation and repository organization were prepared with AI assistance; existing HDL and C source files are preserved from the project submission.*
