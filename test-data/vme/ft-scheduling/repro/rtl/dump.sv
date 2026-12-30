module vme_fsdb_dump;
  initial begin
    $fsdbDumpfile("gemm-k32.fsdb");
    $fsdbDumpvars(0, VmeCoreMiniAxi.core.score.retirement_buffer.io_nSpace);
    $fsdbDumpvars(0, VmeCoreMiniAxi.core.score.retirement_buffer.exp_credit_limit);
    $fsdbDumpvars(0, VmeCoreMiniAxi.core.score.retirement_buffer._instBuffer_io_nSpace);
    $fsdbDumpvars(0, VmeCoreMiniAxi.core.score._dispatch_io_lsu_0_valid);
    $fsdbDumpvars(0, VmeCoreMiniAxi.core.score._dispatch_io_lsu_0_bits_pc);
    $fsdbDumpvars(1, VmeCoreMiniAxi.core.rvvCore.rvvCoreWrapper.core.backend, "+struct", "+mda");
    $fsdbDumpvars(1, VmeCoreMiniAxi.core.rvvCore.rvvCoreWrapper.core.backend.u_zvt_rs, "+struct", "+mda");
    $fsdbDumpvars(3, VmeCoreMiniAxi.core.rvvCore.rvvCoreWrapper.core.backend.vme, "+struct", "+mda");
    $fsdbDumpvars(1, VmeCoreMiniAxi.core.rvvCore.rvvCoreWrapper.core.backend.vme.zvtPeArray.peBlkID[0].peBlock, "+struct", "+mda");
    $fsdbDumpvars(1, VmeCoreMiniAxi.core.rvvCore.rvvCoreWrapper.core.backend.vme.zvtPeArray.peBlkID[1].peBlock, "+struct", "+mda");
    $fsdbDumpvars(1, VmeCoreMiniAxi.core.rvvCore.rvvCoreWrapper.core.backend.vme.zvtPeArray.peBlkID[2].peBlock, "+struct", "+mda");
    $fsdbDumpvars(1, VmeCoreMiniAxi.core.rvvCore.rvvCoreWrapper.core.backend.vme.zvtPeArray.peBlkID[3].peBlock, "+struct", "+mda");
  end
endmodule
