// Parameterised-memory testbench for Ibex (OBI-style: grant same cycle, rvalid next cycle)
`timescale 1ns/1ps
module tb;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic        instr_req, instr_gnt, instr_rvalid, instr_err;
  logic [31:0] instr_addr, instr_rdata;
  logic        data_req, data_gnt, data_rvalid, data_we, data_err;
  logic [3:0]  data_be;
  logic [31:0] data_addr, data_wdata, data_rdata;
  localparam bit  BTA = `ifdef IBEX_BTA 1'b1 `else 1'b0 `endif;
  localparam bit  WBS = `ifdef IBEX_WBS 1'b1 `else 1'b0 `endif;
  localparam ibex_pkg::rv32m_e RV32M = `ifdef IBEX_MUL1 ibex_pkg::RV32MSingleCycle `else ibex_pkg::RV32MFast `endif;
  ibex_top #(.RV32M(RV32M), .BranchTargetALU(BTA), .WritebackStage(WBS), .RegFile(ibex_pkg::RegFileFF)) dut (
    .clk_i(clk), .rst_ni(rst_n), .test_en_i(1'b0),
    .ram_cfg_icache_tag_i('0), .ram_cfg_icache_data_i('0),
    .hart_id_i(32'b0), .boot_addr_i(32'h0),
    .instr_req_o(instr_req), .instr_gnt_i(instr_gnt), .instr_rvalid_i(instr_rvalid),
    .instr_addr_o(instr_addr), .instr_rdata_i(instr_rdata), .instr_rdata_intg_i(7'b0), .instr_err_i(instr_err),
    .data_req_o(data_req), .data_gnt_i(data_gnt), .data_rvalid_i(data_rvalid), .data_we_o(data_we),
    .data_be_o(data_be), .data_addr_o(data_addr), .data_wdata_o(data_wdata), .data_wdata_intg_o(),
    .data_rdata_i(data_rdata), .data_rdata_intg_i(7'b0), .data_err_i(data_err),
    .irq_software_i(1'b0), .irq_timer_i(1'b0), .irq_external_i(1'b0), .irq_fast_i(15'b0), .irq_nm_i(1'b0),
    .scramble_key_valid_i(1'b0), .scramble_key_i('0), .scramble_nonce_i('0), .scramble_req_o(),
    .debug_req_i(1'b0), .crash_dump_o(), .double_fault_seen_o(),
    .fetch_enable_i(ibex_pkg::IbexMuBiOn), .alert_minor_o(), .alert_major_internal_o(), .alert_major_bus_o(),
    .core_sleep_o());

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

  // instruction port
  logic [31:0] i_now;
  assign i_now = ram[instr_addr[16:2]];
  memport #(.PFX("i")) mi (.clk(clk), .rst_n(rst_n), .req(instr_req), .gnt(instr_gnt), .rdata_now(i_now),
                           .rvalid(instr_rvalid), .rdata(instr_rdata));
  // data port: access performed at acceptance
  logic [31:0] d_now;
  always_comb begin
    d_now = 32'b0;
    if (data_addr[31:28] == 4'h1) begin if (data_addr[3:0] == 4'h4) d_now = cyc; end
    else d_now = ram[data_addr[16:2]];
  end
  memport #(.PFX("d")) md (.clk(clk), .rst_n(rst_n), .req(data_req), .gnt(data_gnt), .rdata_now(d_now),
                           .rvalid(data_rvalid), .rdata(data_rdata));
  always @(posedge clk) if (data_gnt && data_we) begin
    if (data_addr[31:28] == 4'h1) begin
      if (data_addr[3:0] == 4'h0) $write("%c", data_wdata[7:0]);
      if (data_addr[3:0] == 4'h8) begin
        $display("\n[tb] exit code %0d at cycle %0d", data_wdata, cyc);
        $display("[tb] %s", mi.stats());
        $display("[tb] %s", md.stats());
        $finish;
      end
    end else begin
      if (data_be[0]) ram[data_addr[16:2]][7:0]   <= data_wdata[7:0];
      if (data_be[1]) ram[data_addr[16:2]][15:8]  <= data_wdata[15:8];
      if (data_be[2]) ram[data_addr[16:2]][23:16] <= data_wdata[23:16];
      if (data_be[3]) ram[data_addr[16:2]][31:24] <= data_wdata[31:24];
    end
  end
  assign instr_err = 1'b0;
  assign data_err  = 1'b0;
  initial begin #2_000_000_000; $display("[tb] timeout"); $finish; end
endmodule
