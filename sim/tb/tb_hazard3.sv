// hazard3: 128 KB RAM at 0, MMIO at 0x1000_0000 (+0 putchar, +4 cycle counter, +8 exit).
// Memory answers after 1+WS cycles, one access at a time per port (+ws=N, default 0 = ideal memory).
`timescale 1ns/1ps
`ifndef HALFP
`define HALFP 5
`endif
module tb;
  logic clk = 0, rst_n = 0;
  always #(`HALFP) clk = ~clk;
  logic [31:0] i_haddr, d_haddr, i_hwdata, d_hwdata, i_hrdata, d_hrdata;
  logic [1:0]  i_htrans, d_htrans;
  logic [2:0]  i_hsize, d_hsize;
  logic        i_hwrite, d_hwrite;
  hazard3_syn_top dut (.clk(clk), .rst_n(rst_n),
    .i_haddr(i_haddr), .i_htrans(i_htrans), .i_hsize(i_hsize), .i_hwrite(i_hwrite), .i_hready(i_hready), .i_hrdata(i_hrdata),
    .d_haddr(d_haddr), .d_htrans(d_htrans), .d_hsize(d_hsize), .d_hwrite(d_hwrite), .d_hready(d_hready), .d_hrdata(d_hrdata),
    .d_hwdata(d_hwdata));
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
  // AHB-Lite: every data phase lasts 1+WS cycles (hready low for WS cycles). WS = 0 = original.
  logic i_hready, d_hready;
  logic i_v_q = 0; logic [31:0] i_a_q; int unsigned icnt = 0;
  assign i_hready = !i_v_q || icnt == 0;
  assign i_hrdata = ram[i_a_q[16:2]];
  always @(posedge clk) begin
    if (i_v_q && icnt != 0) icnt <= icnt - 1;
    if (i_hready) begin
      i_v_q <= i_htrans[1]; i_a_q <= i_haddr; icnt <= WS;
      if (i_htrans[1]) nfetch <= nfetch + 1;
    end
  end
  logic d_v_q = 0, d_w_q; logic [31:0] d_a_q; logic [2:0] d_s_q; int unsigned dcnt = 0;
  assign d_hready = !d_v_q || dcnt == 0;
  logic is_mmio; assign is_mmio = (d_a_q[31:28] == 4'h1);
  logic [31:0] mm_rd; assign mm_rd = (d_a_q[3:0] == 4'h4) ? cyc : 32'b0;
  assign d_hrdata = is_mmio ? mm_rd : ram[d_a_q[16:2]];
  logic [3:0] be;
  always_comb case (d_s_q)
    3'd0: be = 4'b0001 << d_a_q[1:0];
    3'd1: be = 4'b0011 << d_a_q[1:0];
    default: be = 4'b1111;
  endcase
  always @(posedge clk) begin
    if (d_v_q && dcnt != 0) dcnt <= dcnt - 1;
    if (d_hready) begin
      if (d_v_q && d_w_q) begin
        if (is_mmio) begin
          case (d_a_q[3:0])
            4'h0: $write("%c", d_hwdata[7:0]);
            4'h8: begin $display("\n[tb] exit code %0d at cycle %0d, fetches %0d data %0d", d_hwdata, cyc, nfetch, ndata); $finish; end
            default: ;
          endcase
        end else begin
          ndata <= ndata + 1;
          if (be[0]) ram[d_a_q[16:2]][7:0]   <= d_hwdata[7:0];
          if (be[1]) ram[d_a_q[16:2]][15:8]  <= d_hwdata[15:8];
          if (be[2]) ram[d_a_q[16:2]][23:16] <= d_hwdata[23:16];
          if (be[3]) ram[d_a_q[16:2]][31:24] <= d_hwdata[31:24];
        end
      end else if (d_v_q && !d_w_q && !is_mmio) ndata <= ndata + 1;
      else if (d_v_q && !d_w_q && is_mmio && d_a_q[3:0] == 4'h4) mark();
      d_v_q <= d_htrans[1]; d_a_q <= d_haddr; d_w_q <= d_hwrite; d_s_q <= d_hsize; dcnt <= WS;
    end
  end
  initial begin #(64'd1_000_000_000_000); $display("[tb] timeout"); $finish; end
endmodule
