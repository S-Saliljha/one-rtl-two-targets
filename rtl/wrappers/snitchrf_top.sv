// Snitch register file in the configuration the Snitch core uses: 32 x 32 bits, 3 read ports, 1 write port,
// register 0 reads as zero.
module snitchrf_top (
  input  logic              clk_i, rst_ni,
  input  logic [2:0][4:0]   raddr_i,
  output logic [2:0][31:0]  rdata_o,
  input  logic [4:0]        waddr_i,
  input  logic [31:0]       wdata_i,
  input  logic              we_i
);
  snitch_regfile #(.DataWidth(32), .NrReadPorts(3), .NrWritePorts(1), .ZeroRegZero(1), .AddrWidth(5)) rf (
    .clk_i, .rst_ni, .raddr_i, .rdata_o, .waddr_i, .wdata_i, .we_i);
endmodule
