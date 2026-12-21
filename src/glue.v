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

// Look-ahead decoder for the read-only program RAM and read/write data RAM.
module rv1_bram_dec #(
	parameter [31:0] RAMI_BASE = 32'h0000_0000,
	parameter [31:0] RAMD_BASE = 32'hFFFF_F000,
	parameter integer ADDR_BITS = 12
) (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
	input                    clk,
	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
	input                    resetn,
	input                    mem_valid,
	output                   mem_ready,
	output            [31:0] mem_rdata,
	input                    mem_la_read,
	input                    mem_la_write,
	input             [31:0] mem_la_addr,
	input             [31:0] mem_la_wdata,
	input             [ 3:0] mem_la_wstrb,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMI CLK" *)
	(* X_INTERFACE_MODE = "master" *)
	(* X_INTERFACE_PARAMETER = "MASTER_TYPE BRAM_CTRL, MEM_SIZE 4096, MEM_WIDTH 32, MEM_ECC NONE, READ_LATENCY 1" *)
	output                   rami_clk,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMI EN" *)
	output                   rami_en,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMI WE" *)
	output            [ 3:0] rami_we,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMI ADDR" *)
	output [ADDR_BITS-3:0]   rami_addr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMI DIN" *)
	output            [31:0] rami_din,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMI DOUT" *)
	input             [31:0] rami_dout,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMD CLK" *)
	(* X_INTERFACE_MODE = "master" *)
	(* X_INTERFACE_PARAMETER = "MASTER_TYPE BRAM_CTRL, MEM_SIZE 4096, MEM_WIDTH 32, MEM_ECC NONE, READ_LATENCY 1" *)
	output                   ramd_clk,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMD EN" *)
	output                   ramd_en,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMD WE" *)
	output            [ 3:0] ramd_we,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMD ADDR" *)
	output [ADDR_BITS-3:0]   ramd_addr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMD DIN" *)
	output            [31:0] ramd_din,
	(* X_INTERFACE_INFO = "xilinx.com:interface:bram:1.0 RAMD DOUT" *)
	input             [31:0] ramd_dout,
	output                   rami_wr_req
);
	wire la_access = mem_la_read | mem_la_write;
	wire hit_i = mem_la_addr[31:ADDR_BITS] == RAMI_BASE[31:ADDR_BITS];
	wire hit_d = mem_la_addr[31:ADDR_BITS] == RAMD_BASE[31:ADDR_BITS];

	assign rami_clk  = clk;
	assign rami_en   = resetn & mem_la_read & hit_i;
	assign rami_we   = 4'b0000;
	assign rami_addr = mem_la_addr[ADDR_BITS-1:2];
	assign rami_din  = 32'h0000_0000;

	assign ramd_clk  = clk;
	assign ramd_en   = resetn & la_access & hit_d;
	assign ramd_we   = (resetn & mem_la_write & hit_d) ? mem_la_wstrb : 4'b0000;
	assign ramd_addr = mem_la_addr[ADDR_BITS-1:2];
	assign ramd_din  = mem_la_wdata;

	assign rami_wr_req = resetn & mem_la_write & hit_i;

	localparam [1:0] SEL_NONE = 2'd0, SEL_RAMI = 2'd1, SEL_RAMD = 2'd2;
	reg [1:0] sel;

	always @(posedge clk) begin
		if (!resetn)
			sel <= SEL_NONE;
		else if (la_access)
			sel <= hit_i ? SEL_RAMI :
			       hit_d ? SEL_RAMD : SEL_NONE;
	end

	assign mem_ready = mem_valid & (sel != SEL_NONE);
	assign mem_rdata = (sel == SEL_RAMI) ? rami_dout :
	                   (sel == SEL_RAMD) ? ramd_dout : 32'h0000_0000;
endmodule

module rv1_irq1_glue (
	input  rami_hit,
	input  wre,
	output irq1
);
	assign irq1 = rami_hit & wre;
