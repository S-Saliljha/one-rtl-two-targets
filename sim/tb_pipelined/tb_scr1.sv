// scr1 with pipelined memory: a new request every cycle, each answered 1+WS cycles later, in order (+ws=N).
// Same address map as sim/tb.
`timescale 1ns/1ps
`ifndef HALFP
`define HALFP 5
`endif
`include "scr1_arch_description.svh"
`include "scr1_memif.svh"
module tb;
  logic clk = 0, rst_n = 0;
  always #(`HALFP) clk = ~clk;
  logic        iack, ireq, dack, dreq;
  logic        icmd, dcmd;
  logic [31:0] iaddr, irdata, daddr, dwdata, drdata;
  logic [1:0]  dwidth;
  logic [1:0] iresp, dresp;
  scr1_syn_top dut (.clk(clk), .rst_n(rst_n),
    .iack(iack), .ireq(ireq), .icmd(icmd), .iaddr(iaddr), .irdata(irdata), .iresp(iresp),
    .dack(dack), .dreq(dreq), .dcmd(dcmd), .dwidth(dwidth), .daddr(daddr), .dwdata(dwdata), .drdata(drdata), .dresp(dresp));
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
  logic [3:0] be; logic [31:0] wd;
  always_comb case (dwidth)
    2'd0: wd = {4{dwdata[7:0]}};
    2'd1: wd = {2{dwdata[15:0]}};
    default: wd = dwdata;
  endcase
  always_comb case (dwidth)
    2'd0: be = 4'b0001 << daddr[1:0];
    2'd1: be = 4'b0011 << daddr[1:0];
    default: be = 4'b1111;
  endcase
  int unsigned WS = 0;
  initial if (!$value$plusargs("ws=%d", WS)) WS = 0;
  // Pipelined memory: every request acknowledged at once; response 1+WS cycles later, in order.
  localparam int D = 16;
  logic iv [D]; logic [31:0] ia [D];
  logic dv [D]; logic [31:0] da [D], dw [D]; logic [1:0] dwid [D]; logic dcm [D];
  initial for (int k = 0; k < D; k++) begin iv[k] = 0; dv[k] = 0; end
  assign iack = 1'b1;
  assign dack = 1'b1;
  task automatic dacc(input logic [31:0] a, input logic [31:0] wdat, input logic [1:0] wid, input logic cmd);
    logic [3:0] bb; logic [31:0] w;
    case (wid) 2'd0: begin bb = 4'b0001 << a[1:0]; w = {4{wdat[7:0]}}; end
               2'd1: begin bb = 4'b0011 << a[1:0]; w = {2{wdat[15:0]}}; end
               default: begin bb = 4'b1111; w = wdat; end endcase
    if (a[31:28] == 4'h1) begin
      case (a[3:0])
        4'h0: if (cmd == SCR1_MEM_CMD_WR) $write("%c", wdat[7:0]);
        4'h4: begin drdata <= cyc; if (cmd == SCR1_MEM_CMD_RD) mark(); end
        4'h8: if (cmd == SCR1_MEM_CMD_WR) begin $display("\n[tb] exit code %0d at cycle %0d, fetches %0d data %0d", wdat, cyc, nfetch, ndata); $finish; end
        default: ;
      endcase
    end else begin
      ndata <= ndata + 1;
      if (cmd == SCR1_MEM_CMD_WR) begin
        if (bb[0]) ram[a[16:2]][7:0]   <= w[7:0];
        if (bb[1]) ram[a[16:2]][15:8]  <= w[15:8];
        if (bb[2]) ram[a[16:2]][23:16] <= w[23:16];
        if (bb[3]) ram[a[16:2]][31:24] <= w[31:24];
      end else drdata <= ram[a[16:2]] >> (8*a[1:0]);
    end
  endtask
  always @(posedge clk) begin
    iresp <= SCR1_MEM_RESP_NOTRDY; dresp <= SCR1_MEM_RESP_NOTRDY;
    if (WS == 0) begin
      if (rst_n && ireq) begin iresp <= SCR1_MEM_RESP_RDY_OK; irdata <= ram[iaddr[16:2]]; nfetch <= nfetch + 1; end
      if (rst_n && dreq) begin dresp <= SCR1_MEM_RESP_RDY_OK; dacc(daddr, dwdata, dwidth, dcmd); end
    end else begin
      if (iv[WS-1]) begin iresp <= SCR1_MEM_RESP_RDY_OK; irdata <= ram[ia[WS-1][16:2]]; nfetch <= nfetch + 1; end
      if (dv[WS-1]) begin dresp <= SCR1_MEM_RESP_RDY_OK; dacc(da[WS-1], dw[WS-1], dwid[WS-1], dcm[WS-1]); end
      for (int k = D-1; k > 0; k--) begin
        iv[k] <= iv[k-1]; ia[k] <= ia[k-1];
        dv[k] <= dv[k-1]; da[k] <= da[k-1]; dw[k] <= dw[k-1]; dwid[k] <= dwid[k-1]; dcm[k] <= dcm[k-1];
      end
      iv[0] <= rst_n && ireq; ia[0] <= iaddr;
      dv[0] <= rst_n && dreq; da[0] <= daddr; dw[0] <= dwdata; dwid[0] <= dwidth; dcm[0] <= dcmd;
    end
  end
  initial begin #(64'd1_000_000_000_000); $display("[tb] timeout"); $finish; end
endmodule
