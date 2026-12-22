`timescale 1ns / 1ps
//Zuofu Cheng (2024) for ECE 385, wrapper for VHDL XESS SDCard driver
//
//
//
//Module which initializes with SDCard and emulates asynchronous ROM
//Useful for porting various emulation designs to the Urbana board
//Note that the student must set up the MIG configuration according to the
//Using DDR3 MIG for RTL Designs document from the ECE 385 materials.
//

module gba_urbana_top #(
    parameter integer ROM_BYTES = 16777216
)   (output logic [12:0] ddr3_addr,
    output logic [2:0] ddr3_ba,
    output logic ddr3_cas_n,
    output logic [0:0] ddr3_ck_n,
    output logic [0:0] ddr3_ck_p,
    output logic [0:0] ddr3_cke,
    output logic [1:0] ddr3_dm,
    inout wire [15:0] ddr3_dq, //bidirectional signals need to be of type wire
    inout wire [1:0] ddr3_dqs_n,
    inout wire [1:0] ddr3_dqs_p,
    output logic [0:0] ddr3_odt,  
    output logic ddr3_ras_n,
    output logic ddr3_reset_n,
    output logic ddr3_we_n,
    input logic clk_ref_i,
    input logic sys_rst,
    
    //SDCard
    output logic        sd_sclk,
    output logic        sd_mosi,
    output logic        sd_cs,
    input logic         sd_miso,
    
    //HEX displays
    output logic [7:0]  hex_segA,
    output logic [7:0]  hex_segB,
    output logic [3:0]  hex_gridA,
    output logic [3:0]  hex_gridB,
    
    //Switches
    input logic [15:0]  SW,
    output logic        ram_init_error,
    output logic        ram_init_done,
    
    //LEDs
    output logic [15:0] LED,

    output wire hdmi_clk_p,
    output wire hdmi_clk_n,
    output wire [2:0] hdmi_tx_p,
    output wire [2:0] hdmi_tx_n,
    output logic SPKL,
    output logic SPKR,
    input logic USB_SPI_MISO,
    output logic USB_SPI_MOSI,
    output logic USB_SPI_CCLK,
    output logic USB_SS_B,
    output logic USB_RESET_B,
    input logic USB_INT,
    output logic UART_TXD,
    input logic UART_RXD
    );

    localparam [24:0] MAX_PAK_ADDR = (ROM_BYTES - 1) / 4;
    localparam [26:0] ROM_LOAD_WORDS = ((ROM_BYTES + 511) / 512) * 256;

    logic [26:0] app_addr, sd_addr, mem_addr;
    logic [2:0] app_cmd, sd_cmd, mem_cmd;
    logic app_en, sd_en, mem_en, app_rdy;

    logic [63:0] app_wdf_data, sd_wdf_data, mem_wdf_data;
    logic [7:0] app_wdf_mask, mem_wdf_mask;
    logic app_wdf_wren, sd_wdf_wren, mem_wdf_wren;
    logic app_wdf_end, sd_wdf_end, mem_wdf_end, app_wdf_rdy;

    logic [63:0] app_rd_data;
    logic app_rd_data_valid, app_rd_data_end;
    logic app_sr_active, app_ref_ack, app_zq_ack;

    logic [15:0] audio_left, audio_right;

    logic clk_usb_ref, clk_usb;
    logic [31:0] keycodes;
    logic [9:0] keyboard_raw;
    logic [9:0] keyboard_sync;
    logic [9:0] gba_keys;

    logic ui_clk, ui_sync_rst, init_calib_complete;
    logic clk_100, clk_200, clk_333, clocks_locked;

    logic mig_reset, gba_reset;

    (* ASYNC_REG = "TRUE" *)
    logic [15:0] sw_meta = '0, sw_sync = '0;

    logic gba_on = 1'b0;

    logic [28:0] g_addr, m_addr;
    logic [7:0] g_burst, m_burst, g_be, m_be;
    logic g_rd, g_we, g_busy, g_ready;
    logic m_rd, m_we, m_busy, m_ready;
    logic [63:0] g_din, g_dout, m_din, m_dout;
    logic [15:0] fps;

    logic [24:0] rom_addr;
    logic rom_req, rom_ack;
    logic [31:0] rom_data, rom_second;

    logic [25:0] bus_addr, ss_addr;
    logic [31:0] bus_din, bus_dout;
    logic bus_req, bus_rd, bus_ack;

    logic [63:0] ss_din, ss_dout;
    logic [7:0] ss_be;
    logic ss_req, ss_rd, ss_ack;

    logic [31:0] cpu_pc;
    logic [31:0] pixel_addr;
    logic [17:0] pixel_data;
    logic pixel_we;
    logic clk_25, clk_125, video_locked;
    logic video_reset;
    logic [5:0] video_red, video_green, video_blue;
    logic video_hs, video_vs, video_vde;

    logic seen_rom_req = 1'b0;
    logic seen_rom_ack = 1'b0;
    logic seen_cart_pc = 1'b0;
    logic seen_pixel = 1'b0;
    logic seen_bus_ack = 1'b0;

    logic [15:0] display_a, display_b;

    assign mig_reset = ui_sync_rst ||
                       !init_calib_complete ||
                       !ram_init_done;

    xpm_cdc_async_rst #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .RST_ACTIVE_HIGH(1)
    ) reset_sync (
        .src_arst(mig_reset | sys_rst | ~clocks_locked),
        .dest_clk(clk_100),
        .dest_arst(gba_reset)
    );
    //two stages of registers that help prevenmt metastability
    always_ff @(posedge clk_100) begin
        sw_meta <= SW;
        sw_sync <= sw_meta;

        if (gba_reset)
            gba_on <= 1'b0;
        else if (!g_busy)
            gba_on <= 1'b1;
    end

    ddr3_clocks clocks (
        .clk_in1(clk_ref_i),
        .clk_out1(clk_200),
        .clk_out2(clk_333),
        .clk_out3(clk_100),//50 MHz in actual implementation
        .clk_out4(clk_usb_ref),
        .reset(sys_rst),
        .locked(clocks_locked)
    );
    
 
    mig_7series_0 u_mig_7series_0
    (
       // External memory interface ports
       .ddr3_addr                      (ddr3_addr),
       .ddr3_ba                        (ddr3_ba),
       .ddr3_cas_n                     (ddr3_cas_n),
       .ddr3_ck_n                      (ddr3_ck_n),
       .ddr3_ck_p                      (ddr3_ck_p),
       .ddr3_cke                       (ddr3_cke),
       .ddr3_ras_n                     (ddr3_ras_n),
       .ddr3_we_n                      (ddr3_we_n),
       .ddr3_dq                        (ddr3_dq),
       .ddr3_dqs_n                     (ddr3_dqs_n),
       .ddr3_dqs_p                     (ddr3_dqs_p),
       .ddr3_reset_n                   (ddr3_reset_n),
       .init_calib_complete            (init_calib_complete),
       .ddr3_dm                        (ddr3_dm),
       .ddr3_odt                       (ddr3_odt),

        // Application interface ports
       .app_addr                       (app_addr),
       .app_cmd                        (app_cmd),
       .app_en                         (app_en),
       .app_wdf_data                   (app_wdf_data),
       .app_wdf_end                    (app_wdf_end),
       .app_wdf_wren                   (app_wdf_wren),
       .app_rd_data                    (app_rd_data),
       .app_rd_data_end                (app_rd_data_end),
       .app_rd_data_valid              (app_rd_data_valid),
       .app_rdy                        (app_rdy),
       .app_wdf_rdy                    (app_wdf_rdy),
       .app_sr_req                     (1'b0),
       .app_ref_req                    (1'b0),
       .app_zq_req                     (1'b0),
       .app_sr_active                  (app_sr_active),
       .app_ref_ack                    (app_ref_ack),
       .app_zq_ack                     (app_zq_ack),
       .ui_clk                         (ui_clk),
       .ui_clk_sync_rst                (ui_sync_rst),
       .app_wdf_mask                   (app_wdf_mask),

        // System Clock Ports
       .sys_clk_i(clk_333),
       .clk_ref_i(clk_200),
       .device_temp(),
       .sys_rst(sys_rst | ~clocks_locked)
       );
       //sdcard rom loader
        sdcard_init #(
        .MAX_RAM_ADDRESS(ROM_LOAD_WORDS),
        .ROM_BASE_ADDR(27'h0060000),
        .SDHC(1'b1)
    ) sdcard_init_0 (
        .clk(ui_clk),
        .reset(ui_sync_rst || !init_calib_complete),

        .ram_cmd(sd_cmd),
        .ram_en(sd_en),
        .ram_rdy(app_rdy && !ram_init_done),//check mig's readiness when rom loading isn't done
        .ram_address(sd_addr),

        .ram_wdf_data(sd_wdf_data),
        .ram_wdf_wren(sd_wdf_wren),
        .ram_wdf_rdy(app_wdf_rdy && !ram_init_done),
        .ram_wdf_end(sd_wdf_end),

        .ram_init_error(ram_init_error),
        .ram_init_done(ram_init_done),

        .cs_bo(sd_cs),
        .sclk_o(sd_sclk),
        .mosi_o(sd_mosi),
        .miso_i(sd_miso)
    );
    //memry mux
    assign app_addr = ram_init_done ? mem_addr : sd_addr;
    assign app_cmd = ram_init_done ? mem_cmd : sd_cmd;
    assign app_en = ram_init_done ? mem_en : sd_en;

    assign app_wdf_data = ram_init_done ? mem_wdf_data : sd_wdf_data;
    assign app_wdf_wren = ram_init_done ? mem_wdf_wren : sd_wdf_wren;
    assign app_wdf_end = ram_init_done ? mem_wdf_end : sd_wdf_end;
    assign app_wdf_mask = ram_init_done ? mem_wdf_mask : 8'h00;
        //ddr3 protocol adapter
        ddram_to_mig #(
        .SWAP_HALVES(1'b1) //ddr3 128 bits, mig only 64
    ) adapter (
        .clk(ui_clk),
        .reset(mig_reset),

        .DDRAM_ADDR(m_addr),
        .DDRAM_BURSTCNT(m_burst),
        .DDRAM_RD(m_rd),
        .DDRAM_WE(m_we),
        .DDRAM_DIN(m_din),
        .DDRAM_BE(m_be),

        .DDRAM_BUSY(m_busy),
        .DDRAM_DOUT(m_dout),
        .DDRAM_DOUT_READY(m_ready),

        .app_addr(mem_addr),
        .app_cmd(mem_cmd),
        .app_en(mem_en),
        .app_rdy(app_rdy && ram_init_done),

        .app_wdf_data(mem_wdf_data),
        .app_wdf_mask(mem_wdf_mask),
        .app_wdf_wren(mem_wdf_wren),
        .app_wdf_end(mem_wdf_end),
        .app_wdf_rdy(app_wdf_rdy &&ram_init_done),
        //returned data
        .app_rd_data(app_rd_data),
        .app_rd_data_valid(app_rd_data_valid&& ram_init_done),
        .app_rd_data_end(app_rd_data_end)
    );

        ddram_cdc bridge (
        .gba_clk(clk_100),
        .gba_reset(gba_reset),

        .mig_clk(ui_clk),
        .mig_reset(mig_reset),

        .g_addr(g_addr),
        .g_burst(g_burst),
        .g_rd(g_rd),
        .g_we(g_we),
        .g_din(g_din),
        .g_be(g_be),

        .g_busy(g_busy),
        .g_dout(g_dout),
        .g_ready(g_ready),

        .m_addr(m_addr),
        .m_burst(m_burst),
        .m_rd(m_rd),
        .m_we(m_we),
        .m_din(m_din),
        .m_be(m_be),

        .m_busy(m_busy),
        .m_dout(m_dout),
        .m_ready(m_ready)
    );

        ddram memory_manager (
        .DDRAM_CLK(clk_100),
        .reset(!gba_on),

        .DDRAM_BUSY(g_busy),
        .DDRAM_BURSTCNT(g_burst),
        .DDRAM_ADDR(g_addr),
        .DDRAM_DOUT(g_dout),
        .DDRAM_DOUT_READY(g_ready),
        .DDRAM_RD(g_rd),
        .DDRAM_DIN(g_din),
        .DDRAM_BE(g_be),
        .DDRAM_WE(g_we),
        //cartridge rom
        .ch1_addr({1'b0, rom_addr, 1'b0}),
        .ch1_din(16'b0),
        .ch1_dout({rom_second, rom_data}),
        .ch1_req(rom_req),
        .ch1_rnw(1'b1),
        .ch1_ready(rom_ack),
        //general memory
        .ch2_addr({bus_addr, 1'b0}),
        .ch2_din(bus_din),
        .ch2_dout(bus_dout),
        .ch2_req(bus_req),
        .ch2_rnw(bus_rd),
        .ch2_ready(bus_ack),
        //disabled
        .ch3_addr(25'b0),
        .ch3_din(16'b0),
        .ch3_dout(),
        .ch3_req(1'b0),
        .ch3_rnw(1'b1),
        .ch3_ready(),
        //save states
        .ch4_addr({ss_addr, 1'b0}),
        .ch4_din(ss_din),
        .ch4_dout(ss_dout),
        .ch4_req(ss_req),
        .ch4_rnw(ss_rd),
        .ch4_be(ss_be),
        .ch4_ready(ss_ack),
        //disbaled
        .ch5_addr(27'b0),
        .ch5_din(64'b0),
        .ch5_req(1'b0),
        .ch5_ready()
    );
        //gba core
        gba_top #(
        .Softmap_GBA_FLASH_ADDR(0),
        .Softmap_GBA_EEPROM_ADDR(0),
        .Softmap_GBA_WRam_ADDR(131072),
        .Softmap_GBA_Gamerom_ADDR(196608),
        .Softmap_SaveState_ADDR(25165824),
        .Softmap_Rewind_ADDR(16777216),
        .is_simu(1'b0),
        .turbosound(1'b0)
    ) gba (
        .clk100(clk_100),
        .GBA_on(gba_on),

        .GBA_lockspeed(1'b1),
        .GBA_cputurbo(1'b0),
        .GBA_flash_1m(1'b1),

        .CyclePrecalc(16'd100),
        .Underclock(2'b0),
        .MaxPakAddr(MAX_PAK_ADDR),

        .CyclesMissing(),
        .CyclesVsyncSpeed(),

        .SramFlashEnable(1'b1),
        .memory_remap(1'b0),
        .matrix_mapper(1'b0),
        //disables mister functionality
        .increaseSSHeaderCount(1'b0),
        .save_state(1'b0),
        .load_state(1'b0),

        .interframe_blend(2'b0),
        .maxpixels(1'b0),
        .shade_mode(3'b0),
        .hdmode2x_bg(1'b0),
        .hdmode2x_obj(1'b0),

        .specialmodule(1'b0),
        .solar_in(3'b0),
        .tilt(1'b0),

        .rewind_on(1'b0),
        .rewind_active(1'b0),
        .savestate_number(32'd0),

        .RTC_timestampNew(1'b0),
        .RTC_timestampIn(32'b0),
        .RTC_timestampSaved(32'b0),
        .RTC_savedtimeIn(42'b0),
        .RTC_saveLoaded(1'b0),

        .RTC_timestampOut(),
        .RTC_savedtimeOut(),
        .RTC_inuse(),

        .cheat_clear(1'b0),
        .cheats_enabled(1'b0),
        .cheat_on(1'b0),
        .cheat_in(128'b0),
        .cheats_active(),
        //430-434 cartridge rom connections
        .sdram_read_ena(rom_req),
        .sdram_read_done(rom_ack),
        .sdram_read_addr(rom_addr),
        .sdram_read_data(rom_data),
        .sdram_second_dword(rom_second),
        //external memory connections
        .bus_out_Din(bus_din),
        .bus_out_Dout(bus_dout),
        .bus_out_Adr(bus_addr),
        .bus_out_rnw(bus_rd),
        .bus_out_ena(bus_req),
        .bus_out_done(bus_ack),
        //save state mem
        .SAVE_out_Din(ss_din),
        .SAVE_out_Dout(ss_dout),
        .SAVE_out_Adr(ss_addr),
        .SAVE_out_rnw(ss_rd),
        .SAVE_out_ena(ss_req),
        .SAVE_out_active(),
        .SAVE_out_be(ss_be),
        .SAVE_out_done(ss_ack),

        .bios_wraddr(12'b0),
        .bios_wrdata(32'b0),
        .bios_wr(1'b0),

        .save_eeprom(),
        .save_sram(),
        .save_flash(),
        .load_done(),
        //button mapping
        .KeyA(gba_keys[0]),
        .KeyB(gba_keys[1]),
        .KeySelect(gba_keys[2]),
	.KeyStart(gba_keys[3]),
	.KeyRight(gba_keys[4]),
	.KeyLeft(gba_keys[5]),
	.KeyUp(gba_keys[6]),
	.KeyDown(gba_keys[7]),
	.KeyR(gba_keys[8]),
	.KeyL(gba_keys[9]),

        .AnalogTiltX(8'b0),
        .AnalogTiltY(8'b0),
        .Rumble(),

        .GBA_BusAddr(28'b0),
        .GBA_BusRnW(1'b1),
        .GBA_BusACC(2'b0),
        .GBA_BusWriteData(32'b0),
        .GBA_BusReadData(),
        .GBA_Bus_written(1'b0),
         //graphics out
        .pixel_out_x(),
        .pixel_out_y(),
        .pixel_out_addr(pixel_addr),
        .pixel_out_data(pixel_data),
        .pixel_out_we(pixel_we),

        .largeimg_out_base(),
        .largeimg_out_addr(),
        .largeimg_out_data(),
        .largeimg_out_req(),
        .largeimg_out_done(1'b0),
        .largeimg_newframe(1'b0),
        .largeimg_singlebuf(1'b0),
        //audio debug out
        .sound_out_left(audio_left),
        .sound_out_right(audio_right),

        .debug_cpu_pc(cpu_pc),
        .debug_cpu_mixed(),
        .debug_irq(),
        .debug_dma(),
        .debug_mem()
    );
    //sticky flags
        always_ff @(posedge clk_100) begin
        if (!gba_on) begin
            seen_rom_req <= 1'b0;
            seen_rom_ack <= 1'b0;
            seen_cart_pc <= 1'b0;
            seen_pixel <= 1'b0;
            seen_bus_ack <= 1'b0;
        end else begin
            if (rom_req)
                seen_rom_req <= 1'b1;

            if (rom_ack)
                seen_rom_ack <= 1'b1;

            if (cpu_pc >= 32'h08000000 &&
                cpu_pc < 32'h0E000000)
                seen_cart_pc <= 1'b1;

            if (pixel_we)
                seen_pixel <= 1'b1;

            if (bus_ack)
                seen_bus_ack <= 1'b1;
        end
    end
    //display selection stuff
    assign display_a = sw_sync[14] ? 16'h0000 :
                       sw_sync[15] ? pixel_addr[15:0] :
                       cpu_pc[31:16];

    assign display_b = sw_sync[14] ? fps :
                       sw_sync[15] ? pixel_data[15:0] :
                       cpu_pc[15:0];
    //seven segment drivers
    hex_driver hexA (
        .clk(clk_100),
        .reset(gba_reset),
        .in({display_a[15:12], display_a[11:8],
             display_a[7:4], display_a[3:0]}),
        .hex_seg(hex_segA),
        .hex_grid(hex_gridA)
    );

    hex_driver hexB (
        .clk(clk_100),
        .reset(gba_reset),
        .in({display_b[15:12], display_b[11:8],
             display_b[7:4], display_b[3:0]}),
        .hex_seg(hex_segB),
        .hex_grid(hex_gridB)
    );
    //leds
    assign LED[15] = init_calib_complete;
    assign LED[14] = clocks_locked;
    assign LED[13] = gba_on;
    assign LED[12:7] = '0;
    assign LED[6:5] = pixel_data[17:16];
    assign LED[4] = seen_bus_ack;
    assign LED[3] = seen_pixel;
    assign LED[2] = seen_cart_pc;
    assign LED[1] = seen_rom_req;
    assign LED[0] = seen_rom_ack;
    //hdmi graphics pipeline
    video_clocks video_clk_gen (
    .clk_in1(clk_100),
    .clk_out1(clk_25),
    .clk_out2(clk_125),
    .reset(sys_rst | ~clocks_locked),
    .locked(video_locked)
);

xpm_cdc_async_rst #(
    .DEST_SYNC_FF(4),
    .INIT_SYNC_FF(1),
    .RST_ACTIVE_HIGH(1)
) video_reset_sync (
    .src_arst(sys_rst | ~video_locked),
    .dest_clk(clk_25),
    .dest_arst(video_reset)
);

gba_video video (
    .gba_clk(clk_100),
    .pixel_clk(clk_25),
    .reset(video_reset),

    .pixel_addr(pixel_addr[15:0]),
    .pixel_data(pixel_data),
    .pixel_we(pixel_we),

    .red(video_red),
    .green(video_green),
    .blue(video_blue),

    .hs(video_hs),
    .vs(video_vs),
    .vde(video_vde)
);

hdmi_tx_0 hdmi (
    .pix_clk(clk_25),
    .pix_clkx5(clk_125),
    .pix_clk_locked(video_locked),
    .rst(video_reset),

    .red(video_red),
    .green(video_green),
    .blue(video_blue),

    .hsync(video_hs),
    .vsync(video_vs),
    .vde(video_vde),

    .aux0_din(4'b0),
    .aux1_din(4'b0),
    .aux2_din(4'b0),
    .ade(1'b0),

    .TMDS_CLK_P(hdmi_clk_p),
    .TMDS_CLK_N(hdmi_clk_n),
    .TMDS_DATA_P(hdmi_tx_p),
    .TMDS_DATA_N(hdmi_tx_n)
);

gba_audio audio (
    .clk(clk_100),
    .reset(gba_reset),
    .sample_left(audio_left),
    .sample_right(audio_right),
    .pwm_left(SPKL),
    .pwm_right(SPKR)
);

gba_fps frame_counter (
    .clk(clk_100),
    .reset(gba_reset),
    .pixel_we(pixel_we),
    .pixel_addr(pixel_addr[15:0]),
    .fps(fps)
);

mb_block usb_controller (
    .clk_100MHz(clk_usb_ref),
    .mb_clk_out(clk_usb),
    .gpio_rtl_0_tri_o(),
    .gpio_rtl_1_tri_i(16'b0),
    .gpio_rtl_2_tri_i(4'b0),
    .gpio_usb_int_tri_i(USB_INT),
    .gpio_usb_keycode_0_tri_o(keycodes),
    .gpio_usb_keycode_1_tri_o(),
    .gpio_usb_rst_tri_o(USB_RESET_B),
    .reset_rtl_0(sys_rst | ~clocks_locked),
    .uart_rtl_0_rxd(UART_RXD),
    .uart_rtl_0_txd(UART_TXD),
    .usb_spi_miso(USB_SPI_MISO),
    .usb_spi_mosi(USB_SPI_MOSI),
    .usb_spi_sclk(USB_SPI_CCLK),
    .usb_spi_ss(USB_SS_B)
);

gba_keyboard keyboard (
    .keycodes(keycodes),
    .keys(keyboard_raw)
);

xpm_cdc_array_single #(
    .DEST_SYNC_FF(4),
    .INIT_SYNC_FF(1),
    .SIM_ASSERT_CHK(0),
    .SRC_INPUT_REG(1),
    .WIDTH(10)
) keyboard_cdc (
    .src_clk(clk_usb),
    .src_in(keyboard_raw),
    .dest_clk(clk_100),
    .dest_out(keyboard_sync)
);

assign gba_keys = sw_sync[9:0] |
                  (sw_sync[13] ? 10'b0 : keyboard_sync);

endmodule
