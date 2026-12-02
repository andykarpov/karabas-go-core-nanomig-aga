`timescale 1ns / 1ps
`default_nettype wire

/*-------------------------------------------------------------------------------------------------------------------
--
-- https://github.com/andykarpov/karabas-go
--
-- NanoMig (Minimig, Amiga 500 OCS/ECS) core for Karabas-Go Mini rev.G
--
-- Memory: the two 2Mx8 SRAM chips are used as one 2Mx16 SRAM (4 MB), like the async SRAM
-- of the original Minimig board:
--   Minimig ram_address[22:1] uses the 512 KB segments 0-3 (chip RAM, $000000) and 12-15
--   (slow RAM at $C00000, Kickstart at $F80000). MA = {ram_address[22], ram_address[20:1]}
--   folds them into the 8 segments of the SRAM: chip RAM 0-3, slow RAM 4-6, Kickstart 7.
-- Kickstart: any *.rom of the SD card, chosen in the OSD (the FL item Kickstart, /amiga/kick.rom
--   by default). The MCU sends it with the ioctl file loader at core start and when another file is
--   chosen; it goes to SRAM byte address 0x380000 + offset (segment 7) and the Amiga is held in
--   reset meanwhile. A 256 KB Kickstart (1.2, 1.3) is mirrored in the upper half of the segment,
--   as on the A500. The 68000 is big endian: even bytes go to the high byte (MD[15:8]).
-- Clock: the MSM6242B at $DC0000 (minimig.v); its time registers 0-12 are the RTC registers of
--   the mcu link (rtc_mode 3 in core_minig.json).
------------------------------------------------------------------------------------------------------------------*/

module karabas_minig_top #(
	parameter RESET_DELAY = 16'hFFFF // clk_sys cycles of cpu reset after the mcu is ready
) (
	input wire CLK_50MHZ,

	input wire TAPE_IN,
	output wire TAPE_OUT,

	output wire DAC_BCK,
	output wire DAC_WS,
	output wire DAC_DAT,

	output wire ADC_CLK,
	output wire ADC_BCK,
	output wire ADC_LRCK,
	input wire ADC_DOUT,

	input wire UART_RX,
	output wire UART_TX,
	output wire UART_CTS,

	output wire ESP32_SPI_CS_N,
	input wire ESP32_PCM_BCK,
	input wire ESP32_PCM_RLCK,
	input wire ESP32_PCM_DAT,

	output wire [2:0] WA,
	output wire [1:0] WCS_N,
	output wire WRD_N,
	output wire WWR_N,
	output wire WRESET_N,
	inout wire [15:0] WD,

	output wire [20:0] MA,
	inout wire [15:0] MD,
	output wire [1:0] MWR_N,
	output wire [1:0] MRD_N,

	output wire [1:0] SDR_BA,
	output wire [12:0] SDR_A,
	output wire SDR_CLK,
	output wire [1:0] SDR_DQM,
	output wire SDR_WE_N,
	output wire SDR_CAS_N,
	output wire SDR_RAS_N,
	inout wire [15:0] SDR_DQ,

	output wire SD_CS_N,
	output wire SD_DI,
	input wire SD_DO,
	output wire SD_CLK,
	input wire SD_DET_N,

	output wire FT_SPI_CS_N,
	output wire FT_SPI_SCK,
	input wire FT_SPI_MISO,
	output wire FT_SPI_MOSI,
	input wire FT_INT_N,
	input wire FT_CLK,
	output wire FT_CLK_OUT,
	input wire FT_DE,

	input wire [7:0] VGA_R,
	input wire [7:0] VGA_G,
	input wire [7:0] VGA_B,
	input wire VGA_HS,
	input wire VGA_VS,

	output wire [3:0] TMDS_P,
	output wire [3:0] TMDS_N,

	input wire MCU_CS_N,
	input wire MCU_SCK,
	input wire MCU_MOSI,
	output wire MCU_MISO,
	inout wire [5:0] MCU_IO, // [0] burst cs_n, [1] burst ready, [2] sd2 cs_n, [3] ft cs_n

	output wire MIDI_TX,

	output wire FLASH_CS_N,
	input wire FLASH_DO,
	output wire FLASH_DI,
	output wire FLASH_SCK,
	output wire FLASH_WP_N,
	output wire FLASH_HOLD_N
);

//---------- Unused peripherals ------------

assign TAPE_OUT = 1'b0;
assign ADC_CLK = 1'b0;
assign ADC_BCK = 1'b0;
assign ADC_LRCK = 1'b0;
assign UART_CTS = 1'b0;
assign ESP32_SPI_CS_N = 1'b1;
assign SD_CS_N = 1'b1;
assign SD_DI = 1'b1;
assign SD_CLK = 1'b0;
assign FT_SPI_CS_N = 1'b1;
assign FT_SPI_SCK = 1'b0;
assign FT_SPI_MOSI = 1'b0;
assign MIDI_TX = 1'b1;
assign FLASH_CS_N = 1'b1;
assign FLASH_DI = 1'b1;
assign FLASH_SCK = 1'b0;
assign FLASH_WP_N = 1'b1;
assign FLASH_HOLD_N = 1'b1;

