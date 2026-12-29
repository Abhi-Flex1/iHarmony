// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once
#include <stdint.h>
typedef struct { unsigned recommended,maximum; } RAMRange;
#if defined(__cplusplus)
extern "C" {
#endif
RAMRange machineRAM(uint64_t physical,unsigned cores);
void planGraphics(unsigned memory,unsigned cores);
#if defined(__cplusplus)
}
#endif
