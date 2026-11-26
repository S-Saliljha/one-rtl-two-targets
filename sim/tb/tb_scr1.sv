// scr1: 128 KB RAM at 0, MMIO at 0x1000_0000 (+0 putchar, +4 cycle counter, +8 exit).
// Memory answers after 1+WS cycles, one access at a time per port (+ws=N, default 0 = ideal memory).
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
  // One access at a time per port; response 1+WS cycles after the acknowledged request. WS = 0 = original.
  logic ibusy = 0; int unsigned icnt = 0; logic [31:0] ia_q;
  assign iack = !ibusy;
  always @(posedge clk) begin
    iresp <= SCR1_MEM_RESP_NOTRDY;
    if (ibusy) begin
      if (icnt == 1) begin iresp <= SCR1_MEM_RESP_RDY_OK; irdata <= ram[ia_q[16:2]]; nfetch <= nfetch + 1; ibusy <= 1'b0; end
      icnt <= icnt - 1;
    end
    if (rst_n && ireq && iack) begin
      if (WS == 0) begin iresp <= SCR1_MEM_RESP_RDY_OK; irdata <= ram[iaddr[16:2]]; nfetch <= nfetch + 1; end
      else begin ibusy <= 1'b1; icnt <= WS; ia_q <= iaddr; end
    end
  end
  task automatic dacc(input logic [31:0] a, input logic [31:0] wdat, input logic [1:0] wid, input logic cmd);
    logic [3:0] b; logic [31:0] w;
    case (wid) 2'd0: begin b = 4'b0001 << a[1:0]; w = {4{wdat[7:0]}}; end
               2'd1: begin b = 4'b0011 << a[1:0]; w = {2{wdat[15:0]}}; end
               default: begin b = 4'b1111; w = wdat; end endcase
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
        if (b[0]) ram[a[16:2]][7:0]   <= w[7:0];
        if (b[1]) ram[a[16:2]][15:8]  <= w[15:8];
        if (b[2]) ram[a[16:2]][23:16] <= w[23:16];
        if (b[3]) ram[a[16:2]][31:24] <= w[31:24];
      end else drdata <= ram[a[16:2]] >> (8*a[1:0]);
    end
  endtask
  logic dbusy = 0; int unsigned dcnt = 0; logic [31:0] da_q, dw_q; logic [1:0] dwid_q; logic dcmd_q;
  assign dack = !dbusy;
  always @(posedge clk) begin
    dresp <= SCR1_MEM_RESP_NOTRDY;
    if (dbusy) begin
      if (dcnt == 1) begin dresp <= SCR1_MEM_RESP_RDY_OK; dacc(da_q, dw_q, dwid_q, dcmd_q); dbusy <= 1'b0; end
      dcnt <= dcnt - 1;
    end
    if (rst_n && dreq && dack) begin
      if (WS == 0) begin dresp <= SCR1_MEM_RESP_RDY_OK; dacc(daddr, dwdata, dwidth, dcmd); end
      else begin dbusy <= 1'b1; dcnt <= WS; da_q <= daddr; dw_q <= dwdata; dwid_q <= dwidth; dcmd_q <= dcmd; end
    end
  end
  initial begin #(64'd1_000_000_000_000); $display("[tb] timeout"); $finish; end
endmodule
