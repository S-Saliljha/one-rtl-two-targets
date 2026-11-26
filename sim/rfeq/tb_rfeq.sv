// Differential test of register-file variants: identical random reads and writes drive the baseline
// and the variant; every read port is compared every cycle. Before comparing, every register is written
// once, because the variants without reset legitimately hold unknown values until first written.
`timescale 1ns/1ps
module tb_rfeq;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic [4:0] ra, rb, wa; logic [31:0] wd; logic we;
  // Ibex: flip-flop vs FPGA register file
  logic [31:0] ia0, ib0, ia1, ib1;
  ibex_register_file_ff   #(.RV32E(0), .DataWidth(32)) i_ff (.clk_i(clk), .rst_ni(rst_n), .test_en_i(1'b0),
    .dummy_instr_id_i(1'b0), .dummy_instr_wb_i(1'b0), .raddr_a_i(ra), .rdata_a_o(ia0), .raddr_b_i(rb), .rdata_b_o(ib0),
    .waddr_a_i(wa), .wdata_a_i(wd), .we_a_i(we));
  ibex_register_file_fpga #(.RV32E(0), .DataWidth(32)) i_fp (.clk_i(clk), .rst_ni(rst_n), .test_en_i(1'b0),
    .dummy_instr_id_i(1'b0), .dummy_instr_wb_i(1'b0), .raddr_a_i(ra), .rdata_a_o(ia1), .raddr_b_i(rb), .rdata_b_o(ib1),
    .waddr_a_i(wa), .wdata_a_i(wd), .we_a_i(we));
  // SCR1: original (reset, packed array) vs LUT-RAM variant (no reset, unpacked array)
  logic [31:0] sa0, sb0, sa1, sb1;
  mprf_orig  s_o (.rst_n(rst_n), .clk(clk), .exu2mprf_rs1_addr_i(ra), .mprf2exu_rs1_data_o(sa0),
    .exu2mprf_rs2_addr_i(rb), .mprf2exu_rs2_data_o(sb0), .exu2mprf_w_req_i(we), .exu2mprf_rd_addr_i(wa), .exu2mprf_rd_data_i(wd));
  mprf_lutrf s_l (.clk(clk), .exu2mprf_rs1_addr_i(ra), .mprf2exu_rs1_data_o(sa1),
    .exu2mprf_rs2_addr_i(rb), .mprf2exu_rs2_data_o(sb1), .exu2mprf_w_req_i(we), .exu2mprf_rd_addr_i(wa), .exu2mprf_rd_data_i(wd));
  longint unsigned n = 0, ncmp = 0, nerr_i = 0, nerr_s = 0, ncycles = 10_000_000;
  logic [31:0] written = 0;   // bit k set once register k has been written
  initial begin
    longint unsigned v;
    if ($value$plusargs("cycles=%d", v)) ncycles = v;
    ra = 0; rb = 0; wa = 0; wd = 0; we = 0;
    repeat (3) @(posedge clk);
    rst_n = 1;
  end
  always @(negedge clk) if (rst_n) begin
    n++;
    // inputs change on the falling edge; writes take effect at the next rising edge
    if (n <= 32) begin we = 1; wa = n[4:0]; wd = $urandom; end
    else begin
      we = ($urandom % 3) != 0; wa = $urandom; wd = ($urandom % 8 == 0) ? 32'h0 : (($urandom % 8 == 0) ? 32'hffffffff : $urandom);
    end
    ra = $urandom; rb = ($urandom % 4 == 0) ? wa : $urandom;   // often read the register being written
    if (n == ncycles) begin
      $display("[rfeq] cycles %0d compared %0d  ibex mismatches %0d  scr1 mismatches %0d", n, ncmp, nerr_i, nerr_s);
      $finish;
    end
  end
  always @(posedge clk) if (rst_n) begin
    if (we && wa != 0) written[wa] <= 1'b1;
  end
  // compare just before the rising edge, when the combinational reads have settled
  always @(posedge clk) if (rst_n && n > 33) begin
    ncmp++;
    if (ia0 !== ia1 || ib0 !== ib1) begin
      nerr_i++;
      if (nerr_i < 5) $display("[rfeq] ibex mismatch cycle %0d ra %0d rb %0d: ff %h %h fpga %h %h", n, ra, rb, ia0, ib0, ia1, ib1);
    end
    if (sa0 !== sa1 || sb0 !== sb1) begin
      nerr_s++;
      if (nerr_s < 5) $display("[rfeq] scr1 mismatch cycle %0d ra %0d rb %0d: orig %h %h lutrf %h %h", n, ra, rb, sa0, sb0, sa1, sb1);
    end
  end
endmodule
