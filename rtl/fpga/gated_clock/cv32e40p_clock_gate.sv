// Original latch-based clock gate; the gated_clock attribute lets Vivado's gated clock conversion
// turn it into clock enables on the flip-flops it drives.
module cv32e40p_clock_gate (
    (* gated_clock = "true" *) input logic clk_i,
    input  logic en_i,
    input  logic scan_cg_en_i,
    output logic clk_o
);
  logic clk_en;
  always_latch begin
    if (clk_i == 1'b0) clk_en <= en_i | scan_cg_en_i;
  end
  assign clk_o = clk_i & clk_en;
endmodule
