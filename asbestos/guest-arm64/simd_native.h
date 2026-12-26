// Vector and floating point instructions that an arm64 host does itself (gadgets-aarch64/native.S).
#ifndef ASBESTOS_SIMD_NATIVE_H
#define ASBESTOS_SIMD_NATIVE_H

#include <stdbool.h>
#include <stdint.h>

struct simd_native {
    const uint32_t *at;   // the instruction in the list, with v0, v1 and v2
    uint32_t rm_mask;     // which bits are the number of Rm; 0: it has none. For an element of a halfword only four are.
};

// False: it is not in the list, and has a gadget of its own or is no instruction.
bool simd_native_find(uint32_t insn, struct simd_native *found);

#endif
