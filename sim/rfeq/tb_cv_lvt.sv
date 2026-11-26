`timescale 1ns/1ps
module tb_cv;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic [5:0] ra, rb, rc, wa, wb; logic [31:0] da, db; logic wea, web;
  logic [31:0] o0a, o0b, o0c, o1a, o1b, o1c;
  rf_orig #(.ADDR_WIDTH(6)) u0 (.clk, .rst_n, .scan_cg_en_i(1'b0), .raddr_a_i(ra), .rdata_a_o(o0a), .raddr_b_i(rb), .rdata_b_o(o0b),
    .raddr_c_i(rc), .rdata_c_o(o0c), .waddr_a_i(wa), .wdata_a_i(da), .we_a_i(wea), .waddr_b_i(wb), .wdata_b_i(db), .we_b_i(web));
  `ifdef MUT rf_mut `else rf_new `endif #(.ADDR_WIDTH(6)) u1 (.clk, .rst_n, .scan_cg_en_i(1'b0), .raddr_a_i(ra), .rdata_a_o(o1a), .raddr_b_i(rb), .rdata_b_o(o1b),
    .raddr_c_i(rc), .rdata_c_o(o1c), .waddr_a_i(wa), .wdata_a_i(da), .we_a_i(wea), .waddr_b_i(wb), .wdata_b_i(db), .we_b_i(web));
  longint unsigned n = 0, ncmp = 0, nerr = 0, ncycles = 10_000_000;
  initial begin
    longint unsigned v; if ($value$plusargs("cycles=%d", v)) ncycles = v;
    {ra, rb, rc, wa, wb, da, db, wea, web} = '0;
    repeat (3) @(posedge clk); rst_n = 1;
  end
  always @(negedge clk) if (rst_n) begin
    n++;
    if (n <= 32) begin wea = 1; web = 0; wa = {1'b0, n[4:0]}; da = $urandom; end
    else begin
      wea = ($urandom % 2); web = ($urandom % 2);
      wa = $urandom % 64; wb = ($urandom % 3 == 0) ? wa : ($urandom % 64);   // frequent same-register writes
      if ($urandom % 8 == 0) begin wa[5] = 0; wb[5] = 0; end
      da = $urandom; db = $urandom;
    end
    ra = $urandom % 64; rb = ($urandom % 4 == 0) ? wa : $urandom % 64; rc = ($urandom % 4 == 0) ? wb : $urandom % 64;
    if (n == ncycles) begin $display("[cv-rfeq] cycles %0d compared %0d mismatches %0d", n, ncmp, nerr); $finish; end
  end
  always @(posedge clk) if (rst_n && n > 33) begin
    ncmp++;
    if (o0a !== o1a || o0b !== o1b || o0c !== o1c) begin
      nerr++; if (nerr < 4) $display("[cv-rfeq] mismatch cycle %0d", n);
    end
  end
endmodule
