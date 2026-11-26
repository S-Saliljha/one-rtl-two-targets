// cv32e40p with pipelined memory: a new request every cycle, each answered 1+WS cycles later, in order (+ws=N).
// Same address map as sim/tb.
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
  // Pipelined memory: a new request is granted every cycle; each response arrives 1+WS cycles later, in order.
  localparam int D = 16;
  logic        iv [D]; logic [31:0] ia [D];
  logic        dv [D]; logic [31:0] da [D], dw [D]; logic [3:0] dbe [D]; logic dwe [D];
  initial for (int k = 0; k < D; k++) begin iv[k] = 0; dv[k] = 0; end
  assign instr_gnt = instr_req;
  assign data_gnt  = data_req;
  assign instr_err = 1'b0;
  assign data_err  = 1'b0;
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
  always @(posedge clk) begin
    // stage WS of the delay line delivers the response this edge (visible next cycle)
    instr_rvalid <= 1'b0; data_rvalid <= 1'b0;
    if (WS == 0) begin
      if (instr_req) begin instr_rvalid <= 1'b1; instr_rdata <= ram[instr_addr[16:2]]; nfetch <= nfetch + 1; end
      if (data_req)  begin data_rvalid <= 1'b1; dacc(data_addr, data_wdata, data_be, data_we); end
    end else begin
      if (iv[WS-1]) begin instr_rvalid <= 1'b1; instr_rdata <= ram[ia[WS-1][16:2]]; nfetch <= nfetch + 1; end
      if (dv[WS-1]) begin data_rvalid <= 1'b1; dacc(da[WS-1], dw[WS-1], dbe[WS-1], dwe[WS-1]); end
      for (int k = D-1; k > 0; k--) begin
        iv[k] <= iv[k-1]; ia[k] <= ia[k-1];
        dv[k] <= dv[k-1]; da[k] <= da[k-1]; dw[k] <= dw[k-1]; dbe[k] <= dbe[k-1]; dwe[k] <= dwe[k-1];
      end
      iv[0] <= instr_req; ia[0] <= instr_addr;
      dv[0] <= data_req;  da[0] <= data_addr; dw[0] <= data_wdata; dbe[0] <= data_be; dwe[0] <= data_we;
    end
  end
  initial begin #(64'd1_000_000_000_000); $display("[tb] timeout"); $finish; end
endmodule
