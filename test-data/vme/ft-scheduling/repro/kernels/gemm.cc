#include <cstddef>
#include "tests/cocotb/vme_test/vme_test_utils.h"

extern "C" {
alignas(16) int8_t input[32][32], weights[32][32];
alignas(16) int32_t output[32][32];
uint32_t elapsed;
}
alignas(16) static int8_t packed[2][32][16];

// Reuse the original Gemma packing, configuration and tile store helpers.
#include "legacy.cc"

static unsigned cycle() {
  unsigned value;
  asm volatile("csrr %0,mcycle" : "=r"(value) :: "memory");
  return value;
}

static void tile_mode() {
  vme_msetmtype(MtypeValue(16,1,1), kInt32Vtype);
  vme_msettn(16);
}

static void mac_mode() {
  vme_msetmtype(MtypeValue(16,4,3), kInt8SignedVtype);
  vme_msettn(16);
}

#define LOAD4(P, S, R0, R1, R2, R3) \
  asm volatile("vle8.v " #R0 ",(%0)\n vle8.v " #R1 ",(%1)\n vle8.v " #R2 ",(%2)\n vle8.v " #R3 ",(%3)" \
               :: "r"(P), "r"((P)+(S)), "r"((P)+2*(S)), "r"((P)+3*(S)) : "memory")

template<int Tile, int A, int B>
static inline void mac() {
  asm volatile(".word %0" :: "i"(ZvtWord(0x3c,A,B,0,2*Tile+1,kZvtOpcodeOpVe)) : "memory");
}

static void interleave_two() {
  for (int m=0; m<2; ++m) {
    PackA(input[m*16],16,32,packed[0][0]);
    tile_mode();
    ClearTile<0>(); ClearTile<4>();
    mac_mode();
    for (int k=0; k<32; k+=4) {
      LoadA(packed[0][k],4);
      Accumulate<0>(weights[k],32,4);
      Accumulate<4>(weights[k]+16,32,4);
    }
    tile_mode();
    StoreTile<0>(output[m*16],32,16);
    StoreTile<4>(output[m*16]+16,32,16);
  }
}

static void reuse_four() {
  PackA(input[0],16,32,packed[0][0]);
  PackA(input[16],16,32,packed[1][0]);
  tile_mode();
  ClearTile<0>(); ClearTile<4>(); ClearTile<8>(); ClearTile<12>();
  mac_mode();
  for (int k=0; k<32; k+=4) {
    LoadA(packed[0][k],4);
    LOAD4(packed[1][k],16,v24,v26,v28,v30);
    LOAD4(weights[k],32,v16,v18,v20,v22);
    LOAD4(weights[k]+16,32,v0,v2,v4,v6);
    mac<0,8,16>(); mac<4,8,0>(); mac<8,24,16>(); mac<12,24,0>();
  }
  tile_mode();
  StoreTile<0>(output[0],32,16);
  StoreTile<4>(output[0]+16,32,16);
  StoreTile<8>(output[16],32,16);
  StoreTile<12>(output[16]+16,32,16);
}

// A comes straight from row-major DTCM, one vector for a fixed k.
#define STRIDE4(P, D, R0, R1, R2, R3) \
  asm volatile("vlse8.v " #R0 ",(%0),%4\n vlse8.v " #R1 ",(%1),%4\n" \
               "vlse8.v " #R2 ",(%2),%4\n vlse8.v " #R3 ",(%3),%4" \
               :: "r"(P), "r"((P)+1), "r"((P)+2), "r"((P)+3), "r"(D) : "memory")

template<bool Direct, bool Prefetch>
static void streamed_interleave() {
  for (int m = 0; m < 2; ++m) {
    if constexpr (!Direct) PackA(input[m*16],16,32,packed[0][0]);
    tile_mode();
    ClearTile<0>(); ClearTile<4>();
    mac_mode();
    if constexpr (Prefetch) {
      if constexpr (Direct) { STRIDE4(input[m*16],32,v8,v10,v12,v14); }
      else LoadA(packed[0][0],4);
    }
    for (int k=0; k<32; k+=4) {
      if constexpr (!Prefetch) { STRIDE4(input[m*16]+k,32,v8,v10,v12,v14); }
      Accumulate<0>(weights[k],32,4);
      if constexpr (Prefetch) {
        // The current A must remain live for mt4, so stage next A in v24+.
        if (k+4<32) {
          if constexpr (Direct) { STRIDE4(input[m*16]+k+4,32,v24,v26,v28,v30); }
          else { LOAD4(packed[0][k+4],16,v24,v26,v28,v30); }
        }
      }
      Accumulate<4>(weights[k]+16,32,4);
      if constexpr (Prefetch) {
        k+=4;
        LOAD4(weights[k],32,v16,v18,v20,v22);
        mac<0,24,16>();
        if (k+4<32) {
          if constexpr (Direct) { STRIDE4(input[m*16]+k+4,32,v8,v10,v12,v14); }
          else LoadA(packed[0][k+4],4);
        }
        LOAD4(weights[k]+16,32,v16,v18,v20,v22);
        mac<4,24,16>();
      }
    }
    tile_mode();
    StoreTile<0>(output[m*16],32,16);
    StoreTile<4>(output[m*16]+16,32,16);
  }
}

static void direct_reuse() {
  tile_mode();
  ClearTile<0>(); ClearTile<4>(); ClearTile<8>(); ClearTile<12>();
  mac_mode();
  for (int k=0; k<32; k+=4) {
    STRIDE4(input[0]+k,32,v8,v10,v12,v14);
    STRIDE4(input[16]+k,32,v24,v26,v28,v30);
    LOAD4(weights[k],32,v16,v18,v20,v22);
    LOAD4(weights[k]+16,32,v0,v2,v4,v6);
    mac<0,8,16>(); mac<4,8,0>(); mac<8,24,16>(); mac<12,24,0>();
  }
  tile_mode();
  StoreTile<0>(output[0],32,16);
  StoreTile<4>(output[0]+16,32,16);
  StoreTile<8>(output[16],32,16);
  StoreTile<12>(output[16]+16,32,16);
}

extern "C" void operator_main() {
  const unsigned start=cycle();
  if constexpr (SCHEDULE == 0)
    vme_matmul_int8(input[0],weights[0],output[0],32,32,32,packed[0][0],true);
  else if constexpr (SCHEDULE == 1)
    interleave_two();
  else if constexpr (SCHEDULE == 2)
    reuse_four();
  else if constexpr (SCHEDULE == 3)
    streamed_interleave<true, false>();
  else if constexpr (SCHEDULE == 4)
    streamed_interleave<false, true>();
  else if constexpr (SCHEDULE == 5)
    streamed_interleave<true, true>();
  else
    direct_reuse();
  asm volatile("fence rw,rw" ::: "memory");
  elapsed=cycle()-start;
}
