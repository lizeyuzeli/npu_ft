#define operator_main baseline_operator_main
#define SCHEDULE 2
#include "gemm.cc"
#undef SCHEDULE
#undef operator_main

extern "C" {
alignas(16) int8_t tile_packed[2][32][16];
}

// Zvt 0.5 transpose using tile subsets. Tile 0 is scratch until ClearTile.
static void pack_with_tiles() {
  vme_msetmtype(MtypeValue(16, 1, 1), 0xc0);  // TEW=8, SEW=8, LMUL=1.
  vme_msettn(16);
  for (int m = 0; m < 2; ++m) {
    for (int k = 0; k < 32; k += 16) {
      for (unsigned row = 0; row < 16; ++row) {
        const int8_t* src = &input[m * 16 + row][k];
        asm volatile(".insn r 0b0000111, 0b111, 0b0001001, x0, %0, %1"
                     :: "r"(src), "r"(row) : "memory");  // vtle8, row TSS.
      }
      for (unsigned col = 0; col < 16; ++col) {
        int8_t* dst = tile_packed[m][k + col];
        const unsigned tss = (1u << 24) | col;
        asm volatile(".insn r 0b0100111, 0b111, 0b0001001, x0, %0, %1"
                     :: "r"(dst), "r"(tss) : "memory");  // vtse8, column TSS.
      }
    }
  }
  // The following vector loads read the columns stored by vtse8.
  asm volatile("fence rw,rw" ::: "memory");
}

extern "C" void operator_main() {
  const unsigned start = cycle();
  pack_with_tiles();
  tile_mode();
  ClearTile<0>(); ClearTile<4>(); ClearTile<8>(); ClearTile<12>();
  mac_mode();
  LOAD4(tile_packed[0][0], 16, v8, v10, v12, v14);
  LOAD4(weights[0], 32, v16, v18, v20, v22);
  for (int k = 0; k < 28; k += 4) {
    mac<0, 8, 16>();
    LOAD4(weights[k] + 16, 32, v0, v2, v4, v6);
    LOAD4(tile_packed[1][k], 16, v24, v26, v28, v30);
    mac<4, 8, 0>();
    LOAD4(tile_packed[0][k + 4], 16, v8, v10, v12, v14);
    mac<8, 24, 16>();
    LOAD4(weights[k + 4], 32, v16, v18, v20, v22);
    mac<12, 24, 0>();
  }
  mac<0, 8, 16>();
  LOAD4(weights[28] + 16, 32, v0, v2, v4, v6);
  LOAD4(tile_packed[1][28], 16, v24, v26, v28, v30);
  mac<4, 8, 0>();
  mac<8, 24, 16>();
  mac<12, 24, 0>();
  tile_mode();
  StoreTile<0>(output[0], 32, 16);
  StoreTile<4>(output[0] + 16, 32, 16);
  StoreTile<8>(output[16], 32, 16);
  StoreTile<12>(output[16] + 16, 32, 16);
  asm volatile("fence rw,rw" ::: "memory");
  elapsed = cycle() - start;
}
