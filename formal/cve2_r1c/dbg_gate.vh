	genvar d_i;
	generate for (d_i = 0; d_i < 32; d_i = d_i + 1) begin : g_dbg
		assign dbg_o[d_i*32+:32] = (d_i == 0 || d_i >= NUM_WORDS) ? 32'b0 : mem[d_i];
	end endgenerate
