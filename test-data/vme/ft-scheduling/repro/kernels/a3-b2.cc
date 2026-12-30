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
    asm volatile("vle8.v v8,(%0)" :: "r"((tile_packed[0][0]) + 0) : "memory");
    asm volatile("vle8.v v10,(%0)" :: "r"((tile_packed[0][0]) + 16) : "memory");
    asm volatile("vle8.v v12,(%0)" :: "r"((tile_packed[0][0]) + 32) : "memory");
    asm volatile("vle8.v v14,(%0)" :: "r"((tile_packed[0][0]) + 48) : "memory");
    asm volatile("vle8.v v16,(%0)" :: "r"((weights[0]) + 0) : "memory");
    asm volatile("vle8.v v18,(%0)" :: "r"((weights[0]) + 32) : "memory");
    asm volatile("vle8.v v20,(%0)" :: "r"((weights[0]) + 64) : "memory");
    asm volatile("vle8.v v22,(%0)" :: "r"((weights[0]) + 96) : "memory");
  for (int k=0; k<28; k+=4) {
    mac<0, 8, 16>();
    asm volatile("vle8.v v0,(%0)" :: "r"((weights[k] + 16) + 0) : "memory");
    asm volatile("vle8.v v2,(%0)" :: "r"((weights[k] + 16) + 32) : "memory");
    asm volatile("vle8.v v4,(%0)" :: "r"((weights[k] + 16) + 64) : "memory");
    asm volatile("vle8.v v6,(%0)" :: "r"((weights[k] + 16) + 96) : "memory");
    asm volatile("vle8.v v24,(%0)" :: "r"((tile_packed[1][k]) + 0) : "memory");
    asm volatile("vle8.v v26,(%0)" :: "r"((tile_packed[1][k]) + 16) : "memory");
    asm volatile("vle8.v v28,(%0)" :: "r"((tile_packed[1][k]) + 32) : "memory");
    asm volatile("vle8.v v30,(%0)" :: "r"((tile_packed[1][k]) + 48) : "memory");
    mac<4, 8, 0>();
    asm volatile("vle8.v v8,(%0)" :: "r"((tile_packed[0][k + 4]) + 0) : "memory");
    asm volatile("vle8.v v10,(%0)" :: "r"((tile_packed[0][k + 4]) + 16) : "memory");
    asm volatile("vle8.v v12,(%0)" :: "r"((tile_packed[0][k + 4]) + 32) : "memory");
    mac<8, 24, 16>();
    asm volatile("vle8.v v14,(%0)" :: "r"((tile_packed[0][k + 4]) + 48) : "memory");
    asm volatile("vle8.v v16,(%0)" :: "r"((weights[k + 4]) + 0) : "memory");
    asm volatile("vle8.v v18,(%0)" :: "r"((weights[k + 4]) + 32) : "memory");
    mac<12, 24, 0>();
    asm volatile("vle8.v v20,(%0)" :: "r"((weights[k + 4]) + 64) : "memory");
    asm volatile("vle8.v v22,(%0)" :: "r"((weights[k + 4]) + 96) : "memory");
  }
    mac<0, 8, 16>();
    asm volatile("vle8.v v0,(%0)" :: "r"((weights[28] + 16) + 0) : "memory");
    asm volatile("vle8.v v2,(%0)" :: "r"((weights[28] + 16) + 32) : "memory");
    asm volatile("vle8.v v4,(%0)" :: "r"((weights[28] + 16) + 64) : "memory");
    asm volatile("vle8.v v6,(%0)" :: "r"((weights[28] + 16) + 96) : "memory");
    asm volatile("vle8.v v24,(%0)" :: "r"((tile_packed[1][28]) + 0) : "memory");
    asm volatile("vle8.v v26,(%0)" :: "r"((tile_packed[1][28]) + 16) : "memory");
    asm volatile("vle8.v v28,(%0)" :: "r"((tile_packed[1][28]) + 32) : "memory");
    asm volatile("vle8.v v30,(%0)" :: "r"((tile_packed[1][28]) + 48) : "memory");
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
