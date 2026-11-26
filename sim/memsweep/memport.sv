// Parameterised memory port model.
//   L : latency, cycles from acceptance (grant) to the response (rvalid). L = 1 is single-cycle memory.
//   I : initiation interval, minimum cycles between two acceptances. I = 1 accepts every cycle.
//   Q : maximum accepted-but-unanswered requests the memory will hold.
// Blocking memory is I = L (equivalently Q = 1); fully pipelined memory is I = 1 with Q >= L.
// Responses are returned in order. The testbench performs the access at acceptance and passes
// the read value in rdata_now; this module only models timing and keeps statistics.
// Settings come from plusargs +<P>L=, +<P>I=, +<P>Q= (P = PFX), falling back to +L=, +I=, +Q=.
module memport #(parameter string PFX = "i") (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        req,
  output logic        gnt,
  input  logic [31:0] rdata_now,
  output logic        rvalid,
  output logic [31:0] rdata
);
  int unsigned L = 1, I = 1, Q = 64;
  initial begin
    int unsigned v;
    if ($value$plusargs("L=%d", v)) L = v;
    if ($value$plusargs("I=%d", v)) I = v;
    if ($value$plusargs("Q=%d", v)) Q = v;
    if (PFX == "i") begin
      if ($value$plusargs("iL=%d", v)) L = v;
      if ($value$plusargs("iI=%d", v)) I = v;
      if ($value$plusargs("iQ=%d", v)) Q = v;
    end else begin
      if ($value$plusargs("dL=%d", v)) L = v;
      if ($value$plusargs("dI=%d", v)) I = v;
      if ($value$plusargs("dQ=%d", v)) Q = v;
    end
    if (L < 1) L = 1;
    if (I < 1) I = 1;
    if (Q < 1) Q = 1;
  end

  localparam int N = 64;
  longint unsigned cyc = 0;
  longint unsigned due [N];
  logic   [31:0]   val [N];
  int unsigned     head = 0, tail = 0, nout = 0, since = 1000;

  // statistics
  longint unsigned n_acc = 0, n_stall = 0, sum_out = 0, busy = 0;
  int unsigned     max_out = 0;

  assign gnt = rst_n && req && (since >= I) && (nout < Q);

  always @(posedge clk) begin
    int unsigned n;
    cyc <= cyc + 1;
    rvalid <= 1'b0;
    n = nout;
    if (gnt) begin
      due[tail] = cyc + L;
      val[tail] = rdata_now;
      tail = (tail + 1) % N;
      n = n + 1;
      n_acc <= n_acc + 1;
      since <= 1;
    end else if (since < 1000) since <= since + 1;
    // in flight this cycle = accepted and not yet answered, counting a request accepted this cycle
    if (n > max_out) max_out <= n;
    if (rst_n && req && !gnt) n_stall <= n_stall + 1;
    if (n > 0 && due[head] == cyc + 1) begin
      rvalid <= 1'b1;
      rdata  <= val[head];
      head = (head + 1) % N;
      n = n - 1;
    end
    sum_out <= sum_out + nout;
    if (nout > 0) busy <= busy + 1;
    nout <= n;
  end

  function automatic string stats();
    return $sformatf("%s: L=%0d I=%0d Q=%0d acc=%0d stall=%0d mean_out=%.3f busy=%0d max_out=%0d",
                     PFX, L, I, Q, n_acc, n_stall, (cyc == 0) ? 0.0 : real'(sum_out) / real'(cyc), busy, max_out);
  endfunction
endmodule
