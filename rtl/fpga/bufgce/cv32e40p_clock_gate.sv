// Rule R3 (FPGA): clock gate mapped to a Xilinx BUFGCE (global clock buffer with glitch-free enable).
module cv32e40p_clock_gate (
    input  logic clk_i,
    input  logic en_i,
    input  logic scan_cg_en_i,
    output logic clk_o
);
  BUFGCE u_bufgce (.I(clk_i), .CE(en_i | scan_cg_en_i), .O(clk_o));
endmodule
