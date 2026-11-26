// PicoRV32 study configuration: RV32IM, fast multiplier, divider, barrel shifter, no compressed, no IRQ
module pico_syn_top (
  input clk, input resetn,
  output mem_valid, output mem_instr, input mem_ready,
  output [31:0] mem_addr, output [31:0] mem_wdata, output [3:0] mem_wstrb, input [31:0] mem_rdata,
  output trap);
  picorv32 #(.ENABLE_COUNTERS(1), .ENABLE_REGS_DUALPORT(1), .BARREL_SHIFTER(1),
             .ENABLE_FAST_MUL(1), .ENABLE_DIV(1), .ENABLE_MUL(0), .COMPRESSED_ISA(0),
             .CATCH_MISALIGN(0), .CATCH_ILLINSN(0), .STACKADDR(32'h00020000)) core (
    .clk(clk), .resetn(resetn), .trap(trap),
    .mem_valid(mem_valid), .mem_instr(mem_instr), .mem_ready(mem_ready),
    .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb), .mem_rdata(mem_rdata),
    .irq(32'b0), .pcpi_wr(1'b0), .pcpi_rd(32'b0), .pcpi_wait(1'b0), .pcpi_ready(1'b0));
endmodule
