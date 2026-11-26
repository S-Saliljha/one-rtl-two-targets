// cv32e40p: 128 KB RAM at 0, MMIO at 0x1000_0000 (+0 putchar, +4 cycle counter, +8 exit).
// Memory answers after 1+WS cycles, one access at a time per port (+ws=N, default 0 = ideal memory).
`timescale 1ns/1ps
`ifndef HALFP
`define HALFP 5
`endif
module tb;
  logic clk = 0, rst_n = 0;
  always #(`HALFP) clk = ~clk;
  logic        instr_req, instr_gnt, instr_rvalid, instr_err;
  logic [31:0] instr_addr, instr_rdata;
  logic        data_req, data_gnt, data_rvalid, data_we, data_err;
  logic [3:0]  data_be;
  logic [31:0] data_addr, data_wdata, data_rdata;
  cv32e40p_syn_top dut (.clk_i(clk), .rst_ni(rst_n),
    .instr_req_o(instr_req), .instr_gnt_i(instr_gnt), .instr_rvalid_i(instr_rvalid),
    .instr_addr_o(instr_addr), .instr_rdata_i(instr_rdata),
    .data_req_o(data_req), .data_gnt_i(data_gnt), .data_rvalid_i(data_rvalid), .data_we_o(data_we),
    .data_be_o(data_be), .data_addr_o(data_addr), .data_wdata_o(data_wdata), .data_rdata_i(data_rdata));
  logic [31:0] ram [0:32767];
  int unsigned cyc = 0, nfetch = 0, ndata = 0;
  // CoreMark/Embench read the cycle counter at the start and end of the timed region.
  // With GLSIM defined the simulator stops there so a script can record switching activity.
  int unsigned nmark = 0;
  task automatic mark();
    nmark++;
    if (nmark == 1) begin $display("[tb] TIMED_START cycle %0d", cyc); `ifdef GLSIM $stop; `endif end
    if (nmark == 2) begin $display("[tb] TIMED_STOP cycle %0d", cyc); `ifdef GLSIM $stop; `endif end
  endtask
  initial begin
    string hf;
    for (int i=0;i<32768;i++) ram[i]=0;
    if (!$value$plusargs("hex=%s", hf)) hf = "build/coremark.hex";
    $readmemh(hf, ram);
    repeat (10) @(posedge clk);
    rst_n = 1;
  end
  always @(posedge clk) if (rst_n) cyc <= cyc + 1;
  int unsigned WS = 0;
  initial if (!$value$plusargs("ws=%d", WS)) WS = 0;
  // Each port serves one access at a time; the response arrives 1+WS cycles after the grant.
  // WS = 0 reproduces the original zero-wait memory exactly (back-to-back grants allowed).
  task automatic dacc(input logic [31:0] a, input logic [31:0] w, input logic [3:0] be, input logic we);
    if (a[31:28] == 4'h1) begin
      case (a[3:0])
        4'h0: if (we) $write("%c", w[7:0]);
        4'h4: begin data_rdata <= cyc; if (!we) mark(); end
        4'h8: if (we) begin $display("\n[tb] exit code %0d at cycle %0d, fetches %0d data %0d", w, cyc, nfetch, ndata); $finish; end
        default: ;
      endcase
    end else begin
      ndata <= ndata + 1;
      if (we) begin
        if (be[0]) ram[a[16:2]][7:0]   <= w[7:0];
        if (be[1]) ram[a[16:2]][15:8]  <= w[15:8];
        if (be[2]) ram[a[16:2]][23:16] <= w[23:16];
        if (be[3]) ram[a[16:2]][31:24] <= w[31:24];
      end else data_rdata <= ram[a[16:2]];
    end
  endtask
  logic ibusy = 0; int unsigned icnt = 0; logic [31:0] ia_q;
  assign instr_gnt = instr_req && !ibusy;
  assign instr_err = 1'b0;
  always @(posedge clk) begin
    instr_rvalid <= 1'b0;
    if (ibusy) begin
      if (icnt == 1) begin instr_rvalid <= 1'b1; instr_rdata <= ram[ia_q[16:2]]; nfetch <= nfetch + 1; ibusy <= 1'b0; end
      icnt <= icnt - 1;
    end
    if (instr_gnt) begin
      if (WS == 0) begin instr_rvalid <= 1'b1; instr_rdata <= ram[instr_addr[16:2]]; nfetch <= nfetch + 1; end
      else begin ibusy <= 1'b1; icnt <= WS; ia_q <= instr_addr; end
    end
  end
  logic dbusy = 0; int unsigned dcnt = 0; logic [31:0] da_q, dw_q; logic [3:0] dbe_q; logic dwe_q;
  assign data_gnt = data_req && !dbusy;
  assign data_err = 1'b0;
  always @(posedge clk) begin
    data_rvalid <= 1'b0;
    if (dbusy) begin
      if (dcnt == 1) begin data_rvalid <= 1'b1; dacc(da_q, dw_q, dbe_q, dwe_q); dbusy <= 1'b0; end
      dcnt <= dcnt - 1;
    end
    if (data_gnt) begin
      if (WS == 0) begin data_rvalid <= 1'b1; dacc(data_addr, data_wdata, data_be, data_we); end
      else begin dbusy <= 1'b1; dcnt <= WS; da_q <= data_addr; dw_q <= data_wdata; dbe_q <= data_be; dwe_q <= data_we; end
    end
  end
  initial begin #(64'd1_000_000_000_000); $display("[tb] timeout"); $finish; end
endmodule
