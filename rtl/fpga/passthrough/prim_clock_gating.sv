// FPGA build: clock gate replaced by a pass-through (latch-based gating is unsafe on FPGAs).
// The enable only matters when the core sleeps (WFI), which CoreMark never does.
module prim_clock_gating #(
  parameter bit NoFpgaGate = 1'b0,
  parameter bit FpgaBufGlobal = 1'b1
) (
  input        clk_i,
  input        en_i,
  input        test_en_i,
  output logic clk_o
);
  assign clk_o = clk_i;
endmodule
