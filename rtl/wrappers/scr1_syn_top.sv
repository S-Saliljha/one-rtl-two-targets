// SCR1 study configuration (see patched scr1_arch_description.svh: RV32IM, no C, no debug, no IPIC, no TCM)
`include "scr1_arch_description.svh"
`include "scr1_memif.svh"
module scr1_syn_top (
  input logic clk, input logic rst_n,
  input logic iack, output logic ireq, output logic icmd, output logic [31:0] iaddr, input logic [31:0] irdata, input logic [1:0] iresp,
  input logic dack, output logic dreq, output logic dcmd, output logic [1:0] dwidth, output logic [31:0] daddr, output logic [31:0] dwdata, input logic [31:0] drdata, input logic [1:0] dresp);
  type_scr1_mem_cmd_e icmd_e, dcmd_e; type_scr1_mem_width_e dwidth_e;
  scr1_core_top core (
    .pwrup_rst_n(rst_n), .rst_n(rst_n), .cpu_rst_n(rst_n), .test_mode(1'b0), .test_rst_n(1'b1), .clk(clk),
    .core_rst_n_o(), .core_rdc_qlfy_o(), .core_fuse_mhartid_i(32'b0),
    .core_irq_ext_i(1'b0), .core_irq_soft_i(1'b0), .core_irq_mtimer_i(1'b0), .core_mtimer_val_i(64'b0),
    .imem2core_req_ack_i(iack), .core2imem_req_o(ireq), .core2imem_cmd_o(icmd_e), .core2imem_addr_o(iaddr),
    .imem2core_rdata_i(irdata), .imem2core_resp_i(type_scr1_mem_resp_e'(iresp)),
    .dmem2core_req_ack_i(dack), .core2dmem_req_o(dreq), .core2dmem_cmd_o(dcmd_e), .core2dmem_width_o(dwidth_e),
    .core2dmem_addr_o(daddr), .core2dmem_wdata_o(dwdata), .dmem2core_rdata_i(drdata), .dmem2core_resp_i(type_scr1_mem_resp_e'(dresp)));
  assign icmd = icmd_e; assign dcmd = dcmd_e; assign dwidth = dwidth_e;
endmodule
