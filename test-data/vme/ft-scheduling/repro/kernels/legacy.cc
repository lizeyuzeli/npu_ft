// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
#include <stddef.h>
#include <stdint.h>

#include "tests/cocotb/vme_test/vme_test_utils.h"

namespace {

constexpr size_t kTileEdge = 16;
constexpr size_t kStep = 4;
constexpr uint32_t kInt8SignedVtype = 0x1c0;  // e8, m1, altfmt=1 (signed B).
constexpr uint32_t kInt32Vtype = 0xd2;        // e32, m4.

size_t TileSize(size_t remaining) {
  return remaining < kTileEdge ? remaining : kTileEdge;
}

// Transpose each M panel of A into K rows of 16 elements for reuse across N.
// Contiguous source spans become strided stores into the packed panel.
void PackA(const int8_t* a, size_t rows, size_t k_size, int8_t* panel) {
  for (size_t m = 0; m < rows; ++m) {
    for (size_t k = 0; k < k_size;) {
      size_t vl;
      asm volatile(
          "vsetvli %[vl], %[remaining], e8, m1, ta, ma\n"
          "vle8.v v4, (%[src])\n"
          "vsse8.v v4, (%[dst]), %[stride]"
          : [vl] "=&r"(vl)
          : [remaining] "r"(k_size - k), [src] "r"(a + m * k_size + k),
            [dst] "r"(panel + k * kTileEdge + m), [stride] "r"(kTileEdge)
          : "v4", "memory");
      k += vl;
    }
  }
}

template <unsigned Tile>
inline void ClearTile() {
  asm volatile(".word %0" : : "i"(ZvtVtzeroWord(Tile)) : "memory");
}

inline void LoadA(const int8_t* a, size_t k_count) {
  const int8_t* a1 = a + (k_count > 1 ? kTileEdge : 0);
  const int8_t* a2 = a + (k_count > 2 ? 2 * kTileEdge : 0);
  const int8_t* a3 = a + (k_count > 3 ? 3 * kTileEdge : 0);
  asm volatile(
      "vle8.v v8, (%0)\n"
      "vle8.v v10, (%1)\n"
      "vle8.v v12, (%2)\n"
      "vle8.v v14, (%3)"
      :
      : "r"(a), "r"(a1), "r"(a2), "r"(a3)
      : "v8", "v10", "v12", "v14", "memory");
}

template <unsigned Tile>
inline void Accumulate(const int8_t* b, size_t stride, size_t k_count) {
  // tk masks inactive K lanes. Point their loads at a valid row.
  const int8_t* b1 = b + (k_count > 1 ? stride : 0);
  const int8_t* b2 = b + (k_count > 2 ? 2 * stride : 0);
  const int8_t* b3 = b + (k_count > 3 ? 3 * stride : 0);
  asm volatile(
      "vle8.v v16, (%[b0])\n"
      "vle8.v v18, (%[b1])\n"
      "vle8.v v20, (%[b2])\n"
      "vle8.v v22, (%[b3])\n"
      ".word %[mac]"
      :
      : [b0] "r"(b), [b1] "r"(b1), [b2] "r"(b2), [b3] "r"(b3),
        [mac] "i"(ZvtMatmulIntWord(Tile, /*signed_a=*/true))
      : "v16", "v18", "v20", "v22", "memory");
}

template <unsigned Tile>
inline void StoreTile(int32_t* c, size_t stride, size_t rows) {
  for (size_t row = 0; row < rows; ++row) {
    const uint32_t tss = (Tile << 27) | row;
    asm volatile(".insn r 0b0100111, 0b111, 0b0101001, x0, %0, %1"
                 :
                 : "r"(c + row * stride), "r"(tss)
                 : "memory");  // vtse32, one row with vl active elements.
  }
}

template <bool Interleave>
void ComputeTiles(const int8_t* packed_a, const int8_t* b, int32_t* c, size_t rows,
                  size_t cols, size_t k_size, size_t stride) {
  vme_msetmtype(MtypeValue(kTileEdge, 1, 1), kInt32Vtype);
  vme_msettn(kTileEdge);
  ClearTile<0>();
  if constexpr (Interleave) {
    ClearTile<4>();
    ClearTile<8>();
    ClearTile<12>();
  }

  vme_msetmtype(MtypeValue(rows, kStep, 3), kInt8SignedVtype);
  vme_msettn(cols);
  for (size_t k = 0; k < k_size; k += kStep) {
    const size_t k_count = k_size - k < kStep ? k_size - k : kStep;
    if (k_count != kStep) {
      vme_msettk(k_count);
    }
    if (rows != cols) {
      vme_msettn(rows);
    }
    LoadA(packed_a + k * kTileEdge, k_count);
    if (rows != cols) {
      vme_msettn(cols);
    }
    const int8_t* rhs = b + k * stride;
    Accumulate<0>(rhs, stride, k_count);
    if constexpr (Interleave) {
      Accumulate<4>(rhs + kTileEdge, stride, k_count);
      Accumulate<8>(rhs + 2 * kTileEdge, stride, k_count);
      Accumulate<12>(rhs + 3 * kTileEdge, stride, k_count);
    }
  }

  vme_msetmtype(MtypeValue(rows, 1, 1), kInt32Vtype);
  vme_msettn(cols);
  StoreTile<0>(c, stride, rows);
  if constexpr (Interleave) {
    StoreTile<4>(c + kTileEdge, stride, rows);
    StoreTile<8>(c + 2 * kTileEdge, stride, rows);
    StoreTile<12>(c + 3 * kTileEdge, stride, rows);
  }
}

}  // namespace

// C = A[M,K] * B[K,N], all row-major. Scratch is K*16 bytes.
extern "C" void vme_matmul_int8(const int8_t* a, const int8_t* b, int32_t* c, size_t m_size,
                                 size_t k_size, size_t n_size, int8_t* packed_a,
                                 bool interleave) {
  constexpr size_t kGroupWidth = 4 * kTileEdge;
  for (size_t m = 0; m < m_size && n_size != 0; m += kTileEdge) {
    const size_t rows = TileSize(m_size - m);
    PackA(k_size == 0 ? a : a + m * k_size, rows, k_size, packed_a);
    size_t n = 0;
    if (interleave) {
      for (; n_size - n >= kGroupWidth; n += kGroupWidth) {
        ComputeTiles<true>(packed_a, k_size == 0 ? b : b + n, c + m * n_size + n, rows,
                           kTileEdge, k_size, n_size);
      }
    }
    for (; n < n_size; n += kTileEdge) {
      ComputeTiles<false>(packed_a, k_size == 0 ? b : b + n, c + m * n_size + n, rows,
                          TileSize(n_size - n), k_size, n_size);
    }
  }
}
