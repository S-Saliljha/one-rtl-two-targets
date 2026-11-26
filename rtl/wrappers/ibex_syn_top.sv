// Ibex study configuration.
// Variants: IBEX_RF_LATCH / IBEX_RF_FPGA select the register file (default: flip-flops);
// IBEX_BTA, IBEX_WBS, IBEX_MUL1 enable branch-target ALU, writeback stage, single-cycle multiplier.
module ibex_syn_top (
  input  logic clk_i, input logic rst_ni,
  output logic instr_req_o, input logic instr_gnt_i, input logic instr_rvalid_i,
  output logic [31:0] instr_addr_o, input logic [31:0] instr_rdata_i,
  output logic data_req_o, input logic data_gnt_i, input logic data_rvalid_i, output logic data_we_o,
  output logic [3:0] data_be_o, output logic [31:0] data_addr_o, output logic [31:0] data_wdata_o,
  input logic [31:0] data_rdata_i);
  localparam bit BTA = `ifdef IBEX_BTA 1'b1 `else 1'b0 `endif;
  localparam bit WBS = `ifdef IBEX_WBS 1'b1 `else 1'b0 `endif;
  localparam ibex_pkg::regfile_e RF = `ifdef IBEX_RF_LATCH ibex_pkg::RegFileLatch `elsif IBEX_RF_FPGA ibex_pkg::RegFileFPGA `else ibex_pkg::RegFileFF `endif;
  localparam ibex_pkg::rv32m_e RV32M = `ifdef IBEX_MUL1 ibex_pkg::RV32MSingleCycle `else ibex_pkg::RV32MFast `endif;
  ibex_top #(.RV32M(RV32M), .BranchTargetALU(BTA), .WritebackStage(WBS), .RegFile(RF)) core (
    .clk_i(clk_i), .rst_ni(rst_ni), .test_en_i(1'b0),
    .ram_cfg_icache_tag_i('0), .ram_cfg_icache_data_i('0), .hart_id_i(32'b0), .boot_addr_i(32'h0),
    .instr_req_o(instr_req_o), .instr_gnt_i(instr_gnt_i), .instr_rvalid_i(instr_rvalid_i),
    .instr_addr_o(instr_addr_o), .instr_rdata_i(instr_rdata_i), .instr_rdata_intg_i(7'b0), .instr_err_i(1'b0),
    .data_req_o(data_req_o), .data_gnt_i(data_gnt_i), .data_rvalid_i(data_rvalid_i), .data_we_o(data_we_o),
    .data_be_o(data_be_o), .data_addr_o(data_addr_o), .data_wdata_o(data_wdata_o), .data_wdata_intg_o(),
    .data_rdata_i(data_rdata_i), .data_rdata_intg_i(7'b0), .data_err_i(1'b0),
    .irq_software_i(1'b0), .irq_timer_i(1'b0), .irq_external_i(1'b0), .irq_fast_i(15'b0), .irq_nm_i(1'b0),
    .scramble_key_valid_i(1'b0), .scramble_key_i('0), .scramble_nonce_i('0), .scramble_req_o(),
    .debug_req_i(1'b0), .crash_dump_o(), .double_fault_seen_o(),
    .fetch_enable_i(ibex_pkg::IbexMuBiOn), .alert_minor_o(), .alert_major_internal_o(), .alert_major_bus_o(),
    .core_sleep_o());
endmodule
