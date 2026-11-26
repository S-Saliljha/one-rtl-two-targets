// Ideal-memory testbench for SCR1 (core only, simple req/ack/resp memory interface)
`timescale 1ns/1ps
`include "scr1_arch_description.svh"
`include "scr1_memif.svh"
module tb;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic        iack, ireq, dack, dreq;
  logic        icmd, dcmd;
  logic [31:0] iaddr, irdata, daddr, dwdata, drdata;
  logic [1:0]  dwidth;
  type_scr1_mem_resp_e iresp, dresp;
  scr1_core_top dut (
    .pwrup_rst_n(rst_n), .rst_n(rst_n), .cpu_rst_n(rst_n), .test_mode(1'b0), .test_rst_n(1'b1), .clk(clk),
    .core_rst_n_o(), .core_rdc_qlfy_o(), .core_fuse_mhartid_i(32'b0),
    .core_irq_ext_i(1'b0), .core_irq_soft_i(1'b0), .core_irq_mtimer_i(1'b0), .core_mtimer_val_i(64'b0),
    .imem2core_req_ack_i(iack), .core2imem_req_o(ireq), .core2imem_cmd_o(icmd), .core2imem_addr_o(iaddr),
    .imem2core_rdata_i(irdata), .imem2core_resp_i(iresp),
    .dmem2core_req_ack_i(dack), .core2dmem_req_o(dreq), .core2dmem_cmd_o(dcmd), .core2dmem_width_o(dwidth),
    .core2dmem_addr_o(daddr), .core2dmem_wdata_o(dwdata), .dmem2core_rdata_i(drdata), .dmem2core_resp_i(dresp));

  logic [31:0] ram [0:32767];
  int unsigned cyc = 0;
  initial begin
    string hf;
    for (int i=0;i<32768;i++) ram[i]=0;
    if (!$value$plusargs("hex=%s", hf)) hf = "build/coremark.hex";
    $readmemh(hf, ram);
    repeat (10) @(posedge clk);
    rst_n = 1;
  end
  always @(posedge clk) if (rst_n) cyc <= cyc + 1;

  logic [31:0] i_now; logic irv; logic [31:0] ird;
  assign i_now = ram[iaddr[16:2]];
  memport #(.PFX("i")) mi (.clk(clk), .rst_n(rst_n), .req(ireq), .gnt(iack), .rdata_now(i_now), .rvalid(irv), .rdata(ird));
  assign iresp  = irv ? SCR1_MEM_RESP_RDY_OK : SCR1_MEM_RESP_NOTRDY;
  assign irdata = ird;
  logic [3:0] bb; logic [31:0] w;
  always_comb begin
    case (dwidth) 2'd0: begin bb = 4'b0001 << daddr[1:0]; w = {4{dwdata[7:0]}}; end
                  2'd1: begin bb = 4'b0011 << daddr[1:0]; w = {2{dwdata[15:0]}}; end
                  default: begin bb = 4'b1111; w = dwdata; end endcase
  end
  logic [31:0] d_now; logic drv; logic [31:0] drd;
  always_comb begin
    d_now = 32'b0;
    if (daddr[31:28] == 4'h1) begin if (daddr[3:0] == 4'h4) d_now = cyc; end
    else d_now = ram[daddr[16:2]] >> (8*daddr[1:0]);
  end
  memport #(.PFX("d")) md (.clk(clk), .rst_n(rst_n), .req(dreq), .gnt(dack), .rdata_now(d_now), .rvalid(drv), .rdata(drd));
  assign dresp  = drv ? SCR1_MEM_RESP_RDY_OK : SCR1_MEM_RESP_NOTRDY;
  assign drdata = drd;
  always @(posedge clk) if (dack && dcmd == SCR1_MEM_CMD_WR) begin
    if (daddr[31:28] == 4'h1) begin
      if (daddr[3:0] == 4'h0) $write("%c", dwdata[7:0]);
      if (daddr[3:0] == 4'h8) begin
        $display("\n[tb] exit code %0d at cycle %0d", dwdata, cyc);
        $display("[tb] %s", mi.stats());
        $display("[tb] %s", md.stats());
        $finish;
      end
    end else begin
      if (bb[0]) ram[daddr[16:2]][7:0]   <= w[7:0];
      if (bb[1]) ram[daddr[16:2]][15:8]  <= w[15:8];
      if (bb[2]) ram[daddr[16:2]][23:16] <= w[23:16];
      if (bb[3]) ram[daddr[16:2]][31:24] <= w[31:24];
    end
  end
  initial begin #2_000_000_000; $display("[tb] timeout"); $finish; end
endmodule
