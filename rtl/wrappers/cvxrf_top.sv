// CV32E40X register file in its default configuration: 32 x 32 bits (RV32I), 2 read ports, 1 write port.
module cvxrf_top import cv32e40x_pkg::*; (
  input  logic        clk, rst_n,
  input  logic [4:0]  raddr0, raddr1, waddr,
  output logic [31:0] rdata0, rdata1,
  input  logic [31:0] wdata,
  input  logic        we
);
  rf_addr_t ra [2]; logic [31:0] rd [2]; rf_addr_t wa [1]; logic [31:0] wd [1]; logic wen [1];
  assign ra[0] = raddr0; assign ra[1] = raddr1; assign rdata0 = rd[0]; assign rdata1 = rd[1];
  assign wa[0] = waddr; assign wd[0] = wdata; assign wen[0] = we;
  cv32e40x_register_file #(.REGFILE_NUM_READ_PORTS(2), .RV32(RV32I)) rf (
    .clk, .rst_n, .raddr_i(ra), .rdata_o(rd), .waddr_i(wa), .wdata_i(wd), .we_i(wen));
endmodule
