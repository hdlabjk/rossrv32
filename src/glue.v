`timescale 1ns / 1ps
// Glue logic between picorv32, the BRAMs (rami / ramd) and picorv32_axi_adapter.
//   rv_bram_glue : look-ahead interface -> BRAM ena / wea / addra / dina
//   rv_axi_glue  : picorv32 <-> picorv32_axi_adapter, AXI window gating
//   rv_mem_mux   : BRAM dout / AXI rdata -> picorv32 mem_rdata / mem_ready

// picorv32 look-ahead interface -> two single-port BRAMs (read latency 1, no output register).
// ena is asserted in the look-ahead cycle in which mem_la_addr hits a RAM window, so the
// BRAM output is ready in the following (mem_valid) cycle. Read data / mem_ready are
// produced by rv_mem_mux.
module rv_bram_glue #(
	parameter [31:0] RAMI_BASE = 32'h0000_0000,
	parameter [31:0] RAMD_BASE = 32'hFFFF_F000,
	parameter integer ADDR_BITS = 12            // byte address bits of each RAM (4KB = 1K words)
) (
	// picorv32 look-ahead interface
	input                    mem_la_read,
	input                    mem_la_write,
	input             [31:0] mem_la_addr,
	input             [31:0] mem_la_wdata,
	input             [ 3:0] mem_la_wstrb,

	// rami (program)
	output                   rami_ena,
	output            [ 3:0] rami_wea,
	output [ADDR_BITS-3:0]   rami_addra,
	output            [31:0] rami_dina,

	// ramd (stack / heap)
	output                   ramd_ena,
	output            [ 3:0] ramd_wea,
	output [ADDR_BITS-3:0]   ramd_addra,
	output            [31:0] ramd_dina
);
	wire la_access = mem_la_read | mem_la_write;
	wire hit_i = mem_la_addr[31:ADDR_BITS] == RAMI_BASE[31:ADDR_BITS];
	wire hit_d = mem_la_addr[31:ADDR_BITS] == RAMD_BASE[31:ADDR_BITS];

	assign rami_ena   = la_access & hit_i;
	assign rami_wea   = (mem_la_write & hit_i) ? mem_la_wstrb : 4'b0000;
	assign rami_addra = mem_la_addr[ADDR_BITS-1:2];
	assign rami_dina  = mem_la_wdata;

	assign ramd_ena   = la_access & hit_d;
	assign ramd_wea   = (mem_la_write & hit_d) ? mem_la_wstrb : 4'b0000;
	assign ramd_addra = mem_la_addr[ADDR_BITS-1:2];
	assign ramd_dina  = mem_la_wdata;
endmodule

// Sits between picorv32 and picorv32_axi_adapter.
// Only accesses in AXI_BASE..(window of AXI_MASK) reach the adapter (mem_valid gated);
// outside that window the adapter's mem_ready is masked.
module rv_axi_glue #(
	parameter [31:0] AXI_BASE = 32'h8000_0000,
	parameter [31:0] AXI_MASK = 32'hC000_0000   // 0x8000_0000 - 0xBFFF_FFFF
) (
	// from picorv32
	input             cpu_mem_valid,
	input             cpu_mem_instr,
	input      [31:0] cpu_mem_addr,
	input      [31:0] cpu_mem_wdata,
	input      [ 3:0] cpu_mem_wstrb,

	// to picorv32_axi_adapter
	output            adp_mem_valid,
	output            adp_mem_instr,
	output     [31:0] adp_mem_addr,
	output     [31:0] adp_mem_wdata,
	output     [ 3:0] adp_mem_wstrb,
	input             adp_mem_ready,
	input      [31:0] adp_mem_rdata,

	// to rv_mem_mux
	output            axi_ready,
	output     [31:0] axi_rdata
);
	wire in_window = (cpu_mem_addr & AXI_MASK) == AXI_BASE;

	assign adp_mem_valid = cpu_mem_valid & in_window;
	assign adp_mem_instr = cpu_mem_instr;
	assign adp_mem_addr  = cpu_mem_addr;
	assign adp_mem_wdata = cpu_mem_wdata;
	assign adp_mem_wstrb = cpu_mem_wstrb;

	assign axi_ready = adp_mem_ready & in_window;
	assign axi_rdata = adp_mem_rdata;
endmodule

// Read-data / ready mux for picorv32.
// A BRAM ena seen in one cycle selects that BRAM's dout (and asserts mem_ready) in the
// next cycle; otherwise the AXI path response (from rv_axi_glue) is selected.
module rv_mem_mux (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
	input             clk,
	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
	input             resetn,

	input             rami_ena,
	input      [31:0] rami_dout,
	input             ramd_ena,
	input      [31:0] ramd_dout,

	input             axi_ready,
	input      [31:0] axi_rdata,

	output            mem_ready,
	output     [31:0] mem_rdata
);
	localparam [1:0] SEL_AXI = 2'd0, SEL_RAMI = 2'd1, SEL_RAMD = 2'd2;

	reg [1:0] sel;
	always @(posedge clk) begin
		if (!resetn)
			sel <= SEL_AXI;
		else if (rami_ena)
			sel <= SEL_RAMI;
		else if (ramd_ena)
			sel <= SEL_RAMD;
		else
			sel <= SEL_AXI;
	end

	assign mem_ready = (sel != SEL_AXI) | axi_ready;
	assign mem_rdata = (sel == SEL_RAMI) ? rami_dout :
	                   (sel == SEL_RAMD) ? ramd_dout : axi_rdata;
endmodule
