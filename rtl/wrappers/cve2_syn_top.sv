// Study wrapper: CVE2 with RV32IM (fast multiplier), simple OBI-style ports as for Ibex.
module cve2_syn_top (
  input  logic clk_i, input logic rst_ni,
  output logic instr_req_o, input logic instr_gnt_i, input logic instr_rvalid_i,
  output logic [31:0] instr_addr_o, input logic [31:0] instr_rdata_i,
  output logic data_req_o, input logic data_gnt_i, input logic data_rvalid_i, output logic data_we_o,
  output logic [3:0] data_be_o, output logic [31:0] data_addr_o, output logic [31:0] data_wdata_o,
  input logic [31:0] data_rdata_i);
  cve2_top #(.RV32M(cve2_pkg::RV32MFast)) core (
    .clk_i(clk_i), .rst_ni(rst_ni), .test_en_i(1'b0), .ram_cfg_i('0),
    .hart_id_i(32'b0), .boot_addr_i(32'h0),
    .instr_req_o(instr_req_o), .instr_gnt_i(instr_gnt_i), .instr_rvalid_i(instr_rvalid_i),
    .instr_addr_o(instr_addr_o), .instr_rdata_i(instr_rdata_i), .instr_err_i(1'b0),
    .data_req_o(data_req_o), .data_gnt_i(data_gnt_i), .data_rvalid_i(data_rvalid_i), .data_we_o(data_we_o),
    .data_be_o(data_be_o), .data_addr_o(data_addr_o), .data_wdata_o(data_wdata_o),
    .data_rdata_i(data_rdata_i), .data_err_i(1'b0),
    .x_issue_valid_o(), .x_issue_ready_i(1'b0), .x_issue_req_o(), .x_issue_resp_i('0), .x_register_o(),
    .x_commit_valid_o(), .x_commit_o(), .x_result_valid_i(1'b0), .x_result_ready_o(), .x_result_i('0),
    .irq_software_i(1'b0), .irq_timer_i(1'b0), .irq_external_i(1'b0), .irq_fast_i(16'b0), .irq_nm_i(1'b0),
    .debug_req_i(1'b0), .debug_halted_o(), .dm_halt_addr_i(32'h0), .dm_exception_addr_i(32'h0), .crash_dump_o(),
    .fetch_enable_i(1'b1), .core_sleep_o());
endmodule