endmodule

module rv1_axi_mapped_filter (
	input      [31:0] addr,
	input             request_valid,
	input             adapter_ready,
	output            mapped_valid,
	output            mapped_ready
);
	wire mapped = (addr[31:12] == 20'h80000) ||
	              (addr[31:14] == 18'h24000);

	assign mapped_valid = request_valid & mapped;
	assign mapped_ready = adapter_ready & mapped;
endmodule

// Thin wrapper of picorv32_axi_adapter. The AXI-side ports are marked
// X_INTERFACE_IGNORE so IP Integrator does not infer an AXI master from the
// port names; the addressable master is picorv32_axi_connector/CPUAXI.
module picorv32_axi_adapter_wrap (
	input         clk,
	input         resetn,

	(* X_INTERFACE_IGNORE = "true" *)
	output        mem_axi_awvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	input         mem_axi_awready,
	(* X_INTERFACE_IGNORE = "true" *)
	output [31:0] mem_axi_awaddr,
	(* X_INTERFACE_IGNORE = "true" *)
	output [ 2:0] mem_axi_awprot,
	(* X_INTERFACE_IGNORE = "true" *)
	output        mem_axi_wvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	input         mem_axi_wready,
	(* X_INTERFACE_IGNORE = "true" *)
	output [31:0] mem_axi_wdata,
	(* X_INTERFACE_IGNORE = "true" *)
	output [ 3:0] mem_axi_wstrb,
	(* X_INTERFACE_IGNORE = "true" *)
	input         mem_axi_bvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	output        mem_axi_bready,
	(* X_INTERFACE_IGNORE = "true" *)
	output        mem_axi_arvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	input         mem_axi_arready,
	(* X_INTERFACE_IGNORE = "true" *)
	output [31:0] mem_axi_araddr,
	(* X_INTERFACE_IGNORE = "true" *)
	output [ 2:0] mem_axi_arprot,
	(* X_INTERFACE_IGNORE = "true" *)
	input         mem_axi_rvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	output        mem_axi_rready,
	(* X_INTERFACE_IGNORE = "true" *)
	input  [31:0] mem_axi_rdata,

	input         mem_valid,
	input         mem_instr,
	output        mem_ready,
	input  [31:0] mem_addr,
	input  [31:0] mem_wdata,
	input  [ 3:0] mem_wstrb,
	output [31:0] mem_rdata
);
	picorv32_axi_adapter u_adapter (
		.clk             (clk),
		.resetn          (resetn),
		.mem_axi_awvalid (mem_axi_awvalid),
		.mem_axi_awready (mem_axi_awready),
		.mem_axi_awaddr  (mem_axi_awaddr),
		.mem_axi_awprot  (mem_axi_awprot),
		.mem_axi_wvalid  (mem_axi_wvalid),
		.mem_axi_wready  (mem_axi_wready),
		.mem_axi_wdata   (mem_axi_wdata),
		.mem_axi_wstrb   (mem_axi_wstrb),
		.mem_axi_bvalid  (mem_axi_bvalid),
		.mem_axi_bready  (mem_axi_bready),
		.mem_axi_arvalid (mem_axi_arvalid),
		.mem_axi_arready (mem_axi_arready),
		.mem_axi_araddr  (mem_axi_araddr),
		.mem_axi_arprot  (mem_axi_arprot),
		.mem_axi_rvalid  (mem_axi_rvalid),
		.mem_axi_rready  (mem_axi_rready),
		.mem_axi_rdata   (mem_axi_rdata),
		.mem_valid       (mem_valid),
		.mem_instr       (mem_instr),
		.mem_ready       (mem_ready),
		.mem_addr        (mem_addr),
		.mem_wdata       (mem_wdata),
		.mem_wstrb       (mem_wstrb),
		.mem_rdata       (mem_rdata)
	);
endmodule
