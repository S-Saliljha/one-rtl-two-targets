// Rule R3 (FPGA): latch-and-AND clock gate mapped to a Xilinx BUFGCE (global clock buffer with a
// glitch-free enable). Unlike a pass-through, this keeps the gating behaviour of the original.
module prim_clock_gating #(
  parameter bit NoFpgaGate = 1'b0,
  parameter bit FpgaBufGlobal = 1'b1
) (
  input        clk_i,
  input        en_i,
  input        test_en_i,
  output logic clk_o
);
  BUFGCE u_bufgce (.I(clk_i), .CE(en_i | test_en_i), .O(clk_o));
endmodule
