# Architecture notes

## Board-level integration

`gba_urbana_top.sv` is the synthesis top. It brings together the original GBA core, the on-board DDR3 controller, video/audio output, USB keyboard and debug interfaces. The GBA core's CPU, DMA, timers, PPU, sound, and register behavior are supplied by the MiSTer-derived VHDL.

### Startup

1. The board clocking IP generates DDR3 clocks, the core clock and a USB reference clock.
2. MIG calibrates the external memory. Once calibrated, `sdcard_init` reads a raw ROM from microSD and writes it into DDR3.
3. The top-level MIG multiplexer gives ROM loading priority until `ram_init_done`.
4. The core clock-domain reset is released through an XPM async-reset synchronizer. The core is enabled once the memory bridge is idle.
5. CPU cartridge requests and external memory transactions can proceed. Pixel and sound samples flow to the output pipelines.

The GBA clock is 50 MHz in the submitted implementation even though several inherited signal names refer to 100 MHz. Video timing uses a 25 MHz pixel clock and a 125 MHz HDMI serialization clock. Use MIG's actual `ui_clk` for the memory-side logic, not the DDR3 system/reference clock.

## External memory path

```text
GBA ROM / general memory / save-state bus
                 |
              ddram.sv
                 |  64-bit data, 8 byte enables, address, read/write, burst count
                 v
           ddram_cdc.sv             GBA clock -> MIG ui_clk
                 |  110-bit request FIFO / 64-bit response FIFO
                 v
          ddram_to_mig.sv
                 |  app_addr[26:0], app_cmd, app_en
                 |  app_wdf_data[63:0], app_wdf_mask[7:0], app_wdf_end
                 v
          Xilinx MIG + DDR3
```

### Protocol adapter

The adapter accepts a word address and a count of requested 64-bit words. For reads, it aligns the MIG command to the corresponding two-beat block, captures both 64-bit beats, and returns the selected half. A subsequent word either consumes the other captured half or triggers another aligned read. `SWAP_HALVES=1` in the board top reflects the memory layout used by the port.

For writes, the adapter stores the input data and byte-enable bits, sends two data beats, masks the unused half completely, inverts the active half's byte enables to MIG's active-high byte-mask convention, then issues the write command. The command and write-data channels advance only when their respective ready signals are asserted.

### Clock-domain crossing

`ddram_cdc` moves request metadata and write payloads as a single 110-bit record through a 16-entry XPM asynchronous FIFO, and read data/write completion responses through a separate 16-entry 64-bit FIFO. Each domain owns its local state machine. Read transactions track remaining response words; writes receive a completion token. The FIFO reset-busy outputs gate activity during initialization.

This is the submitted implementation, not a claim that every arbitrary burst length, reset order, or backpressure pattern has been exhaustively verified.

## Internal memory and framebuffer

The adapted `SyncRamDual*` wrappers use Spartan-7-compatible memory primitives, including byte-write-capable dual-port XPM memory. The framebuffer has 38,400 logical pixels (240 × 160). It stores three bits per color component, reducing the raw pixel storage requirement from 691,200 bits to 345,600 bits, before bank granularity and allocation overhead.

Nineteen 2,048 × 9-bit XPM banks provide independent write and display-read clocks. The address selects a bank using bits [15:11] and a location using bits [10:0]. Reads outside the logical frame return black. The RGB333 values are expanded to RGB666 on readback by replicating each three-bit component.

The video module computes `read_addr = gba_y * 240 + gba_x`, with both coordinates divided by two to center a 480 × 320 image in the 640 × 480 display. Sync, active-video and image-enable signals are delayed alongside the memory read latency.

## USB and audio

The MicroBlaze host firmware communicates with the MAX3421E USB host controller via the board support drivers, polls HID keyboard reports, and places keycodes on a GPIO. The FPGA maps up to four HID usage codes to ten GBA buttons, then synchronizes the resulting switch-like signals to the core clock domain. Physical switches are ORed with keyboard state unless SW13 disables keyboard input.

The audio module converts signed 16-bit left/right samples to unsigned levels and uses accumulator carry bits as one-bit stereo outputs.

## Validation and limitations

- LED15: DDR3 calibration; LED14: clock lock; LED13: core enabled.
- LED0–LED4: sticky indicators for ROM acknowledgment/request, cartridge-range program counter, pixel activity, and general bus acknowledgment.
- Seven-segment displays: CPU PC, pixel data/address, or frame count per second.
- The archive does not contain original timing/utilization reports, ILA captures or a standalone board-level testbench; no such reports are claimed here.
- Newly supplied smoke tests exercise the HID mapping and MIG adapter without vendor IP. The full design still needs vendor libraries and actual board validation.
