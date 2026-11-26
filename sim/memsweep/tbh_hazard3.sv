// Ideal-memory testbench for Hazard3 (2-port AHB-Lite, zero wait states)
`timescale 1ns/1ps
module tb;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic [31:0] i_haddr, d_haddr, i_hwdata, d_hwdata, i_hrdata, d_hrdata;
  logic [1:0]  i_htrans, d_htrans;
  logic [2:0]  i_hsize, d_hsize;
  logic        i_hwrite, d_hwrite;
  hazard3_cpu_2port #(
    .EXTENSION_A(0), .EXTENSION_C(0), .EXTENSION_M(1), .MUL_FAST(1), .MULDIV_UNROLL(1),
    .CSR_COUNTER(0), .U_MODE(0), .DEBUG_SUPPORT(0), .NUM_IRQS(1)
  ) dut (
    .clk(clk), .clk_always_on(clk), .rst_n(rst_n),
    .pwrup_req(), .pwrup_ack(1'b1), .clk_en(), .unblock_out(), .unblock_in(1'b0),
    .i_haddr(i_haddr), .i_hwrite(i_hwrite), .i_htrans(i_htrans), .i_hsize(i_hsize), .i_hburst(), .i_hprot(),
    .i_hmastlock(), .i_hmaster(), .i_hready(i_hready), .i_hresp(1'b0), .i_hwdata(i_hwdata), .i_hrdata(i_hrdata),
    .d_haddr(d_haddr), .d_hwrite(d_hwrite), .d_htrans(d_htrans), .d_hsize(d_hsize), .d_hburst(), .d_hprot(),
    .d_hmastlock(), .d_hmaster(), .d_hexcl(), .d_hready(d_hready), .d_hresp(1'b0), .d_hexokay(1'b1),
    .d_hwdata(d_hwdata), .d_hrdata(d_hrdata),
    .fence_i_vld(), .fence_d_vld(), .fence_rdy(1'b1),
    .dbg_req_halt(1'b0), .dbg_req_halt_on_reset(1'b0), .dbg_req_resume(1'b0), .dbg_halted(), .dbg_running(),
    .dbg_data0_rdata(32'b0), .dbg_data0_wdata(), .dbg_data0_wen(), .dbg_instr_data(32'b0),
    .dbg_instr_data_vld(1'b0), .dbg_instr_data_rdy(), .dbg_instr_caught_exception(), .dbg_instr_caught_ebreak(),
    .dbg_sbus_addr(32'b0), .dbg_sbus_write(1'b0), .dbg_sbus_size(2'b0), .dbg_sbus_vld(1'b0), .dbg_sbus_rdy(),
    .dbg_sbus_err(), .dbg_sbus_wdata(32'b0), .dbg_sbus_rdata(),
    .mhartid_val(32'b0), .eco_version(4'b0), .irq(1'b0), .soft_irq(1'b0), .timer_irq(1'b0));

  logic [31:0] ram [0:32767];
  int unsigned cyc = 0, nfetch = 0, ndata = 0;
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
  int unsigned WSI = 0, WSD = 0;
  initial begin
    if (!$value$plusargs("ws=%d", WS)) WS = 0;
    WSI = WS; WSD = WS;
    void'($value$plusargs("iws=%d", WSI));
    void'($value$plusargs("dws=%d", WSD));
  end
  // AHB-Lite: every data phase lasts 1+WS cycles (hready low for WS cycles). WS = 0 = original.
  logic i_hready, d_hready;
  logic i_v_q = 0; logic [31:0] i_a_q; int unsigned icnt = 0;
  assign i_hready = !i_v_q || icnt == 0;
  assign i_hrdata = ram[i_a_q[16:2]];
  always @(posedge clk) begin
    if (i_v_q && icnt != 0) icnt <= icnt - 1;
    if (i_hready) begin
      i_v_q <= i_htrans[1]; i_a_q <= i_haddr; icnt <= WSI;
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
      d_v_q <= d_htrans[1]; d_a_q <= d_haddr; d_w_q <= d_hwrite; d_s_q <= d_hsize; dcnt <= WSD;
    end
  end
  initial begin #2_000_000_000; $display("[tb] timeout"); $finish; end
endmodule
