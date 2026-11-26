	genvar d_i;
	generate for (d_i = 0; d_i < 32; d_i = d_i + 1) begin : g_dbg
		if (d_i == 0) begin : z assign dbg_o[31:0] = 32'b0; end
		else begin : n assign dbg_o[d_i*32+:32] = mprf_int[(32 - d_i)*32+:32]; end
	end endgenerate
