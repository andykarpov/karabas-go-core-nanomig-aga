`timescale 1ns / 1ps

/*
 tb_hdd_mist.v

 The IDE drive of the MiST scheme, core side: gayle.v / ide.v / ide_fifo.v of MinimigAGA-MiST and
 kg_mcu2 with the HDD target (kg_l2_hdd, target 09) at 28 MHz, a model of the firmware on the mcu
 link that does what hdd.c of mist-firmware does (ATA_IdentifyDevice, ATA_ReadSectors,
 ATA_WriteSectors: the same task file writes and status values, CMD_IDECMD / CMD_IDEDAT as the
 STATUS bits of the target), and a model of the 68000 bus as scsi.device drives Gayle (registers
 at $DA2000 + 4n on the high byte, the data port as words, the Gayle interrupt at $DA9000 /
 $DAA000). Checked:
 - IDENTIFY: DRQ, the interrupt, 256 words as the firmware sent them (the low byte first on the
   link, so the Amiga sees the bytes swapped as on a real Gayle);
 - READ SECTORS of 2 (LBA 1): a DRQ and an interrupt per sector, the data of the image, the task
   file of the end, BSY / DRQ off;
 - WRITE SECTORS of 1 (LBA 3): DRQ, the words reach the image, the interrupt of the end;
 - an unknown command: ERR and the interrupt.
 Prints "tb_hdd_mist: 0 errors".
*/

module tb_hdd_mist;

parameter SCK_HALF = 41;     // 12 MHz sck, as the firmware
parameter CLK_HALF = 17.65;  // 28.33 MHz

reg clk = 1'b0;
always #(CLK_HALF) clk = ~clk;

integer errors = 0;
task check(input [255:0] what, input [63:0] got, input [63:0] want);
	if (got !== want) begin
		$display("ERROR %0s: got %h, want %h", what, got, want);
		errors = errors + 1;
	end
endtask

reg [1:0] c7 = 2'd0;
always @(posedge clk) c7 <= c7 + 2'd1;
wire clk7_en = c7 == 2'd3;

// ---------------- Gayle and the 68000 bus ----------------
reg reset = 1'b1;
reg [23:1] cpu_a = 23'd0;
reg [15:0] cpu_d = 16'd0;
reg cpu_rd = 1'b0, cpu_hwr = 1'b0, cpu_lwr = 1'b0;
wire sel_ide = cpu_a[23:16] == 8'hDA;
wire sel_gayle = cpu_a[23:16] == 8'hDE;
wire [15:0] gayle_dout;
wire gayle_irq, gayle_nrdy;

wire hdd_cmd_req, hdd_dat_req;
wire [2:0] hdd_addr;
wire [15:0] hdd_data_out, hdd_data_in;
wire hdd_wr, hdd_status_wr, hdd_data_wr, hdd_data_rd;

gayle GAYLE1(
	.clk(clk), .clk7_en(clk7_en), .reset(reset),
	.address_in(cpu_a), .data_in(cpu_d), .data_out(gayle_dout),
	.rd(cpu_rd), .hwr(cpu_hwr), .lwr(cpu_lwr),
	.sel_ide(sel_ide), .sel_gayle(sel_gayle), .irq(gayle_irq), .nrdy(gayle_nrdy),
	.hdd0_ena(2'b01), .hdd1_ena(2'b00),
	.hdd_cmd_req(hdd_cmd_req), .hdd_dat_req(hdd_dat_req), .hdd_data_in(hdd_data_in),
	.hdd_addr(hdd_addr), .hdd_data_out(hdd_data_out), .hdd_wr(hdd_wr),
	.hdd_status_wr(hdd_status_wr), .hdd_data_wr(hdd_data_wr), .hdd_data_rd(hdd_data_rd),
	.hd_fwr(), .hd_frd(), .hdd_step()
);

// a bus cycle: 8 clocks of strobe (a 68000 cycle at 7 MHz is 4 periods), the data in the last
// clock (as the bridge takes it), waits while nrdy
task bus_wr(input [23:0] a, input [15:0] v);
	begin
		@(posedge clk); #1; cpu_a = a[23:1]; cpu_d = v; cpu_hwr = 1'b1; cpu_lwr = 1'b1;
		repeat (8) @(posedge clk);
		#1; cpu_hwr = 1'b0; cpu_lwr = 1'b0; cpu_a = 23'd0;
		repeat (4) @(posedge clk);
	end
endtask
task bus_rd(input [23:0] a, output [15:0] v);
	begin
		@(posedge clk); #1; cpu_a = a[23:1]; cpu_rd = 1'b1;
		repeat (8) @(posedge clk);
		while (gayle_nrdy) @(posedge clk);
		#1; v = gayle_dout;
		cpu_rd = 1'b0; cpu_a = 23'd0;
		repeat (4) @(posedge clk);
	end
endtask
// the task file of the primary channel, 8-bit speed area ($DA2000), register n at + 4n
task tf_wr(input [2:0] r, input [7:0] v);
	bus_wr(24'hDA2000 + 4 * r, { v, 8'h00 });
endtask
task tf_rd(input [2:0] r, output [7:0] v);
	reg [15:0] w;
	begin
		bus_rd(24'hDA2000 + 4 * r, w);
		v = w[15:8];
	end
endtask

// ---------------- kg_mcu2 with the HDD target ----------------
reg sck = 1'b0, mosi = 1'b0, ss = 1'b1;
wire miso, int_line;

kg_mcu2 #(.ENABLE_OSD(0), .ENABLE_HDD(1)) mcu(
	.CLK(clk), .N_RESET(1'b1),
	.MCU_SCK(sck), .MCU_MOSI(mosi), .MCU_MISO(miso), .MCU_SS(ss), .MCU_INT(int_line),
	.MCU_SPI_FT_SS(1'b1), .MCU_SPI_SD2_SS(1'b1),
	.SW(), .SW_WR(), .SW_INDEX(), .SW_VALUE(), .HW_ID(), .DVI_ONLY(), .CORE_BUILD(), .FW_BUILD(),
	.BUSY(), .BTNS(), .RELOAD_REQ(1'b0), .RELOAD_CORE(8'd0),
	.KBD(), .KBD_WR(), .PS2_CODE(), .PS2_KIND(), .PS2_WR(), .MS_X(), .MS_Y(), .MS_Z(), .MS_B(),
	.MS_WR(), .JOY_L(), .JOY_R(), .JOY_WR(), .PS2_CMD(16'd0), .PS2_CMD_WR(1'b0),
	.LD_KIND(), .LD_SLOT(), .LD_SIZE(), .LD_START(), .LD_ACTIVE(), .LD_END(), .LD_ADDR(),
	.LD_DATA(), .LD_WR(), .LD_READY(1'b1),
	.OSD_WR(), .OSD_WADDR(), .OSD_WDATA(), .OSD_EN(), .OSD_FG(), .OSD_BG(), .OSD_ALPHA(),
	.OSD_PX(), .OSD_PY(), .OSD_PW(), .OSD_PH(), .OSD_PLACE(), .OSD_ZOOM(),
	.SDC_IMG_MOUNTED(), .SDC_IMG_SIZE(), .SDC_RD(8'd0), .SDC_WR(8'd0), .SDC_SECTOR(32'd0),
	.SDC_BUSY(), .SDC_DONE(), .SDC_ERROR(), .SDC_SLOT(), .SDC_BYTE_IN_STROBE(), .SDC_BYTE_ADDR(),
	.SDC_BYTE_IN_DATA(), .SDC_BYTE_OUT_DATA(8'd0), .IMG_WP(), .IMG_PHYS_WR(), .IMG_PHYS(),
	.IMG_FLUSH(), .FDD_CHNG_WR(), .FDD_CHNG(), .FDD_CHNG_REQ(1'b0), .FDD_CHNG_DS(2'd0), .IMG_ACTIVE(),
	.PORT_OUT_DATA(), .PORT_OUT_WR(), .PORT_OUT_READY(4'b1111),
	.PORT_IN_DATA(32'd0), .PORT_IN_WR(4'd0), .PORT_IN_FULL(), .PORT_CFG(128'd0),
	.PORT_STAT(), .PORT_STAT_WR(),
	.RPC_A(11'd0), .RPC_WE(1'b0), .RPC_WD(8'd0), .RPC_RD(),
	.HDD_CE(1'b1), .HDD_CMD_REQ(hdd_cmd_req), .HDD_DAT_REQ(hdd_dat_req), .HDD_CDDA_REQ(1'b0),
	.HDD_DATA_IN(hdd_data_in), .HDD_ADDR(hdd_addr), .HDD_DATA_OUT(hdd_data_out), .HDD_WR(hdd_wr),
	.HDD_STATUS_WR(hdd_status_wr), .HDD_DATA_WR(hdd_data_wr), .HDD_DATA_RD(hdd_data_rd),
	.HDD_CDDA_WR(),
	.RTC_A(8'd0), .RTC_DI(8'd0), .RTC_DO(), .RTC_CS(1'b0), .RTC_WR_N(1'b1),
	.MATRIX_CMD(24'd0), .MATRIX_CMD_WR(1'b0), .DEBUG_ADDR(16'd0), .DEBUG_DATA(16'd0),
	.FT_SPI_ON(), .FT_VGA_ON(), .FT_RESET(), .FT_SCK(), .FT_MOSI(), .FT_MISO(1'b1), .FT_CS_N(),
	.SD2_SCK(), .SD2_MOSI(), .SD2_MISO(1'b1), .SD2_CS_N()
);

// ---------------- the mcu: link packets ----------------
reg [7:0] tx [0:1100];
reg [7:0] rx [0:1100];
reg spi_lock = 1'b0;   // one packet at a time (the firmware model and the checks)

task xbyte(input [7:0] b, output [7:0] r);
	integer i;
	begin
		for (i = 7; i >= 0; i = i - 1) begin
			mosi = b[i];
			#(SCK_HALF); sck = 1'b1; r[i] = miso;
			#(SCK_HALF); sck = 1'b0;
		end
	end
endtask
task packet(input integer len);
	integer i;
	reg [7:0] r;
	begin
		ss = 1'b0; #(SCK_HALF);
		for (i = 0; i < len; i = i + 1) begin
			xbyte(tx[i], r);
			rx[i] = r;
		end
		#(SCK_HALF); ss = 1'b1; #500;
	end
endtask
task clear_tx;
	integer i;
	for (i = 0; i < 1100; i = i + 1) tx[i] = 8'h00;
endtask

// the primitives of hdd.c on target 09
reg [7:0] fpga_status;     // GetFPGAStatus: bit 0 CMD_IDECMD, bit 1 CMD_IDEDAT (STATUS of target 09)
task get_status;
	begin
		clear_tx; tx[0] = 8'h09; tx[1] = 8'h02; packet(4); fpga_status = rx[3];
	end
endtask
reg [7:0] tfr [0:7];
task read_tf;          // CMD_IDE_REGS_RD
	integer i;
	begin
		clear_tx; tx[0] = 8'h09; tx[1] = 8'h03; packet(3 + 16);
		for (i = 0; i < 8; i = i + 1) tfr[i] = rx[4 + 2 * i];
	end
endtask
task write_tf(input [7:0] e, input [7:0] cnt, input [7:0] sn, input [7:0] cl, input [7:0] ch, input [7:0] dh);
	begin
		clear_tx; tx[0] = 8'h09; tx[1] = 8'h04; tx[2] = 8'd1;
		tx[3] = e; tx[4] = cnt; tx[5] = sn; tx[6] = cl; tx[7] = ch; tx[8] = dh;
		packet(9);
	end
endtask
task write_status(input [7:0] st);
	begin
		clear_tx; tx[0] = 8'h09; tx[1] = 8'h05; tx[2] = st; packet(3);
	end
endtask

localparam ST_END = 8'h80, ST_IRQ = 8'h10, ST_RDY = 8'h08, ST_REQ = 8'h04, ST_ERR = 8'h01;

// the image: 8 sectors of 256 words
reg [15:0] img [0:2047];
// IDENTIFY words (what IdentifyDevice puts into sector_buffer)
function [15:0] id_word(input integer i);
	id_word = 16'h4000 + i * 3;
endfunction

task send_words_identify;   // the low byte first, as ATA_IdentifyDevice
	integer i;
	begin
		clear_tx; tx[0] = 8'h09; tx[1] = 8'h06;
		for (i = 0; i < 256; i = i + 1) begin
			tx[2 + 2 * i] = id_word(i) & 8'hFF;
			tx[3 + 2 * i] = id_word(i) >> 8;
		end
		packet(2 + 512);
	end
endtask
task send_sector(input integer lba);   // the bytes of the file in order
	integer i;
	begin
		clear_tx; tx[0] = 8'h09; tx[1] = 8'h06;
		for (i = 0; i < 256; i = i + 1) begin
			tx[2 + 2 * i] = img[lba * 256 + i] >> 8;
			tx[3 + 2 * i] = img[lba * 256 + i] & 8'hFF;
		end
		packet(2 + 512);
	end
endtask
task recv_sector(input integer lba);
	integer i;
	begin
		clear_tx; tx[0] = 8'h09; tx[1] = 8'h07; tx[2] = 8'h00; tx[3] = 8'h01;
		packet(5 + 512);
		for (i = 0; i < 256; i = i + 1) img[lba * 256 + i] = { rx[5 + 2 * i], rx[6 + 2 * i] };
	end
endtask

// HandleHDD of the firmware, on INT (SYS IRQ bit 9) or polling, as the main loop does
integer fw_cmds = 0;
task handle_hdd;
	integer lba, cnt;
	begin
		get_status;
		if ($test$plusargs("trace")) $display("%t fw: status %h", $time, fpga_status);
		if (fpga_status[0]) begin
			read_tf;
			if ($test$plusargs("trace")) $display("%t fw: tf %h %h %h %h %h %h %h", $time, tfr[1], tfr[2], tfr[3], tfr[4], tfr[5], tfr[6], tfr[7]);
			fw_cmds = fw_cmds + 1;
			lba = { tfr[5], tfr[4], tfr[3] };   // LBA mode, LBA 23..0
			cnt = tfr[2] == 8'd0 ? 256 : tfr[2];
			case (tfr[7])
				8'hEC: begin
					write_tf(8'h00, tfr[2], tfr[3], tfr[4], tfr[5], tfr[6]);
					write_status(ST_RDY);
					send_words_identify;
					write_status(ST_END | ST_IRQ);
				end
				8'h20: begin
					while (cnt != 0) begin
						write_status(ST_RDY);
						get_status;
						while (!fpga_status[0]) get_status;   // wait for the empty sector buffer
						cnt = cnt - 1;
						write_tf(8'h00, tfr[2], lba + 1, (lba + 1) >> 8, (lba + 1) >> 16, tfr[6]);
						write_status(ST_IRQ);
						send_sector(lba);
						lba = lba + 1;
					end
					write_status(ST_END);
				end
				8'h30: begin
					write_status(ST_REQ);
					while (cnt != 0) begin
						get_status;
						while (!fpga_status[1]) get_status;   // wait for the full write buffer
						recv_sector(lba);
						lba = lba + 1;
						cnt = cnt - 1;
						write_tf(8'h00, tfr[2], lba, lba >> 8, lba >> 16, tfr[6]);
						write_status(cnt != 0 ? ST_IRQ : (ST_END | ST_IRQ));
					end
				end
				default: begin
					write_tf(8'h04, tfr[2], tfr[3], tfr[4], tfr[5], tfr[6]);
					write_status(ST_END | ST_IRQ | ST_ERR);
				end
			endcase
		end
	end
endtask

reg fw_run = 1'b0;
always begin
	wait (fw_run && int_line);
	// SYS IRQ (ack 0): read the pending bits, then serve the target
	clear_tx; tx[0] = 8'h00; tx[1] = 8'h01; packet(6);
	if ($test$plusargs("trace")) $display("%t fw: SYS IRQ %h %h", $time, rx[5], rx[4]);
	if (rx[5] & 8'h02) handle_hdd;
	#200;
end

// ---------------- the 68000 side ----------------
task wait_irq;
	integer t;
	begin
		t = 0;
		while (!gayle_irq && t < 400000) begin @(posedge clk); t = t + 1; end
		check("gayle irq", gayle_irq, 1'b1);
		bus_wr(24'hDA9000, 16'h0000);   // clear INTREQ
	end
endtask
task wait_not_bsy(output [7:0] st);
	integer t;
	begin
		t = 0;
		tf_rd(3'd7, st);
		while (st[7] && t < 4000) begin tf_rd(3'd7, st); t = t + 1; end
	end
endtask

integer i, k;
reg [7:0] st, b;
reg [15:0] w;

initial begin
	for (i = 0; i < 2048; i = i + 1) img[i] = 16'h1000 * (i / 256) + i[7:0] * 16'h0101;
	repeat (20) @(posedge clk);
	reset = 1'b0;
	repeat (20) @(posedge clk);

	// the firmware: IRQ_SRC (clears coldboot), HELLO of target 09
	clear_tx; tx[0] = 8'h00; tx[1] = 8'h02; packet(4);
	clear_tx; tx[0] = 8'h09; tx[1] = 8'h01; tx[2] = 8'h01; packet(5);
	fw_run = 1'b1;

	bus_wr(24'hDAA000, 16'h8000);   // Gayle INTENA

	// IDENTIFY
	tf_wr(3'd6, 8'hE0);             // LBA, master
	tf_wr(3'd7, 8'hEC);
	wait_irq;
	tf_rd(3'd7, st);
	check("IDENTIFY status DRQ", st & 8'h89, 8'h08);
	for (i = 0; i < 256; i = i + 1) begin
		bus_rd(24'hDA2000, w);
		k = id_word(i);
		check("IDENTIFY word (swapped)", w, { k[7:0], k[15:8] });
	end
	wait_not_bsy(st);
	check("IDENTIFY end status", st & 8'h89, 8'h00);

	// READ SECTORS: 2 from LBA 1
	tf_wr(3'd2, 8'd2); tf_wr(3'd3, 8'd1); tf_wr(3'd4, 8'd0); tf_wr(3'd5, 8'd0); tf_wr(3'd6, 8'hE0);
	tf_wr(3'd7, 8'h20);
	for (k = 0; k < 2; k = k + 1) begin
		wait_irq;
		tf_rd(3'd7, st);
		check("READ status DRQ", st & 8'h89, 8'h08);
		for (i = 0; i < 256; i = i + 1) begin
			bus_rd(24'hDA2000, w);
			check("READ word", w, img[(1 + k) * 256 + i]);
		end
	end
	wait_not_bsy(st);
	check("READ end status", st & 8'h89, 8'h00);
	tf_rd(3'd3, b);
	check("READ end LBA 7..0", b, 8'd3);

	// WRITE SECTORS: 1 to LBA 3
	tf_wr(3'd2, 8'd1); tf_wr(3'd3, 8'd3); tf_wr(3'd4, 8'd0); tf_wr(3'd5, 8'd0); tf_wr(3'd6, 8'hE0);
	tf_wr(3'd7, 8'h30);
	st = 8'h80;
	while (!st[3]) tf_rd(3'd7, st);   // DRQ
	for (i = 0; i < 256; i = i + 1)
		bus_wr(24'hDA2000, 16'hBEEF ^ i);
	wait_irq;
	wait_not_bsy(st);
	check("WRITE end status", st & 8'h89, 8'h00);
	for (i = 0; i < 256; i = i + 1) check("WRITE image word", img[3 * 256 + i], 16'hBEEF ^ i);
	check("WRITE kept LBA 4", img[4 * 256 + 5], 16'h4000 + 16'h0505);

	// an unknown command: ERR
	tf_wr(3'd7, 8'hF5);
	wait_irq;
	wait_not_bsy(st);
	check("unknown command ERR", st & 8'h81, 8'h01);
	tf_rd(3'd1, b);
	check("unknown command ABRT", b, 8'h04);

	check("firmware commands", fw_cmds, 4);
	$display("tb_hdd_mist: %0d errors", errors);
	$finish;
end

initial begin
	#20_000_000;
	$display("ERROR timeout");
	$display("tb_hdd_mist: %0d errors", errors + 1);
	$finish;
end

endmodule
