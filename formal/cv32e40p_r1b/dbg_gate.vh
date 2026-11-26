	genvar d_i;
	generate for (d_i = 0; d_i < 32; d_i = d_i + 1) begin : g_dbg
		assign dbg_o[d_i*32+:32] = (d_i == 0) ? 32'b0 : (lvt[d_i] ? bank_b[d_i] : bank_a[d_i]);
	end endgenerate
