`timescale 1 ns / 1 ps

// Converts the active-low board reset to the active-high reset of the Clocking Wizard.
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

// Address decoder for rami (instruction BRAM, read only): 0x0000_0000 - 0x0000_0fff.
// The look-ahead request precedes mem_valid by one clock, so the BRAM data and
// ready are both valid in the first mem_valid cycle (no wait states).
// Writes are not selected here; ready stays low for them.
module glue_rami_dec (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
    input  wire        clk,

    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        resetn,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_la_read,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_la_addr,

    (* X_INTERFACE_IGNORE = "true" *) output wire        ram_en,
    (* X_INTERFACE_IGNORE = "true" *) output wire [9:0]  ram_addr,

    (* X_INTERFACE_IGNORE = "true" *) output reg         ready
);

    assign ram_en   = mem_la_read && (mem_la_addr[31:12] == 20'h00000);
    assign ram_addr = mem_la_addr[11:2];

    always @(posedge clk) begin
        if (!resetn)
            ready <= 1'b0;
        else
            ready <= ram_en;
    end

endmodule

// Address decoder for ramd (data BRAM, byte writable): 0xffff_f000 - 0xffff_ffff.
// Same timing as glue_rami_dec. mem_la_wdata connects directly to the BRAM.
module glue_ramd_dec (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
    input  wire        clk,

    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        resetn,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_la_read,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_la_write,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_la_addr,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [3:0]  mem_la_wstrb,

    (* X_INTERFACE_IGNORE = "true" *) output wire        ram_en,
    (* X_INTERFACE_IGNORE = "true" *) output wire [3:0]  ram_we,
    (* X_INTERFACE_IGNORE = "true" *) output wire [9:0]  ram_addr,

    (* X_INTERFACE_IGNORE = "true" *) output reg         ready
);

    assign ram_en   = (mem_la_read || mem_la_write) && (mem_la_addr[31:12] == 20'hfffff);
    // mem_la_wstrb is also driven during reads, so it must be qualified by mem_la_write.
    assign ram_we   = mem_la_wstrb & {4{mem_la_write}};
    assign ram_addr = mem_la_addr[11:2];

    always @(posedge clk) begin
        if (!resetn)
            ready <= 1'b0;
        else
            ready <= ram_en;
    end

endmodule

// Address decoder for AXI: 0x8000_0000 - 0xbfff_ffff.
// Placed between picorv32 and picorv32_axi_adapter. The adapter has no address
// decoding, so it must only see mem_valid for accesses inside this range.
module glue_axi_dec (
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_valid,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_addr,

    (* X_INTERFACE_IGNORE = "true" *) output wire        axi_mem_valid
);

    assign axi_mem_valid = mem_valid && (mem_addr[31:30] == 2'b10);

endmodule

// Detects accesses that no target accepts: addresses outside rami, ramd and AXI,
// and writes to rami. The access is ignored: ready completes it in the first
// mem_valid cycle and the matching event is pulsed for one clock at the same time.
module glue_invalid_dec (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
    input  wire        clk,

    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        resetn,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_la_read,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_la_write,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_la_addr,

    (* X_INTERFACE_IGNORE = "true" *) output wire        ready,
    (* X_INTERFACE_IGNORE = "true" *) output reg         rami_write_err,
    (* X_INTERFACE_IGNORE = "true" *) output reg         unmapped_err
);

    wire rami_hit = (mem_la_addr[31:12] == 20'h00000);
    wire ramd_hit = (mem_la_addr[31:12] == 20'hfffff);
    wire axi_hit  = (mem_la_addr[31:30] == 2'b10);

    always @(posedge clk) begin
        if (!resetn) begin
            rami_write_err <= 1'b0;
            unmapped_err   <= 1'b0;
        end else begin
            rami_write_err <= mem_la_write && rami_hit;
            unmapped_err   <= (mem_la_read || mem_la_write) && !(rami_hit || ramd_hit || axi_hit);
        end
    end

    assign ready = rami_write_err || unmapped_err;

endmodule

// Converts a level interrupt to a one-clock pulse at its rising edge.
// The input is sampled by a single register before the edge detection. There is no
// metastability protection for inputs from another clock domain.
module glue_oneshot (
    input  wire clk,
    input  wire resetn,
    input  wire level_in,
    output wire pulse_out
);

    reg level_d1;
    reg level_d2;

    always @(posedge clk) begin
        if (!resetn) begin
            level_d1 <= 1'b0;
            level_d2 <= 1'b0;
        end else begin
            level_d1 <= level_in;
            level_d2 <= level_d1;
        end
    end

    assign pulse_out = level_d1 && !level_d2;

endmodule

// Maps interrupt sources to the picorv32 irq vector.
//   0: trap, 3: write to rami, 4: access to an unmapped address,
//   5: DRAM calibration complete, 8-11: PMOD A-D GPIO, 12: Ethernet
// picorv32 raises 1 (illegal instruction, ebreak) and 2 (misaligned access) internally.
// Level sources (5, 8-11) pass through a one-shot; the Ethernet IP already issues a pulse.
module glue_irq_dec (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
    input  wire        clk,

    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        resetn,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        trap,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        rami_write_err,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        unmapped_err,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        calib_complete,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 gpio_a_irq INTERRUPT" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    input  wire        gpio_a_irq,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 gpio_b_irq INTERRUPT" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    input  wire        gpio_b_irq,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 gpio_c_irq INTERRUPT" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    input  wire        gpio_c_irq,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 gpio_d_irq INTERRUPT" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    input  wire        gpio_d_irq,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 eth_irq INTERRUPT" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY EDGE_RISING" *)
    input  wire        eth_irq,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 irq INTERRUPT" *)
    (* X_INTERFACE_MODE = "master" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    output wire [31:0] irq
);

    wire calib_pulse;
    wire gpio_a_pulse, gpio_b_pulse, gpio_c_pulse, gpio_d_pulse;

    glue_oneshot os_calib  (.clk(clk), .resetn(resetn), .level_in(calib_complete), .pulse_out(calib_pulse));
    glue_oneshot os_gpio_a (.clk(clk), .resetn(resetn), .level_in(gpio_a_irq),     .pulse_out(gpio_a_pulse));
    glue_oneshot os_gpio_b (.clk(clk), .resetn(resetn), .level_in(gpio_b_irq),     .pulse_out(gpio_b_pulse));
    glue_oneshot os_gpio_c (.clk(clk), .resetn(resetn), .level_in(gpio_c_irq),     .pulse_out(gpio_c_pulse));
    glue_oneshot os_gpio_d (.clk(clk), .resetn(resetn), .level_in(gpio_d_irq),     .pulse_out(gpio_d_pulse));

    assign irq[0]     = trap;
    assign irq[2:1]   = 2'b00;
    assign irq[3]     = rami_write_err;
    assign irq[4]     = unmapped_err;
    assign irq[5]     = calib_pulse;
    assign irq[7:6]   = 2'b00;
    assign irq[8]     = gpio_a_pulse;
    assign irq[9]     = gpio_b_pulse;
    assign irq[10]    = gpio_c_pulse;
    assign irq[11]    = gpio_d_pulse;
    assign irq[12]    = eth_irq;
    assign irq[31:13] = 19'b0;

endmodule

// Thin wrapper around picorv32: declares the port attributes and terminates the
// unused PCPI, end-of-interrupt (eoi) and trace ports.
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
    parameter [ 0:0] ENABLE_IRQ           = 1,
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
    (* X_INTERFACE_IGNORE = "true" *) output wire [3:0]  mem_wstrb,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_rdata,

    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_la_read,
    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_la_write,
    (* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_la_addr,
    (* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_la_wdata,
    (* X_INTERFACE_IGNORE = "true" *) output wire [3:0]  mem_la_wstrb,

    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 irq INTERRUPT" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    input  wire [31:0] irq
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
    ) core (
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
        .eoi          (),
        .trace_valid  (),
        .trace_data   ()
    );

endmodule

// Thin wrapper around picorv32_axi_adapter. Its mem_axi_* names would make Vivado
// infer an AXI interface, so every AXI and memory port is excluded from inference.
// The AXI interface is declared only by picorv32_axi_connector (CPUAXI).
(* X_INTERFACE_PRIORITY_LIST = "xilinx.com:signal:clock:1.0 xilinx.com:signal:reset:1.0" *)
module picorv32_axi_adapter_wrap (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 clk CLK" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_RESET resetn" *)
    input  wire        clk,

    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 resetn RST" *)
    (* X_INTERFACE_MODE = "slave" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        resetn,

    // To picorv32_axi_connector
    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_axi_awvalid,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_axi_awready,
    (* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_axi_awaddr,
    (* X_INTERFACE_IGNORE = "true" *) output wire [2:0]  mem_axi_awprot,

    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_axi_wvalid,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_axi_wready,
    (* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_axi_wdata,
    (* X_INTERFACE_IGNORE = "true" *) output wire [3:0]  mem_axi_wstrb,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_axi_bvalid,
    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_axi_bready,

    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_axi_arvalid,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_axi_arready,
    (* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_axi_araddr,
    (* X_INTERFACE_IGNORE = "true" *) output wire [2:0]  mem_axi_arprot,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_axi_rvalid,
    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_axi_rready,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_axi_rdata,

    // From picorv32 (mem_valid is qualified by glue_axi_dec)
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_valid,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        mem_instr,
    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_ready,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_addr,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] mem_wdata,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [3:0]  mem_wstrb,
    (* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_rdata
);

    picorv32_axi_adapter adapter (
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

// Generates mem_ready and selects mem_rdata for picorv32.
// rami_ready / ramd_ready are high in the cycle after the BRAM enable, which is the
// cycle in which the BRAM data is valid. Otherwise the AXI response is selected; the
// adapter does not qualify its ready, so it is masked with the AXI address decode.
module glue_mem_mux (
    (* X_INTERFACE_IGNORE = "true" *) input  wire        rami_ready,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] rami_rdata,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        ramd_ready,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] ramd_rdata,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        invalid_ready,

    (* X_INTERFACE_IGNORE = "true" *) input  wire        axi_mem_valid,
    (* X_INTERFACE_IGNORE = "true" *) input  wire        axi_ready,
    (* X_INTERFACE_IGNORE = "true" *) input  wire [31:0] axi_rdata,

    (* X_INTERFACE_IGNORE = "true" *) output wire        mem_ready,
    (* X_INTERFACE_IGNORE = "true" *) output wire [31:0] mem_rdata
);

    assign mem_ready = rami_ready || ramd_ready || invalid_ready || (axi_mem_valid && axi_ready);

    assign mem_rdata = rami_ready    ? rami_rdata :
                       ramd_ready    ? ramd_rdata :
                       invalid_ready ? 32'h0000_0000 :
                                       axi_rdata;

endmodule
