`timescale 1ns / 1ps

module rv1_memory (
	input             clk,
	input             resetn,
	input             mem_la_read,
	input             mem_la_write,
	input      [31:0] mem_la_addr,
	input      [31:0] mem_la_wdata,
	input      [ 3:0] mem_la_wstrb,
	output            mem_ready,
	output     [31:0] mem_rdata,
	output            rami_ena,
	output     [ 9:0] rami_addra,
	input      [31:0] rami_douta,
	output            ramd_ena,
	output     [ 3:0] ramd_wea,
	output     [ 9:0] ramd_addra,
	output     [31:0] ramd_dina,
	input      [31:0] ramd_douta
);
	localparam [1:0] NONE = 2'd0, RAMI = 2'd1, RAMD = 2'd2;
	wire hit_rami = mem_la_addr[31:12] == 20'h00000;
	wire hit_ramd = mem_la_addr[31:12] == 20'hfffff;
	reg [1:0] read_select;

	assign rami_ena = resetn && mem_la_read && hit_rami;
	assign rami_addra = mem_la_addr[11:2];
	assign ramd_ena = resetn && (mem_la_read || mem_la_write) && hit_ramd;
	assign ramd_wea = {4{resetn && mem_la_write && hit_ramd}} & mem_la_wstrb;
	assign ramd_addra = mem_la_addr[11:2];
	assign ramd_dina = mem_la_wdata;

	always @(posedge clk) begin
		if (!resetn)
			read_select <= NONE;
		else if (mem_la_read || mem_la_write) begin
			if (mem_la_read && hit_rami)
				read_select <= RAMI;
			else if (mem_la_read && hit_ramd)
				read_select <= RAMD;
			else
				read_select <= NONE;
		end
	end

	assign mem_ready = 1'b1;
	assign mem_rdata = read_select == RAMI ? rami_douta :
	                   read_select == RAMD ? ramd_douta : 32'b0;
endmodule
