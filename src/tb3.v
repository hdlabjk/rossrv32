`timescale 1 ns / 1 ps

// Minimal testbench for bd3_wrapper: board clock and reset only.
// No DDR3 or Ethernet PHY model is attached, so DRAM calibration does not complete.
module tb3;

    reg sys_clock = 1'b0;
    reg reset     = 1'b0;   // active low

    always #5 sys_clock = ~sys_clock;

    wire [13:0] ddr3_sdram_addr;
    wire [2:0]  ddr3_sdram_ba;
    wire        ddr3_sdram_cas_n;
    wire [0:0]  ddr3_sdram_ck_n;
    wire [0:0]  ddr3_sdram_ck_p;
    wire [0:0]  ddr3_sdram_cke;
    wire [0:0]  ddr3_sdram_cs_n;
    wire [1:0]  ddr3_sdram_dm;
    wire [15:0] ddr3_sdram_dq;
    wire [1:0]  ddr3_sdram_dqs_n;
    wire [1:0]  ddr3_sdram_dqs_p;
    wire [0:0]  ddr3_sdram_odt;
    wire        ddr3_sdram_ras_n;
    wire        ddr3_sdram_reset_n;
    wire        ddr3_sdram_we_n;

    wire        eth_mdio_mdc_mdc;
    wire        eth_mdio_mdc_mdio_io;
    wire        eth_mii_rst_n;
    wire        eth_mii_tx_en;
    wire [3:0]  eth_mii_txd;
    wire        eth_ref_clk;

    wire [7:0]  pmod_ja_tri_io;
    wire [7:0]  pmod_jb_tri_io;
    wire [7:0]  pmod_jc_tri_io;
    wire [7:0]  pmod_jd_tri_io;

    pullup pu_mdio (eth_mdio_mdc_mdio_io);

    bd3_wrapper dut (
        .sys_clock            (sys_clock),
        .reset                (reset),
        .ddr3_sdram_addr      (ddr3_sdram_addr),
        .ddr3_sdram_ba        (ddr3_sdram_ba),
        .ddr3_sdram_cas_n     (ddr3_sdram_cas_n),
        .ddr3_sdram_ck_n      (ddr3_sdram_ck_n),
        .ddr3_sdram_ck_p      (ddr3_sdram_ck_p),
        .ddr3_sdram_cke       (ddr3_sdram_cke),
        .ddr3_sdram_cs_n      (ddr3_sdram_cs_n),
        .ddr3_sdram_dm        (ddr3_sdram_dm),
        .ddr3_sdram_dq        (ddr3_sdram_dq),
        .ddr3_sdram_dqs_n     (ddr3_sdram_dqs_n),
        .ddr3_sdram_dqs_p     (ddr3_sdram_dqs_p),
        .ddr3_sdram_odt       (ddr3_sdram_odt),
        .ddr3_sdram_ras_n     (ddr3_sdram_ras_n),
        .ddr3_sdram_reset_n   (ddr3_sdram_reset_n),
        .ddr3_sdram_we_n      (ddr3_sdram_we_n),
        .eth_mdio_mdc_mdc     (eth_mdio_mdc_mdc),
        .eth_mdio_mdc_mdio_io (eth_mdio_mdc_mdio_io),
        .eth_mii_col          (1'b0),
        .eth_mii_crs          (1'b0),
        .eth_mii_rst_n        (eth_mii_rst_n),
        .eth_mii_rx_clk       (eth_ref_clk),
        .eth_mii_rx_dv        (1'b0),
        .eth_mii_rx_er        (1'b0),
        .eth_mii_rxd          (4'b0000),
        .eth_mii_tx_clk       (eth_ref_clk),
        .eth_mii_tx_en        (eth_mii_tx_en),
        .eth_mii_txd          (eth_mii_txd),
        .eth_ref_clk          (eth_ref_clk),
        .pmod_ja_tri_io       (pmod_ja_tri_io),
        .pmod_jb_tri_io       (pmod_jb_tri_io),
        .pmod_jc_tri_io       (pmod_jc_tri_io),
        .pmod_jd_tri_io       (pmod_jd_tri_io)
    );

    initial begin
        #200 reset = 1'b1;
        #20000;
        $display("tb3: simulation finished at %0t", $time);
        $finish;
    end

endmodule
