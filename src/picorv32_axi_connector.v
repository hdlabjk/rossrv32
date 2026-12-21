`timescale 1ns / 1ps
// Connects picorv32_axi_adapter to a Xilinx SmartConnect.
// Renames the adapter's AXI4-Lite ports and declares them, with explicit IP Integrator
// attributes (Language Template: IP Integrator HDL > AXI4 Memory Mapped), as the AXI
// master interface CPUAXI. The adapter-side ports are excluded from interface inference.
module picorv32_axi_connector (
	(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
	(* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF CPUAXI" *)
	input             clk,

	// From picorv32_axi_adapter (plain ports, not an IPI interface)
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

	// CPUAXI: AXI4-Lite master to SmartConnect S00_AXI
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI AWADDR" *)
	(* X_INTERFACE_MODE = "master" *)
	(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME CPUAXI, PROTOCOL AXI4LITE, DATA_WIDTH 32, ADDR_WIDTH 32, ID_WIDTH 0, HAS_BURST 0, HAS_LOCK 0, HAS_CACHE 0, HAS_QOS 0, HAS_REGION 0, HAS_PROT 1, HAS_WSTRB 1, HAS_BRESP 1, HAS_RRESP 1, READ_WRITE_MODE READ_WRITE, MAX_BURST_LENGTH 1, NUM_READ_OUTSTANDING 1, NUM_WRITE_OUTSTANDING 1, SUPPORTS_NARROW_BURST 0" *)
	output     [31:0] cpuaxi_awaddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI AWPROT" *)
	output     [ 2:0] cpuaxi_awprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI AWVALID" *)
	output            cpuaxi_awvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI AWREADY" *)
	input             cpuaxi_awready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI WDATA" *)
	output     [31:0] cpuaxi_wdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI WSTRB" *)
	output     [ 3:0] cpuaxi_wstrb,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI WVALID" *)
	output            cpuaxi_wvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI WREADY" *)
	input             cpuaxi_wready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI BRESP" *)
	input      [ 1:0] cpuaxi_bresp,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI BVALID" *)
	input             cpuaxi_bvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI BREADY" *)
	output            cpuaxi_bready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI ARADDR" *)
	output     [31:0] cpuaxi_araddr,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI ARPROT" *)
	output     [ 2:0] cpuaxi_arprot,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI ARVALID" *)
	output            cpuaxi_arvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI ARREADY" *)
	input             cpuaxi_arready,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI RDATA" *)
	input      [31:0] cpuaxi_rdata,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI RRESP" *)
	input      [ 1:0] cpuaxi_rresp,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI RVALID" *)
	input             cpuaxi_rvalid,
	(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 CPUAXI RREADY" *)
	output            cpuaxi_rready
);
	assign cpuaxi_awaddr  = s_axi_awaddr;
	assign cpuaxi_awprot  = s_axi_awprot;
	assign cpuaxi_awvalid = s_axi_awvalid;
	assign s_axi_awready  = cpuaxi_awready;
	assign cpuaxi_wdata   = s_axi_wdata;
	assign cpuaxi_wstrb   = s_axi_wstrb;
	assign cpuaxi_wvalid  = s_axi_wvalid;
	assign s_axi_wready   = cpuaxi_wready;
	assign s_axi_bvalid   = cpuaxi_bvalid;
	assign cpuaxi_bready  = s_axi_bready;
	assign cpuaxi_araddr  = s_axi_araddr;
	assign cpuaxi_arprot  = s_axi_arprot;
	assign cpuaxi_arvalid = s_axi_arvalid;
	assign s_axi_arready  = cpuaxi_arready;
	assign s_axi_rdata    = cpuaxi_rdata;
	assign s_axi_rvalid   = cpuaxi_rvalid;
	assign cpuaxi_rready  = s_axi_rready;
endmodule