//---------- Clock ------------

// 50 MHz * 17 / 30 = 28.333 MHz (PAL Amiga: 28.375 MHz)
wire clk_in, clkfb, clkfb_buf, clkout0, clkout1, locked;
wire clk_sys;

IBUFG u_clk_in (.I(CLK_50MHZ), .O(clk_in));

PLL_BASE #(
	.BANDWIDTH("OPTIMIZED"),
	.CLK_FEEDBACK("CLKFBOUT"),
	.COMPENSATION("SYSTEM_SYNCHRONOUS"),
	.DIVCLK_DIVIDE(1),
	.CLKFBOUT_MULT(17),
	.CLKFBOUT_PHASE(0.000),
	.CLKOUT0_DIVIDE(30),
	.CLKOUT0_PHASE(0.000),
	.CLKOUT0_DUTY_CYCLE(0.500),
	.CLKOUT1_DIVIDE(106),       // 850 / 106 = 8.02 MHz: FT_CLK_OUT
	.CLKOUT1_PHASE(0.000),
	.CLKOUT1_DUTY_CYCLE(0.500),
	.CLKIN_PERIOD(20.000),
	.REF_JITTER(0.010)
) u_pll (
	.CLKFBOUT(clkfb),
	.CLKOUT0(clkout0),
	.CLKOUT1(clkout1),
	.CLKOUT2(),
	.CLKOUT3(),
	.CLKOUT4(),
	.CLKOUT5(),
	.LOCKED(locked),
	.RST(1'b0),
	.CLKFBIN(clkfb_buf),
	.CLKIN(clk_in)
);

BUFG u_clkfb_buf (.I(clkfb), .O(clkfb_buf));
BUFG u_clk_sys (.I(clkout0), .O(clk_sys));

// the clock of the FT812: it must always have one (karabas-go-notes ft-clk-out-required)
wire clk_8;
BUFG u_clk_8 (.I(clkout1), .O(clk_8));
ODDR2 u_ft_clk (.Q(FT_CLK_OUT), .C0(clk_8), .C1(~clk_8), .CE(1'b1), .D0(1'b1), .D1(1'b0), .R(1'b0), .S(1'b0));

wire areset = ~locked;

//---------- MCU: link v2 (karabas-go-firmware docs/link_v2.md, kg_mcu2); INT on IO1 ------------

wire [3:0] rtc_a, rtc_wdata; // the MSM6242B registers of minimig (rtc_a 0-12 in kg_l2_rtc)
wire rtc_wr;
wire [7:0] rtc_rdata8;
wire mcu_busy;
wire dvi_only;
wire [55:0] hid_kbd;
wire [7:0] kb_status = hid_kbd[7:0], kb_dat0 = hid_kbd[15:8], kb_dat1 = hid_kbd[23:16], kb_dat2 = hid_kbd[31:24],
	kb_dat3 = hid_kbd[39:32], kb_dat4 = hid_kbd[47:40], kb_dat5 = hid_kbd[55:48];
wire [7:0] ms_x, ms_y, ms_b8;
wire [2:0] ms_b = ms_b8[2:0];
wire ms_wr;
wire [15:0] joy_l16, joy_r16;
wire [12:0] joy_l = joy_l16[12:0], joy_r = joy_r16[12:0];
wire matrix_cmd_wr;
wire [23:0] matrix_cmd;
wire [1:0] l2_ld_kind;
wire [7:0] l2_ld_data;
wire [31:0] l2_ld_addr;
wire l2_ld_active, l2_ld_wr;
wire [12*8-1:0] sw;
// the IDE drives of the MiST scheme: gayle / ide.v of minimig <-> the HDD target of kg_mcu2
wire hdd_cmd_req, hdd_dat_req, hdd_cdda_req;
wire [2:0] hdd_addr;
wire [15:0] hdd_data_out, hdd_data_in;
wire hdd_wr, hdd_status_wr, hdd_data_wr, hdd_data_rd, hdd_cdda_wr;
wire osd_wr, osd_en, osd_zoom;
wire [11:0] osd_waddr;
wire [7:0] osd_wdata;
wire [23:0] osd_fg, osd_bg;
wire [1:0] osd_alpha, osd_place;
wire [4:0] osd_px, osd_ph;
wire [3:0] osd_py;
wire [5:0] osd_pw;
// the disk images on the mounter of kg_mcu2 (the sector interface of img_sdc), see NanoMig below
wire [7:0] sdc_img_mounted, sdc_rd, sdc_wr;
wire [63:0] sdc_img_size;
wire [31:0] sdc_sector;
wire sdc_busy, sdc_done, sdc_byte_in_strobe;
wire [8:0] sdc_byte_addr;
wire [7:0] sdc_byte_in_data, sdc_byte_out_data;
wire img_active;
wire sdc_error;
wire [2:0] sdc_slot;

wire mcu_int;
assign MCU_IO[1] = mcu_int;
assign MCU_IO[0] = 1'bz;
assign MCU_IO[5:2] = 4'bzzzz;
// the switches: the index of an item in "osd" of core.json (the DF items of Mini G 0-3): 4 HDF0 (F),
// 5 Kickstart (FL), 6 Chipset, 7 Chip RAM, 8 Slow RAM, 9 Fast RAM, 10 Video, 11 Reset (nanomig-aga:
// no HDD0 and HDF1 items); defaults Chipset AGA, Chip RAM 2M, Slow RAM none
kg_mcu2 #(
	.SW_N(12),
	.SW_INIT({ 32'd0, 8'd3, 8'd3, 48'd0 }),
	.CS_FILTER(3),
	.ENABLE_OSD(1),
	.ENABLE_IMG(1),      // DF0-DF3 (slots 0-3)
	.ENABLE_HDD(1),      // the IDE drives (HDF0 slot 4): target 09, the firmware runs the ATA commands
	.IMG_OUT_LATENCY(3),
	.ENABLE_RTC(1),      // rtc_mode 3: the MSM6242B of minimig
	.ENABLE_AUX(1),      // the level meters of the dot matrix
	.ENABLE_FT(0),
	.ENABLE_SD2(0)
) mcu (
	.CLK(clk_sys),
	.N_RESET(~areset),

	.MCU_SCK(MCU_SCK),
	.MCU_MOSI(MCU_MOSI),
	.MCU_MISO(MCU_MISO),
	.MCU_SS(MCU_CS_N),
	.MCU_INT(mcu_int),
	.MCU_SPI_FT_SS(1'b1),
	.MCU_SPI_SD2_SS(1'b1),

	.SW(sw), .SW_WR(), .SW_INDEX(), .SW_VALUE(), .HW_ID(), .DVI_ONLY(dvi_only), .CORE_BUILD(), .FW_BUILD(),
	.BUSY(mcu_busy), .BTNS(), .RELOAD_REQ(1'b0), .RELOAD_CORE(8'd0),

	.KBD(hid_kbd), .KBD_WR(), .PS2_CODE(), .PS2_KIND(), .PS2_WR(),
	.MS_X(ms_x), .MS_Y(ms_y), .MS_Z(), .MS_B(ms_b8), .MS_WR(ms_wr),
	.JOY_L(joy_l16), .JOY_R(joy_r16), .JOY_WR(),
	.PS2_CMD(16'h0000), .PS2_CMD_WR(1'b0),

	.LD_KIND(l2_ld_kind), .LD_SLOT(), .LD_SIZE(), .LD_START(), .LD_ACTIVE(l2_ld_active), .LD_END(),
	.LD_ADDR(l2_ld_addr), .LD_DATA(l2_ld_data), .LD_WR(l2_ld_wr), .LD_READY(1'b1),

	.OSD_WR(osd_wr), .OSD_WADDR(osd_waddr), .OSD_WDATA(osd_wdata), .OSD_EN(osd_en),
	.OSD_FG(osd_fg), .OSD_BG(osd_bg), .OSD_ALPHA(osd_alpha), .OSD_PX(osd_px), .OSD_PY(osd_py),
	.OSD_PW(osd_pw), .OSD_PH(osd_ph), .OSD_PLACE(osd_place), .OSD_ZOOM(osd_zoom),

	.SDC_IMG_MOUNTED(sdc_img_mounted), .SDC_IMG_SIZE(sdc_img_size),
	.SDC_RD(sdc_rd), .SDC_WR(sdc_wr), .SDC_SECTOR(sdc_sector),
	.SDC_BUSY(sdc_busy), .SDC_DONE(sdc_done), .SDC_ERROR(sdc_error), .SDC_SLOT(sdc_slot),
	.SDC_BYTE_IN_STROBE(sdc_byte_in_strobe), .SDC_BYTE_ADDR(sdc_byte_addr),
	.SDC_BYTE_IN_DATA(sdc_byte_in_data), .SDC_BYTE_OUT_DATA(sdc_byte_out_data),
	.IMG_WP(), .IMG_PHYS_WR(), .IMG_PHYS(), .IMG_FLUSH(), .FDD_CHNG_WR(), .FDD_CHNG(),
	.FDD_CHNG_REQ(1'b0), .FDD_CHNG_DS(2'd0),
	.BK_MOUNT(1'b0), .BK_FLUSHED(1'b0), .BK_SLOT(3'd0), .BK_SIZE(32'd0), .BK_KIND(8'd0), .BK_RESULT(8'd0),
	.IMG_ACTIVE(img_active),

	.PORT_OUT_DATA(), .PORT_OUT_WR(), .PORT_OUT_READY(4'b1111), .PORT_IN_DATA(32'd0), .PORT_IN_WR(4'd0),
	.PORT_CFG(128'd0), .PORT_IN_FULL(), .PORT_STAT(), .PORT_STAT_WR(),
	.RTC_A({ 4'h0, rtc_a }), .RTC_DI({ 4'h0, rtc_wdata }), .RTC_CS(rtc_wr), .RTC_WR_N(~rtc_wr), .RTC_DO(rtc_rdata8),
	.MATRIX_CMD(matrix_cmd), .MATRIX_CMD_WR(matrix_cmd_wr), .DEBUG_ADDR(16'd0), .DEBUG_DATA(16'd0),
	.RPC_A(11'd0), .RPC_WE(1'b0), .RPC_WD(8'd0), .RPC_RD(),
	.HDD_CE(1'b1), .HDD_CMD_REQ(hdd_cmd_req), .HDD_DAT_REQ(hdd_dat_req), .HDD_CDDA_REQ(hdd_cdda_req),
	.HDD_DATA_IN(hdd_data_in), .HDD_ADDR(hdd_addr), .HDD_DATA_OUT(hdd_data_out), .HDD_WR(hdd_wr),
	.HDD_STATUS_WR(hdd_status_wr), .HDD_DATA_WR(hdd_data_wr), .HDD_DATA_RD(hdd_data_rd),
	.HDD_CDDA_WR(hdd_cdda_wr),

	.FT_SPI_ON(), .FT_VGA_ON(), .FT_RESET(), .FT_SCK(), .FT_MOSI(), .FT_MISO(1'b1), .FT_CS_N(),
	.SD2_SCK(), .SD2_MOSI(), .SD2_MISO(1'b1), .SD2_CS_N()
);

// the loads of v2: LD kind 0 the ROMs of the core file, kind 2 the Kickstart file (FL slot 7):
// the rom loader signals of v1 (ioctl_act for the Kickstart, as before)
wire romloader_act = l2_ld_active && l2_ld_kind == 2'd0;
wire ioctl_act = l2_ld_active && l2_ld_kind == 2'd2;
wire romloader_wr = l2_ld_wr && (l2_ld_kind == 2'd0 || l2_ld_kind == 2'd2);
wire [31:0] romloader_addr = l2_ld_addr;
wire [7:0] romloader_data = l2_ld_data;

// the mouse: the MS_WR pulse of v2 as the toggle of v1 (hid_amiga takes a change of it)
reg ms_upd = 1'b0;
always @(posedge clk_sys) if (ms_wr) ms_upd <= ~ms_upd;

//---------- Soft switches (the SW registers of kg_mcu2) ------------

wire [1:0] sw_chipset = sw[6*8 +: 2];   // 0 = OCS-A500, 1 = OCS-A1000, 2 = ECS, 3 = AGA
wire [1:0] sw_chipmem = sw[7*8 +: 2];   // 0 = 512K, 1 = 1M, 2 = 1.5M, 3 = 2M
wire [1:0] sw_slowmem = sw[8*8 +: 2];   // 0 = none, 1 = 512K, 2 = 1M, 3 = 1.5M
wire [1:0] sw_fastmem = sw[9*8 +: 2];   // Zorro II fast RAM (sdram): 0 = none, 1 = 2M, 2 = 4M, 3 = 8M
wire       sw_ntsc = sw[10*8];
wire       sw_reset = sw[11*8];  // nanomig-aga: no HDD0 / HDF1 items, the indices after them moved down

//---------- Keyboard and mouse ------------

wire kbd_mouse_level;
wire [1:0] kbd_mouse_type;
wire [7:0] kbd_mouse_data;
wire [2:0] mouse_buttons;
wire kbd_reset;

hid_amiga hid_amiga(
	.clk(clk_sys),
	.reset(areset),

	.kb_status(kb_status),
	.kb_dat0(kb_dat0),
	.kb_dat1(kb_dat1),
	.kb_dat2(kb_dat2),
	.kb_dat3(kb_dat3),
	.kb_dat4(kb_dat4),
	.kb_dat5(kb_dat5),

	.ms_x(ms_x),
	.ms_y(ms_y),
	.ms_b(ms_b),
	.ms_upd(ms_upd),

	.kbd_mouse_level(kbd_mouse_level),
	.kbd_mouse_type(kbd_mouse_type),
	.kbd_mouse_data(kbd_mouse_data),
	.mouse_buttons(mouse_buttons),
	.kbd_reset(kbd_reset)
);

//---------- Joysticks ------------

// mcu JOY_L / JOY_R: [0] connected, [1] up, [2] down, [3] left, [4] right, [5] start, [6] A,
// [7] B, [8] C, [9] X, [10] Y, [11] Z, [12] mode.
// nanomig joystick0 / joystick1: [7:0] fire4, fire3, fire2, fire, up, down, left, right.
// joystick0 is Amiga port 2 (the joystick port), joystick1 port 1, which the usb mouse shares:
// userio switches port 1 to the joystick on its fire button and back to the mouse on the left
// mouse button.
wire [7:0] joy0 = { joy_l[5], joy_l[8], joy_l[7], joy_l[6], joy_l[1], joy_l[2], joy_l[3], joy_l[4] };
wire [7:0] joy1 = { joy_r[5], joy_r[8], joy_r[7], joy_r[6], joy_r[1], joy_r[2], joy_r[3], joy_r[4] };

//---------- Reset ------------

// the Amiga is held in reset while the mcu loads the core roms or the Kickstart file, by F12 and
// until the sdram (fast ram) is initialised
wire fastram_init_done;
wire cpu_reset_req = areset | mcu_busy | romloader_act | ioctl_act | sw_reset | kbd_reset | ~fastram_init_done;
reg [15:0] reset_cnt = 16'hFFFF;
always @(posedge clk_sys) begin
	if (cpu_reset_req)
		reset_cnt <= RESET_DELAY;
	else if (reset_cnt != 0)
		reset_cnt <= reset_cnt - 16'd1;
end
wire cpu_reset = |reset_cnt;

//---------- NanoMig ------------

wire [7:0] fdc_rd, fdc_wr;     // nanomig: the floppies, sdc index 0-3
wire [31:0] fdc_sector;
wire [7:0] fdc_out_data;
wire fastram_sel, fastram_lds, fastram_uds, fastram_wr, fastram_ready;
wire [23:1] fastram_addr;
wire [15:0] fastram_dout, fastram_din;

wire clk7_en, clk7n_en;
wire hs, vs;
wire [7:0] red, green, blue;
wire [14:0] audio_left, audio_right;

wire [15:0] ram_dout;
// AGA wide fetch (FMODE 1 / 3): the 3 words after the one read (A+1, A+2, A+3 in the aligned
// group of 4, as the sdram burst of MiST), read by the sram sequencer below
reg  [47:0] chip48 = 48'd0;
wire [23:1] ram_a;
wire _ram_bhe, _ram_ble, _ram_we, _ram_oe;
reg  [15:0] ram_din;

// { -, aga, ecs, a1k, ntsc, - } (minimig.v: ecs = |[4:3], aga = [4]); master had sw_chipset in [3:2]
wire [5:0] chipset_config = { 1'b0, sw_chipset == 2'd3, sw_chipset == 2'd2, sw_chipset == 2'd1, sw_ntsc, 1'b0 };
wire [7:0] memory_config = { 4'b0000, sw_slowmem, sw_chipmem };
wire [2:0] fastram_config = { 1'b0, sw_fastmem };
wire [3:0] floppy_config = { drives, 2'b00 }; // drives - 1, no write protect, no turbo
wire [3:0] video_config = 4'b0000; // Amber filters off, scanlines not built
// Gayle on with the master of the primary channel (HDF0): the firmware answers its commands, with
// an error while it has no image (as MiST)
wire [5:0] ide_config = 6'b000_011;

// the floppy drives the Amiga finds: DF0 up to the highest DF with an image, taken while the Amiga
// is in reset (it looks for the drives once, at its start)
reg [3:1] df_img = 3'b000;
reg [1:0] drives = 2'd0;       // drives - 1
always @(posedge clk_sys) begin : drives_blk
	integer n;
	for (n = 1; n < 4; n = n + 1)
		if (sdc_img_mounted[n])
			df_img[n] <= (sdc_img_size != 64'd0);
	if (cpu_reset)
		drives <= df_img[3] ? 2'd3 : df_img[2] ? 2'd2 : df_img[1] ? 2'd1 : 2'd0;
end

// img_sdc serves the floppies only (sdc index 0-3): the HDF images go through the HDD target
wire fdc_own = (sdc_slot[2] == 1'b0);
assign sdc_rd = { 4'b0000, fdc_rd[3:0] };
assign sdc_wr = { 4'b0000, fdc_wr[3:0] };
assign sdc_sector = fdc_sector;
assign sdc_byte_out_data = fdc_out_data;

nanomig nanomig(
	.clk_sys(clk_sys),
	.reset(cpu_reset),
	.por(areset),

	.clk7_en(clk7_en),
	.clk7n_en(clk7n_en),
	.cpu_nrst_out(),

	.pwr_led(),
	.fdd_led(),
	.hdd_led(),

	.hs(hs),
	.vs(vs),
	.r(red),
	.g(green),
	.b(blue),

	.memory_config(memory_config),
	.fastram_config(fastram_config),
	.chipset_config(chipset_config),
	.floppy_config(floppy_config),
	.floppy_ext(8'd0),             // no floppy connector
	.floppy_ext_chg(4'd0),
	.fdd_in(4'd0),
	.fdd_out(),
	.fdd_chng_req(),
	.fdd_chng_in(5'd0),
	.fdd_dbg(),
	.video_config(video_config),
	.ide_config(ide_config),

	.audio_left(audio_left),
	.audio_right(audio_right),

	.mouse_buttons(mouse_buttons),
	.kbd_mouse_level(kbd_mouse_level),
	.kbd_mouse_type(kbd_mouse_type),
	.kbd_mouse_data(kbd_mouse_data),
	.joystick0(joy0),
	.joystick1(joy1),

	.uart_tx(UART_TX),
	.uart_rx(UART_RX),

	// the floppies only: the IDE drives of nanomig.v (sdc index 4-5) are not used, the HDD target is
	.sdc_img_mounted({ 4'b0000, sdc_img_mounted[3:0] }),
	.sdc_img_size(sdc_img_size),
	.sdc_rd(fdc_rd),
	.sdc_wr(fdc_wr),
	.sdc_sector(fdc_sector),
	.sdc_busy(sdc_busy & fdc_own),
	.sdc_done(sdc_done & fdc_own),
	.sdc_byte_in_strobe(sdc_byte_in_strobe & fdc_own),
	.sdc_byte_addr(sdc_byte_addr),
	.sdc_byte_in_data(sdc_byte_in_data),
	.sdc_byte_out_data(fdc_out_data),

	.ram_data(ram_dout),
	.ramdata_in(ram_din),
	.chip48(chip48),
	.refresh(),
	.ram_address(ram_a),
	._ram_bhe(_ram_bhe),
	._ram_ble(_ram_ble),
	._ram_we(_ram_we),
	._ram_oe(_ram_oe),

	// Zorro II fast ram on the sdram
	.fastram_sel(fastram_sel),
	.fastram_addr(fastram_addr),
	.fastram_lds(fastram_lds),
	.fastram_uds(fastram_uds),
	.fastram_dout(fastram_dout),
	.fastram_din(fastram_din),
	.fastram_wr(fastram_wr),
	.fastram_ready(fastram_ready),

	// the IDE drives of Gayle (gayle.v / ide.v): the HDD target of kg_mcu2
	.hdd_cmd_req(hdd_cmd_req),
	.hdd_dat_req(hdd_dat_req),
	.hdd_addr(hdd_addr),
	.hdd_data_out(hdd_data_out),
	.hdd_data_in(hdd_data_in),
	.hdd_wr(hdd_wr),
	.hdd_status_wr(hdd_status_wr),
	.hdd_data_wr(hdd_data_wr),
	.hdd_data_rd(hdd_data_rd),

	.rtc_a(rtc_a),
	.rtc_wr(rtc_wr),
	.rtc_wdata(rtc_wdata),
	.rtc_rdata(rtc_rdata8[3:0])
);

// the CF card slot is not used (nanomig-aga: no CF card, the HDD is the MiST scheme): the card in reset,
// no cycles, the bus not driven
assign WA = 3'd0;
assign WCS_N = 2'b11;
assign WRD_N = 1'b1;
assign WWR_N = 1'b1;
assign WRESET_N = 1'b0;
assign WD = 16'bzzzzzzzzzzzzzzzz;

//---------- CD audio of the ATAPI drive (cdda_fifo of MinimigAGA-MiST) ------------

// 44.1 kHz clock enable: clk_sys = 85 MHz / 3 exactly, so 44100 * 3 / 85 MHz per clock
reg cen_44100 = 1'b0;
reg [26:0] cen_44100_cnt = 27'd0;
always @(posedge clk_sys) begin
	cen_44100 <= 1'b0;
	if (cen_44100_cnt >= 27'd85000000 - 27'd132300) begin
		cen_44100_cnt <= cen_44100_cnt + 27'd132300 - 27'd85000000;
		cen_44100 <= 1'b1;
	end
	else
		cen_44100_cnt <= cen_44100_cnt + 27'd132300;
end

wire [15:0] cdda_l, cdda_r;
cdda_fifo cdda_fifo(
	.clk_sys(clk_sys),
	.clk_en(1'b1),
	.cen_44100(cen_44100),
	.reset(cpu_reset),
	.hdd_cdda_req(hdd_cdda_req),
	.hdd_cdda_wr(hdd_cdda_wr),
	.hdd_data_out(hdd_data_out),
	.cdda_l(cdda_l),
	.cdda_r(cdda_r)
);

//---------- Fast RAM: the sdram at clk_sys, its clock inverted ------------

fastram_sdram fastram_sdram(
	.clk(clk_sys),
	.reset(areset),

	.sel(fastram_sel),
	.addr(fastram_addr),
	.lds(fastram_lds),
	.uds(fastram_uds),
	.wr(fastram_wr),
	.din(fastram_din),
	.dout(fastram_dout),
	.ready(fastram_ready),
	.init_done(fastram_init_done),

	.sd_ba(SDR_BA),
	.sd_a(SDR_A),
	.sd_dqm(SDR_DQM),
	.sd_ras_n(SDR_RAS_N),
	.sd_cas_n(SDR_CAS_N),
	.sd_we_n(SDR_WE_N),
	.sd_dq(SDR_DQ)
);

// a command put out at a rising edge of clk_sys is in the middle of its sdram clock
ODDR2 #(.DDR_ALIGNMENT("NONE"), .INIT(1'b0), .SRTYPE("SYNC")) u_sdr_clk (
	.Q(SDR_CLK),
	.C0(clk_sys),
	.C1(~clk_sys),
	.CE(1'b1),
	.D0(1'b0),
	.D1(1'b1),
	.R(1'b0),
	.S(1'b0)
);

//---------- Disk images: the mounter of kg_mcu2 (above) ------------

//---------- SRAM ------------

// 28 MHz phase counter of the 7 MHz bus cycle, as NanoMig's sdram sync (cyc 0 follows clk7_en).
// Minimig drives the address and the read/write request at the start of the cycle and takes the
// read data at its end:
//   cyc 0 edge: address and read output enable
//   cyc 1 edge: read data latched (address out for ~35 ns, 10 ns SRAM); write data and byte
//               write strobes (low for two clocks)
//   cyc 3 edge: write strobes released
// Minimig takes the read data at the cyc 2 edge (one clock later the cpu gets the data of the
// previous read).
reg [1:0] cyc = 2'd0;
always @(posedge clk_sys) begin
	if (clk7_en)
		cyc <= 2'd0;
	else
		cyc <= cyc + 2'd1;
end

reg [20:0] sram_a = 21'd0;
reg [15:0] sram_d = 16'd0;
reg        sram_drive = 1'b0;
reg [1:0]  sram_wr_n = 2'b11; // [1] high byte MD[15:8], [0] low byte MD[7:0]
reg [1:0]  sram_rd_n = 2'b11;
reg [15:0] w48_1 = 16'd0, w48_2 = 16'd0; // AGA: words A+1, A+2 of a read

// rom loader: one byte per ROMLOAD_WR, at least ~250 ns apart. The ioctl loader (the Kickstart
// file) uses the same signals with the file offset as the address: it goes to segment 7, and a
// byte past 512 KB is dropped (it would wrap onto the start of the rom).
reg [1:0] ld_cnt = 2'd0;
wire ld_act = romloader_act | ioctl_act;
wire [21:0] ld_addr = { romloader_addr[21:19] | {3{ioctl_act}}, romloader_addr[18:0] };
wire ld_wr = romloader_wr & ~(ioctl_act & |romloader_addr[31:19]);

// a Kickstart loaded into the lower 256 KB of segment 7 only (1.2, 1.3) is mirrored into the
// upper 256 KB: the A500 sees a 256 KB rom at both $F80000 and $FC0000. A 512 KB rom writes both
// halves.
reg kick_lo = 1'b0, kick_hi = 1'b0;
wire kick_mirror = kick_lo & ~kick_hi;
reg ld_act_d = 1'b0;
always @(posedge clk_sys) begin
	ld_act_d <= ld_act;
	if (ld_act && !ld_act_d) begin
		kick_lo <= 1'b0;
		kick_hi <= 1'b0;
	end
	else if (ld_act && ld_wr && ld_addr[21:19] == 3'b111) begin
		if (ld_addr[18])
			kick_hi <= 1'b1;
		else
			kick_lo <= 1'b1;
	end
end

always @(posedge clk_sys) begin
	if (ld_act) begin
		sram_rd_n <= 2'b11;
		if (ld_wr) begin
			sram_a <= ld_addr[21:1];
			sram_d <= { romloader_data, romloader_data };
			sram_drive <= 1'b1;
			ld_cnt <= 2'd3;
		end
		else if (ld_cnt != 2'd0)
			ld_cnt <= ld_cnt - 2'd1;

		if (ld_cnt == 2'd3)
			sram_wr_n <= ld_addr[0] ? 2'b10 : 2'b01; // even byte -> high byte
		else if (ld_cnt == 2'd1)
			sram_wr_n <= 2'b11;
	end
	else begin
		ld_cnt <= 2'd0;
		case (cyc)
			2'd0: begin
				sram_a <= { ram_a[22], ram_a[20:19], ram_a[18] & ~(kick_mirror & ram_a[22] & ram_a[20] & ram_a[19]), ram_a[17:1] };
				sram_rd_n <= _ram_oe ? 2'b11 : 2'b00;
				sram_drive <= 1'b0;
				sram_wr_n <= 2'b11;
			end
			2'd1: begin
				if (sram_rd_n == 2'b00)
					ram_din <= MD;
				sram_d <= ram_dout;
				if (!_ram_we) begin
					sram_rd_n <= 2'b11;
					sram_drive <= 1'b1;
					sram_wr_n <= { _ram_bhe, _ram_ble };
				end
				else if (sram_rd_n == 2'b00)
					sram_a[1:0] <= sram_a[1:0] + 2'd1;  // AGA: word A+1
			end
			2'd2: begin
				if (sram_rd_n == 2'b00) begin
					w48_1 <= MD;
					sram_a[1:0] <= sram_a[1:0] + 2'd1;  // A+2
				end
			end
			2'd3: begin
				sram_wr_n <= 2'b11;
				if (sram_rd_n == 2'b00) begin
					w48_2 <= MD;
					sram_a[1:0] <= sram_a[1:0] + 2'd1;  // A+3
				end
			end
		endcase
		// A+3 is taken at the cyc 0 edge of the next cycle (sram_rd_n is still that of the read;
		// the new address goes out at the same edge). Denise takes data16 at clk7_en (the cyc 3
		// edge) and { data16, chip48 } into BPLxDAT at the clk7n_en two clocks later (the cyc 1
		// edge of the next cycle), so chip48 is set one clock before it and holds for 4 clocks.
		if (cyc == 2'd0 && sram_rd_n == 2'b00)
			chip48 <= { w48_1, w48_2, MD };
	end
end

assign MA = sram_a;
assign MD = sram_drive ? sram_d : 16'bzzzzzzzzzzzzzzzz;
assign MWR_N = sram_wr_n;
assign MRD_N = sram_rd_n;

//---------- Video ------------

// Amber doubles the Amiga lines: 908 x 625 (PAL) at 28 MHz, about 576p 50 Hz. The visible
// 720 x 576 window starts 162 clocks after the hsync and 46 lines after the vsync (falling
// edges), as NanoMig's video_analyzer places the HDMI frame.
localparam H_START = 162;
localparam V_START = 46;

reg hs_d = 1'b1, vs_d = 1'b1;
reg [10:0] hcnt = 11'd0;
reg [9:0] vcnt = 10'd0;
always @(posedge clk_sys) begin
	hs_d <= hs;
	if (hs_d && !hs) begin
		hcnt <= 11'd0;
		vs_d <= vs;
		if (vs_d && !vs)
			vcnt <= 10'd0;
		else if (vcnt != 10'h3FF)
			vcnt <= vcnt + 10'd1;
	end
	else if (hcnt != 11'h7FF)
		hcnt <= hcnt + 11'd1;
end

wire video_de = (hcnt >= H_START) && (hcnt < H_START + 720) && (vcnt >= V_START) && (vcnt < V_START + 576);

reg [23:0] hdmi_rgb;
reg hdmi_hs, hdmi_vs, hdmi_de;
always @(posedge clk_sys) begin
	hdmi_rgb <= !video_de ? 24'h000000 : { red, green, blue };
	hdmi_hs <= hs;
	hdmi_vs <= vs;
	hdmi_de <= video_de;
end

//---------- Audio ------------

// the A500 low-pass (4.5 kHz) and 16-bit signed samples at the NanoMig level (full scale -6 dB)
wire [15:0] paula_l, paula_r;
audio_filter audio_filter(
	.clk(clk_sys),
	.in_l(audio_left),
	.in_r(audio_right),
	.out_l(paula_l),
	.out_r(paula_r)
);

// + the CD audio at -6 dB (the level of Paula), clipped
function [15:0] mix_sat;
	input [15:0] a;
	input [15:0] b;
	reg [16:0] sum;
	begin
		sum = { a[15], a } + { {2{b[15]}}, b[15:1] };
		mix_sat = (sum[16] != sum[15]) ? (sum[16] ? 16'h8000 : 16'h7FFF) : sum[15:0];
	end
endfunction
reg [15:0] audio_l = 16'd0, audio_r = 16'd0;
always @(posedge clk_sys) begin
	audio_l <= mix_sat(paula_l, cdda_l);
	audio_r <= mix_sat(paula_r, cdda_r);
end

// level meters of the mcu
audio_peaks audio_peaks(
	.clk(clk_sys),
	.audio_l(audio_l),
	.audio_r(audio_r),
	.cmd_wr(matrix_cmd_wr),
	.cmd(matrix_cmd)
);

// the bitmap OSD of link v2 (kg_l2_osd_overlay): centred in de, 2 clocks of latency with its syncs and de
wire [23:0] osd_rgb;
wire osd_hs, osd_vs, osd_de;
kg_l2_osd_overlay osd (
	.wclk(clk_sys),
	.osd_wr(osd_wr), .osd_waddr(osd_waddr), .osd_wdata(osd_wdata), .osd_en(osd_en),
	.osd_fg(osd_fg), .osd_bg(osd_bg), .osd_alpha(osd_alpha), .osd_px(osd_px), .osd_py(osd_py),
	.osd_pw(osd_pw), .osd_ph(osd_ph), .osd_place(osd_place), .osd_zoom(osd_zoom),
	.icon_on(8'd0), .icon_act(8'd0),
	.clk(clk_sys),
	.rgb_i(hdmi_rgb), .hs_i(hdmi_hs), .vs_i(hdmi_vs), .de_i(hdmi_de),
	.rgb_o(osd_rgb), .hs_o(osd_hs), .vs_o(osd_vs), .de_o(osd_de)
);

zhdmi_top #(.SAMPLERATE(48000)) zhdmi_top(
	.clk(clk_sys),
	.ds80(1'b0),
	.reset(areset),
	.vga_rgb(osd_rgb),
	.vga_hs(osd_hs),
	.vga_vs(osd_vs),
	.vga_de(osd_de),
	.audio_en(~dvi_only),
	.audio_l(audio_l),
	.audio_r(audio_r),
	.tmds_p(TMDS_P),
	.tmds_n(TMDS_N)
);

kg_pcm5102 #(.DIV_BITS(2)) pcm5102(
	.clk(clk_sys),
	.reset(areset),
	.left(audio_l),
	.right(audio_r),
	.din(DAC_DAT),
	.bck(DAC_BCK),
	.lrck(DAC_WS)
);

endmodule
