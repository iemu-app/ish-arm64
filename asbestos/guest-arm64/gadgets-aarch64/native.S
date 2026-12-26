/*
 * Vector and floating point instructions that the host does itself.
 *
 * The guest's instructions are the host's: with the operands in registers, the instruction can be executed as it is. Here is
 * one of each kind that has no gadget of its own, always with v0 as Rd, v1 as Rn and v2 as Rm, and followed by a branch.
 * simd_native_find (gen.c) looks for the guest's instruction in this list; the JIT emits what is in it.
 *
 * Only for what reads Vd, Vn and Vm at most and writes nothing but Vd. Like the other gadgets it runs under the host's FPCR
 * and leaves the guest's FPSR alone.
 *
 * Code stream: [address in the list][rd | rn<<8 | rm<<16]
 */

#include "gadgets.h"

.text

.gadget simd_native
    ldp x9, x8, [_pc], #16
    and x10, x8, #0x1f      // rd
    ubfx x11, x8, #8, #5    // rn
    ubfx x12, x8, #16, #5   // rm
    add x13, _cpu, #CPU_fp
    add x14, x13, x10, lsl #4
    ldr q0, [x14]
    ldr q1, [x13, x11, lsl #4]
    ldr q2, [x13, x12, lsl #4]
    br x9
simd_native_done:
    str q0, [x14]
    gret

.macro native insn:vararg
    \insn
    b simd_native_done
.endm

// The same with each amount of a shift.
.macro native_1_to_7 insn:vararg
.irp n, 1,2,3,4,5,6,7
    native \insn #\n
.endr
.endm
.macro native_9_to_15 insn:vararg
.irp n, 9,10,11,12,13,14,15
    native \insn #\n
.endr
.endm
.macro native_17_to_31 insn:vararg
.irp n, 17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
    native \insn #\n
.endr
.endm
.macro native_33_to_63 insn:vararg
.irp n, 33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63
    native \insn #\n
.endr
.endm
// To the left: 0 to one less than the size of an element.
.macro left_8 insn:vararg
    native \insn #0
    native_1_to_7 \insn
.endm
.macro left_16 insn:vararg
    left_8 \insn
    native \insn #8
    native_9_to_15 \insn
.endm
.macro left_32 insn:vararg
    left_16 \insn
    native \insn #16
    native_17_to_31 \insn
.endm
.macro left_64 insn:vararg
    left_32 \insn
    native \insn #32
    native_33_to_63 \insn
.endm
// To the right, and for fractions: 1 to the size of an element.
.macro right_8 insn:vararg
    native_1_to_7 \insn
    native \insn #8
.endm
.macro right_16 insn:vararg
    right_8 \insn
    native_9_to_15 \insn
    native \insn #16
.endm
.macro right_32 insn:vararg
    right_16 \insn
    native_17_to_31 \insn
    native \insn #32
.endm
.macro right_64 insn:vararg
    right_32 \insn
    native_33_to_63 \insn
    native \insn #64
.endm

    .align 4
    .global NAME(simd_native_list)
NAME(simd_native_list):

// Saturating shifts to the left by an immediate.
.irp op, sqshl, uqshl, sqshlu
    left_8 \op v0.8b, v1.8b,
    left_8 \op v0.16b, v1.16b,
    left_8 \op b0, b1,
    left_16 \op v0.4h, v1.4h,
    left_16 \op v0.8h, v1.8h,
    left_16 \op h0, h1,
    left_32 \op v0.2s, v1.2s,
    left_32 \op v0.4s, v1.4s,
    left_32 \op s0, s1,
    left_64 \op v0.2d, v1.2d,
    left_64 \op d0, d1,
.endr

// Shifts to the right by an immediate, of one element.
.irp op, sqshrn, uqshrn, sqrshrn, uqrshrn, sqshrun, sqrshrun
    right_8 \op b0, h1,
    right_16 \op h0, s1,
    right_32 \op s0, d1,
.endr
.irp op, sshr, ushr, ssra, usra, srshr, urshr, srsra, ursra, sri
    right_64 \op d0, d1,
.endr
    left_64 shl d0, d1,
    left_64 sli d0, d1,
// And of whole vectors.
.irp op, shl, sli
    left_8 \op v0.8b, v1.8b,
    left_8 \op v0.16b, v1.16b,
    left_16 \op v0.4h, v1.4h,
    left_16 \op v0.8h, v1.8h,
    left_32 \op v0.2s, v1.2s,
    left_32 \op v0.4s, v1.4s,
    left_64 \op v0.2d, v1.2d,
.endr
.irp op, sshr, ushr, ssra, usra, sri
    right_8 \op v0.8b, v1.8b,
    right_8 \op v0.16b, v1.16b,
    right_16 \op v0.4h, v1.4h,
    right_16 \op v0.8h, v1.8h,
    right_32 \op v0.2s, v1.2s,
    right_32 \op v0.4s, v1.4s,
    right_64 \op v0.2d, v1.2d,
.endr

// Numbers with a fixed number of bits behind the point.
.irp op, scvtf, ucvtf, fcvtzs, fcvtzu
    right_32 \op v0.2s, v1.2s,
    right_32 \op v0.4s, v1.4s,
    right_32 \op s0, s1,
    right_64 \op v0.2d, v1.2d,
    right_64 \op d0, d1,
.endr

// Two or three operands, one element of each.
.irp op, sqadd, uqadd, sqsub, uqsub, sqshl, uqshl, sqrshl, uqrshl
    native \op b0, b1, b2
    native \op h0, h1, h2
    native \op s0, s1, s2
    native \op d0, d1, d2
.endr
.irp op, srshl, urshl, cmtst
    native \op d0, d1, d2
.endr
.irp op, sqdmulh, sqrdmulh
    native \op h0, h1, h2
    native \op s0, s1, s2
.endr
.irp op, sqdmull, sqdmlal, sqdmlsl
    native \op s0, h1, h2
    native \op d0, s1, s2
.endr
.irp op, sqabs, sqneg, suqadd, usqadd
    native \op b0, b1
    native \op h0, h1
    native \op s0, s1
    native \op d0, d1
.endr
.irp op, sqxtn, uqxtn, sqxtun
    native \op b0, h1
    native \op h0, s1
    native \op s0, d1
.endr
.irp op, facge, facgt, fcmeq, fcmge, fcmgt, fmulx, frecps, frsqrts
    native \op s0, s1, s2
    native \op d0, d1, d2
.endr
.irp op, fcvtas, fcvtau, fcvtms, fcvtmu, fcvtns, fcvtnu, fcvtps, fcvtpu, frecpe, frecpx, frsqrte
    native \op s0, s1
    native \op d0, d1
.endr
    native fcvtxn s0, d1
// To and from half precision.
    native fcvt h0, s1
    native fcvt h0, d1
    native fcvt s0, h1
    native fcvt d0, h1

// Vectors.
.irp op, fmaxnmp, fminnmp
    native \op v0.2s, v1.2s, v2.2s
    native \op v0.4s, v1.4s, v2.4s
    native \op v0.2d, v1.2d, v2.2d
.endr
    native pmull v0.8h, v1.8b, v2.8b
    native pmull2 v0.8h, v1.16b, v2.16b
.irp op, urecpe, ursqrte
    native \op v0.2s, v1.2s
    native \op v0.4s, v1.4s
.endr

// With one element of Vm.
.irp op, sqdmull, sqdmlal, sqdmlsl
.irp i, 0,1,2,3,4,5,6,7
    native \op s0, h1, v2.h[\i]
.endr
.irp i, 0,1,2,3
    native \op d0, s1, v2.s[\i]
.endr
.endr
.irp op, sqdmulh, sqrdmulh
.irp i, 0,1,2,3,4,5,6,7
    native \op h0, h1, v2.h[\i]
.endr
.irp i, 0,1,2,3
    native \op s0, s1, v2.s[\i]
.endr
.endr
.irp i, 0,1,2,3
    native fmulx s0, s1, v2.s[\i]
    native fmulx v0.2s, v1.2s, v2.s[\i]
    native fmulx v0.4s, v1.4s, v2.s[\i]
.endr
.irp i, 0,1
    native fmulx d0, d1, v2.d[\i]
    native fmulx v0.2d, v1.2d, v2.d[\i]
.endr

    .global NAME(simd_native_end)
NAME(simd_native_end):
