`timescale 1ns / 1ps
// Glue logic and thin wrappers for block design bd3.

// Thin wrapper of picorv32 (picorv32/picorv32.v is used unmodified).
// It only adds IP Integrator attributes and ties off the unused PCPI and trace ports.
module picorv32_wrap #(
	parameter [ 0:0] ENABLE_COUNTERS      = 1,
	parameter [ 0:0] ENABLE_COUNTERS64    = 1,
	parameter [ 0:0] ENABLE_REGS_16_31    = 1,
	parameter [ 0:0] ENABLE_REGS_DUALPORT = 1,
	parameter [ 0:0] LATCHED_MEM_RDATA    = 0,
	parameter [ 0:0] TWO_STAGE_SHIFT      = 1,
	parameter [ 0:0] BARREL_SHIFTER       = 0,
	parameter [ 0:0] TWO_CYCLE_COMPARE    = 0,
	parameter [ 0:0] TWO_CYCLE_ALU        = 0,
	parameter [ 0:0] COMPRESSED_ISA       = 0,
	parameter [ 0:0] CATCH_MISALIGN       = 1,
	parameter [ 0:0] CATCH_ILLINSN        = 1,
	parameter [ 0:0] ENABLE_MUL           = 0,
	parameter [ 0:0] ENABLE_FAST_MUL      = 0,
	parameter [ 0:0] ENABLE_DIV           = 0,
	parameter [ 0:0] ENABLE_IRQ           = 0,
	parameter [ 0:0] ENABLE_IRQ_QREGS     = 1,
	parameter [ 0:0] ENABLE_IRQ_TIMER     = 1,
	parameter [ 0:0] REGS_INIT_ZERO       = 0,
	parameter [31:0] MASKED_IRQ           = 32'h0000_0000,
	parameter [31:0] LATCHED_IRQ          = 32'hffff_ffff,
	parameter [31:0] PROGADDR_RESET       = 32'h0000_0000,
	parameter [31:0] PROGADDR_IRQ         = 32'h0000_0010,
	parameter [31:0] STACKADDR            = 32'hffff_ffff
) (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_MODE = "slave" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
	input  wire        clk,

	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
	(* X_INTERFACE_MODE = "slave" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
	input  wire        resetn,

	(* X_INTERFACE_IGNORE = "true" *) output wire        trap,

	(* X_INTERFACE_IGNORE = "true" *) output wire        mem_valid,
	(* X_INTERFACE_IGNORE = "true" *) output wire        mem_instr,
	(* X_INTERFACE_IGNORE = "true" *) input  wire        mem_ready,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_addr,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_wdata,
	(* X_INTERFACE_IGNORE = "true" *) output wire [ 3:0] mem_wstrb,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_rdata,

	(* X_INTERFACE_IGNORE = "true" *) output wire        mem_la_read,
	(* X_INTERFACE_IGNORE = "true" *) output wire        mem_la_write,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_la_addr,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_la_wdata,
	(* X_INTERFACE_IGNORE = "true" *) output wire [ 3:0] mem_la_wstrb,

	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] irq,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] eoi
);
	picorv32 #(
		.ENABLE_COUNTERS      (ENABLE_COUNTERS),
		.ENABLE_COUNTERS64    (ENABLE_COUNTERS64),
		.ENABLE_REGS_16_31    (ENABLE_REGS_16_31),
		.ENABLE_REGS_DUALPORT (ENABLE_REGS_DUALPORT),
		.LATCHED_MEM_RDATA    (LATCHED_MEM_RDATA),
		.TWO_STAGE_SHIFT      (TWO_STAGE_SHIFT),
		.BARREL_SHIFTER       (BARREL_SHIFTER),
		.TWO_CYCLE_COMPARE    (TWO_CYCLE_COMPARE),
		.TWO_CYCLE_ALU        (TWO_CYCLE_ALU),
		.COMPRESSED_ISA       (COMPRESSED_ISA),
		.CATCH_MISALIGN       (CATCH_MISALIGN),
		.CATCH_ILLINSN        (CATCH_ILLINSN),
		.ENABLE_PCPI          (1'b0),
		.ENABLE_MUL           (ENABLE_MUL),
		.ENABLE_FAST_MUL      (ENABLE_FAST_MUL),
		.ENABLE_DIV           (ENABLE_DIV),
		.ENABLE_IRQ           (ENABLE_IRQ),
		.ENABLE_IRQ_QREGS     (ENABLE_IRQ_QREGS),
		.ENABLE_IRQ_TIMER     (ENABLE_IRQ_TIMER),
		.ENABLE_TRACE         (1'b0),
		.REGS_INIT_ZERO       (REGS_INIT_ZERO),
		.MASKED_IRQ           (MASKED_IRQ),
		.LATCHED_IRQ          (LATCHED_IRQ),
		.PROGADDR_RESET       (PROGADDR_RESET),
		.PROGADDR_IRQ         (PROGADDR_IRQ),
		.STACKADDR            (STACKADDR)
	) u_picorv32 (
		.clk          (clk),
		.resetn       (resetn),
		.trap         (trap),
		.mem_valid    (mem_valid),
		.mem_instr    (mem_instr),
		.mem_ready    (mem_ready),
		.mem_addr     (mem_addr),
		.mem_wdata    (mem_wdata),
		.mem_wstrb    (mem_wstrb),
		.mem_rdata    (mem_rdata),
		.mem_la_read  (mem_la_read),
		.mem_la_write (mem_la_write),
		.mem_la_addr  (mem_la_addr),
		.mem_la_wdata (mem_la_wdata),
		.mem_la_wstrb (mem_la_wstrb),
		.pcpi_valid   (),
		.pcpi_insn    (),
		.pcpi_rs1     (),
		.pcpi_rs2     (),
		.pcpi_wr      (1'b0),
		.pcpi_rd      (32'b0),
		.pcpi_wait    (1'b0),
		.pcpi_ready   (1'b0),
		.irq          (irq),
		.eoi          (eoi),
		.trace_valid  (),
		.trace_data   ()
	);
endmodule

// Inverts the board reset (active low) for the active-high reset of the Clocking Wizard.
module glue_reset_inv (
	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn_in RST" *)
	(* X_INTERFACE_MODE = "slave" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
	input  wire resetn_in,

	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 reset_out RST" *)
	(* X_INTERFACE_MODE = "master" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_HIGH" *)
	output wire reset_out
);
	assign reset_out = ~resetn_in;
endmodule

// Connects the picorv32 native memory interface to rami, ramd and the AXI adapter.
// The BRAMs are accessed with the look-ahead interface, so their data is valid in the
// first mem_valid cycle (no wait state). Every other address is passed to AXI, where an
// unmapped access ends with DECERR instead of hanging the CPU. Writes to rami are ignored.
module glue_mem_dec #(
	parameter [31:0] RAMI_BASE = 32'h0000_0000,
	parameter [31:0] RAMD_BASE = 32'hFFFF_F000
) (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_MODE = "slave" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
	input  wire        clk,

	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
	(* X_INTERFACE_MODE = "slave" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
	input  wire        resetn,

	(* X_INTERFACE_IGNORE = "true" *) input  wire        mem_valid,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_addr,
	(* X_INTERFACE_IGNORE = "true" *) output wire        mem_ready,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_rdata,

	(* X_INTERFACE_IGNORE = "true" *) input  wire        mem_la_read,
	(* X_INTERFACE_IGNORE = "true" *) input  wire        mem_la_write,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_la_addr,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_la_wdata,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [ 3:0] mem_la_wstrb,

	(* X_INTERFACE_IGNORE = "true" *) output wire        rami_en,
	(* X_INTERFACE_IGNORE = "true" *) output wire [ 0:0] rami_we,
	(* X_INTERFACE_IGNORE = "true" *) output wire [ 9:0] rami_addr,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] rami_din,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] rami_dout,

	(* X_INTERFACE_IGNORE = "true" *) output wire        ramd_en,
	(* X_INTERFACE_IGNORE = "true" *) output wire [ 3:0] ramd_we,
	(* X_INTERFACE_IGNORE = "true" *) output wire [ 9:0] ramd_addr,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] ramd_din,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] ramd_dout,

	(* X_INTERFACE_IGNORE = "true" *) output wire        axi_mem_valid,
	(* X_INTERFACE_IGNORE = "true" *) input  wire        axi_mem_ready,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] axi_mem_rdata
);
	reg rami_ready;
	reg ramd_ready;

	assign rami_en = (mem_la_read | mem_la_write) & (mem_la_addr[31:12] == RAMI_BASE[31:12]);
	assign ramd_en = (mem_la_read | mem_la_write) & (mem_la_addr[31:12] == RAMD_BASE[31:12]);

	assign rami_we   = 1'b0;
	assign rami_din  = 32'b0;
	assign rami_addr = mem_la_addr[11:2];

	assign ramd_we   = {4{mem_la_write}} & mem_la_wstrb;
	assign ramd_din  = mem_la_wdata;
	assign ramd_addr = mem_la_addr[11:2];

	always @(posedge clk) begin
		if (!resetn) begin
			rami_ready <= 1'b0;
			ramd_ready <= 1'b0;
		end else begin
			rami_ready <= rami_en;
			ramd_ready <= ramd_en;
		end
	end

	assign axi_mem_valid = mem_valid & (mem_addr[31:12] != RAMI_BASE[31:12])
	                                 & (mem_addr[31:12] != RAMD_BASE[31:12]);

	assign mem_ready = rami_ready | ramd_ready | (axi_mem_valid & axi_mem_ready);
	assign mem_rdata = rami_ready ? rami_dout :
	                   ramd_ready ? ramd_dout : axi_mem_rdata;
endmodule

// Thin wrapper of picorv32_axi_adapter. It only adds IP Integrator attributes.
// The adapter has no response inputs, so BRESP and RRESP are not used.
module picorv32_axi_adapter_wrap (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_MODE = "slave" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF M_AXI, ASSOCIATED_RESET resetn" *)
	input  wire        clk,

	(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
	(* X_INTERFACE_MODE = "slave" *)
	(* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
	input  wire        resetn,

	(* X_INTERFACE_IGNORE = "true" *) input  wire        mem_valid,
	(* X_INTERFACE_IGNORE = "true" *) input  wire        mem_instr,
	(* X_INTERFACE_IGNORE = "true" *) output wire        mem_ready,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_addr,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_wdata,
	(* X_INTERFACE_IGNORE = "true" *) input  wire [ 3:0] mem_wstrb,
	(* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_rdata,

	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWADDR" *)
	(* X_INTERFACE_MODE = "master" *)
	(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME M_AXI, PROTOCOL AXI4LITE, DATA_WIDTH 32, ADDR_WIDTH 32, ID_WIDTH 0, READ_WRITE_MODE READ_WRITE, HAS_BURST 0, HAS_LOCK 0, HAS_CACHE 0, HAS_QOS 0, HAS_REGION 0, HAS_PROT 1, HAS_WSTRB 1, HAS_BRESP 1, HAS_RRESP 1, MAX_BURST_LENGTH 1, NUM_READ_OUTSTANDING 1, NUM_WRITE_OUTSTANDING 1, SUPPORTS_NARROW_BURST 0" *)
	output wire [31:0] m_axi_awaddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWPROT" *)
	output wire [ 2:0] m_axi_awprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWVALID" *)
	output wire        m_axi_awvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWREADY" *)
	input  wire        m_axi_awready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WDATA" *)
	output wire [31:0] m_axi_wdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WSTRB" *)
	output wire [ 3:0] m_axi_wstrb,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WVALID" *)
	output wire        m_axi_wvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WREADY" *)
	input  wire        m_axi_wready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BRESP" *)
	input  wire [ 1:0] m_axi_bresp,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BVALID" *)
	input  wire        m_axi_bvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BREADY" *)
	output wire        m_axi_bready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARADDR" *)
	output wire [31:0] m_axi_araddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARPROT" *)
	output wire [ 2:0] m_axi_arprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARVALID" *)
	output wire        m_axi_arvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARREADY" *)
	input  wire        m_axi_arready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RDATA" *)
	input  wire [31:0] m_axi_rdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RRESP" *)
	input  wire [ 1:0] m_axi_rresp,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RVALID" *)
	input  wire        m_axi_rvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RREADY" *)
	output wire        m_axi_rready
);
	picorv32_axi_adapter u_adapter (
		.clk             (clk),
		.resetn          (resetn),
		.mem_axi_awvalid (m_axi_awvalid),
		.mem_axi_awready (m_axi_awready),
		.mem_axi_awaddr  (m_axi_awaddr),
		.mem_axi_awprot  (m_axi_awprot),
		.mem_axi_wvalid  (m_axi_wvalid),
		.mem_axi_wready  (m_axi_wready),
		.mem_axi_wdata   (m_axi_wdata),
		.mem_axi_wstrb   (m_axi_wstrb),
		.mem_axi_bvalid  (m_axi_bvalid),
		.mem_axi_bready  (m_axi_bready),
		.mem_axi_arvalid (m_axi_arvalid),
		.mem_axi_arready (m_axi_arready),
		.mem_axi_araddr  (m_axi_araddr),
		.mem_axi_arprot  (m_axi_arprot),
		.mem_axi_rvalid  (m_axi_rvalid),
		.mem_axi_rready  (m_axi_rready),
		.mem_axi_rdata   (m_axi_rdata),
		.mem_valid       (mem_valid),
		.mem_instr       (mem_instr),
		.mem_ready       (mem_ready),
		.mem_addr        (mem_addr),
		.mem_wdata       (mem_wdata),
		.mem_wstrb       (mem_wstrb),
		.mem_rdata       (mem_rdata)
	);
endmodule
