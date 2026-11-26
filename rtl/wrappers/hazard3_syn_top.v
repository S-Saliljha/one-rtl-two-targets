// Hazard3 study configuration: 2-port AHB-Lite, RV32IM (no C, no A), fast multiplier, no debug, no counters
module hazard3_syn_top (
  input clk, input rst_n,
  output [31:0] i_haddr, output [1:0] i_htrans, output [2:0] i_hsize, output i_hwrite, input i_hready, input [31:0] i_hrdata,
  output [31:0] d_haddr, output [1:0] d_htrans, output [2:0] d_hsize, output d_hwrite, input d_hready, input [31:0] d_hrdata,
  output [31:0] d_hwdata);
  wire [31:0] i_hwdata_unused;
  hazard3_cpu_2port #(.EXTENSION_A(0), .EXTENSION_C(0), .EXTENSION_M(1), .MUL_FAST(1), .MULDIV_UNROLL(1),
    .CSR_COUNTER(0), .U_MODE(0), .DEBUG_SUPPORT(0), .NUM_IRQS(1)) core (
    .clk(clk), .clk_always_on(clk), .rst_n(rst_n),
    .pwrup_req(), .pwrup_ack(1'b1), .clk_en(), .unblock_out(), .unblock_in(1'b0),
    .i_haddr(i_haddr), .i_hwrite(i_hwrite), .i_htrans(i_htrans), .i_hsize(i_hsize), .i_hburst(), .i_hprot(),
    .i_hmastlock(), .i_hmaster(), .i_hready(i_hready), .i_hresp(1'b0), .i_hwdata(i_hwdata_unused), .i_hrdata(i_hrdata),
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
endmodule
