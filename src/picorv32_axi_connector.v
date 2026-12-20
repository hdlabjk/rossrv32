`timescale 1ns / 1ps
// Connects picorv32_axi_adapter to a Xilinx SmartConnect: the adapter AXI4-Lite master is
// passed through with the interface names / attributes SmartConnect needs.
module picorv32_axi_connector (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF m_axi" *)
	input             clk,

	// AXI4-Lite from picorv32_axi_adapter.mem_axi: plain ports (not a bus interface), so the
	// connector is address-transparent and m_axi is the CPU's only AXI address space.
	(* X_INTERFACE_IGNORE = "true" *)
	input             s_axi_awvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	output            s_axi_awready,
	(* X_INTERFACE_IGNORE = "true" *)
	input      [31:0] s_axi_awaddr,
	(* X_INTERFACE_IGNORE = "true" *)
	input      [ 2:0] s_axi_awprot,
	(* X_INTERFACE_IGNORE = "true" *)
	input             s_axi_wvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	output            s_axi_wready,
	(* X_INTERFACE_IGNORE = "true" *)
	input      [31:0] s_axi_wdata,
	(* X_INTERFACE_IGNORE = "true" *)
	input      [ 3:0] s_axi_wstrb,
	(* X_INTERFACE_IGNORE = "true" *)
	output            s_axi_bvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	input             s_axi_bready,
	(* X_INTERFACE_IGNORE = "true" *)
	input             s_axi_arvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	output            s_axi_arready,
	(* X_INTERFACE_IGNORE = "true" *)
	input      [31:0] s_axi_araddr,
	(* X_INTERFACE_IGNORE = "true" *)
	input      [ 2:0] s_axi_arprot,
	(* X_INTERFACE_IGNORE = "true" *)
	output            s_axi_rvalid,
	(* X_INTERFACE_IGNORE = "true" *)
	input             s_axi_rready,
	(* X_INTERFACE_IGNORE = "true" *)
	output     [31:0] s_axi_rdata,

	// AXI4-Lite master (to SmartConnect S00_AXI)
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi AWVALID" *)
	(* X_INTERFACE_PARAMETER = "PROTOCOL AXI4LITE, DATA_WIDTH 32, ADDR_WIDTH 32, HAS_PROT 1, HAS_BRESP 1, HAS_RRESP 1, HAS_WSTRB 1, READ_WRITE_MODE READ_WRITE" *)
	output            m_axi_awvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi AWREADY" *)
	input             m_axi_awready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi AWADDR" *)
	output     [31:0] m_axi_awaddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi AWPROT" *)
	output     [ 2:0] m_axi_awprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi WVALID" *)
	output            m_axi_wvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi WREADY" *)
	input             m_axi_wready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi WDATA" *)
	output     [31:0] m_axi_wdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi WSTRB" *)
	output     [ 3:0] m_axi_wstrb,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi BVALID" *)
	input             m_axi_bvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi BREADY" *)
	output            m_axi_bready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi BRESP" *)
	input      [ 1:0] m_axi_bresp,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi ARVALID" *)
	output            m_axi_arvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi ARREADY" *)
	input             m_axi_arready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi ARADDR" *)
	output     [31:0] m_axi_araddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi ARPROT" *)
	output     [ 2:0] m_axi_arprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi RVALID" *)
	input             m_axi_rvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi RREADY" *)
	output            m_axi_rready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi RDATA" *)
	input      [31:0] m_axi_rdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 m_axi RRESP" *)
	input      [ 1:0] m_axi_rresp
);
	assign m_axi_awvalid = s_axi_awvalid;
	assign s_axi_awready = m_axi_awready;
	assign m_axi_awaddr  = s_axi_awaddr;
	assign m_axi_awprot  = s_axi_awprot;
	assign m_axi_wvalid  = s_axi_wvalid;
	assign s_axi_wready  = m_axi_wready;
	assign m_axi_wdata   = s_axi_wdata;
	assign m_axi_wstrb   = s_axi_wstrb;
	assign s_axi_bvalid  = m_axi_bvalid;
	assign m_axi_bready  = s_axi_bready;
	assign m_axi_arvalid = s_axi_arvalid;
	assign s_axi_arready = m_axi_arready;
	assign m_axi_araddr  = s_axi_araddr;
	assign m_axi_arprot  = s_axi_arprot;
	assign s_axi_rvalid  = m_axi_rvalid;
	assign m_axi_rready  = s_axi_rready;
	assign s_axi_rdata   = m_axi_rdata;
endmodule
