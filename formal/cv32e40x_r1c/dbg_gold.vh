	genvar d_i;
	generate for (d_i = 0; d_i < 32; d_i = d_i + 1) begin : g_dbg
		wire [4:0] d_a = d_i;
		assign dbg_o[d_i*32+:32] = (d_i < REGFILE_NUM_WORDS) ? mem[d_a] : 32'b0;
	end endgenerate
