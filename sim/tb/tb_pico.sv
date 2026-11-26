// pico: 128 KB RAM at 0, MMIO at 0x1000_0000 (+0 putchar, +4 cycle counter, +8 exit).
// Memory answers after 1+WS cycles, one access at a time per port (+ws=N, default 0 = ideal memory).
//  +0 write = putchar, +4 read = cycle counter, +8 write = exit code
`timescale 1ns/1ps
`ifndef HALFP
`define HALFP 5
`endif
module tb;
  logic clk = 0, resetn = 0;
  always #(`HALFP) clk = ~clk;
  logic        mem_valid, mem_instr, mem_ready;
  logic [31:0] mem_addr, mem_wdata, mem_rdata;
  logic [3:0]  mem_wstrb;
  logic        trap;
  pico_syn_top dut (.clk(clk), .resetn(resetn), .trap(trap),
    .mem_valid(mem_valid), .mem_instr(mem_instr), .mem_ready(mem_ready),
    .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb), .mem_rdata(mem_rdata));
  logic [31:0] ram [0:32767];
  int unsigned cyc = 0, instr_fetch = 0, data_acc = 0;
  // CoreMark/Embench read the cycle counter at the start and end of the timed region.
  // With GLSIM defined the simulator stops there so a script can record switching activity.
  int unsigned nmark = 0;
  task automatic mark();
    nmark++;
    if (nmark == 1) begin $display("[tb] TIMED_START cycle %0d", cyc); `ifdef GLSIM $stop; `endif end
    if (nmark == 2) begin $display("[tb] TIMED_STOP cycle %0d", cyc); `ifdef GLSIM $stop; `endif end
  endtask
  int unsigned WS = 0, wcnt = 0;
  initial if (!$value$plusargs("ws=%d", WS)) WS = 0;
  initial begin
    string hf;
    for (int i=0;i<32768;i++) ram[i]=0;
    if (!$value$plusargs("hex=%s", hf)) hf = "build/coremark.hex";
    $readmemh(hf, ram);
    repeat (10) @(posedge clk);
    resetn = 1;
  end
  always @(posedge clk) if (resetn) cyc <= cyc + 1;
  // 1-cycle ideal memory: ready the cycle after valid is seen
  logic ready_q;
  always @(posedge clk) begin
    ready_q <= 0; mem_ready <= 0;
    if (resetn && mem_valid && !mem_ready && wcnt < WS) wcnt <= wcnt + 1;
    else if (resetn && mem_valid && !mem_ready) begin
      wcnt <= 0;
      mem_ready <= 1;
      if (mem_addr[31:28] == 4'h1) begin
        case (mem_addr[3:0])
          4'h0: if (|mem_wstrb) $write("%c", mem_wdata[7:0]);
          4'h4: begin mem_rdata <= cyc; if (!(|mem_wstrb)) mark(); end
          4'h8: if (|mem_wstrb) begin $display("\n[tb] exit code %0d at cycle %0d, fetches %0d data %0d", mem_wdata, cyc, instr_fetch, data_acc); $finish; end
          default: ;
        endcase
      end else begin
        if (mem_instr) instr_fetch <= instr_fetch + 1; else data_acc <= data_acc + 1;
        if (|mem_wstrb) begin
          if (mem_wstrb[0]) ram[mem_addr[16:2]][7:0]   <= mem_wdata[7:0];
          if (mem_wstrb[1]) ram[mem_addr[16:2]][15:8]  <= mem_wdata[15:8];
          if (mem_wstrb[2]) ram[mem_addr[16:2]][23:16] <= mem_wdata[23:16];
          if (mem_wstrb[3]) ram[mem_addr[16:2]][31:24] <= mem_wdata[31:24];
        end else mem_rdata <= ram[mem_addr[16:2]];
      end
    end
  end
  always @(posedge clk) if (trap) begin $display("[tb] TRAP at cycle %0d", cyc); $finish; end
  initial begin #(64'd1_000_000_000_000); $display("[tb] timeout"); $finish; end
endmodule
