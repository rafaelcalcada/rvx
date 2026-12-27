// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

#include "rvx_integration_test_framework.h"

// The simulator maps 2 MiB of RAM starting at 0x1000.
#define INVALID_ADDRESS 0x00201000U
#define MSIP (*(volatile uint32_t *)0x40006000U)
#define SOFTWARE_IRQ_MASK (1U << 3)
#define GLOBAL_IRQ_MASK (1U << 3)
#define INTERRUPT_BIT (1U << 31)

static uint32_t saved_mtvec, saved_mie, saved_mstatus;
static volatile uint32_t trap_count, trap_resume;
static volatile uint32_t trap_causes[3], trap_pcs[3], trap_values[3], trap_pending[3];

static __attribute__((interrupt("machine"), aligned(4))) void trap_priority_handler(void)
{
  uint32_t cause, pc, value, pending;
  RVX_CSR_READ(RVX_CSR_MCAUSE_ADDR, cause);
  RVX_CSR_READ(RVX_CSR_MEPC_ADDR, pc);
  RVX_CSR_READ(RVX_CSR_MTVAL_ADDR, value);
  RVX_CSR_READ(RVX_CSR_MIP_ADDR, pending);
  const uint32_t index = trap_count++;

  if (index < RVX_ARRAY_SIZE(trap_causes))
  {
    trap_causes[index] = cause;
    trap_pcs[index] = pc;
    trap_values[index] = value;
    trap_pending[index] = pending;
  }
  else
    RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, 0U);

  if (cause & INTERRUPT_BIT)
    MSIP = 0U;
  else
    RVX_CSR_WRITE(RVX_CSR_MEPC_ADDR, trap_resume);
}

static void set_up(RvxTestSuite *suite)
{
  (void)suite;
  RVX_CSR_READ(RVX_CSR_MSTATUSL_ADDR, saved_mstatus);
  RVX_CSR_CLEAR(RVX_CSR_MSTATUSL_ADDR, GLOBAL_IRQ_MASK);
  RVX_CSR_READ(RVX_CSR_MIE_ADDR, saved_mie);
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, 0U);
  RVX_CSR_READ(RVX_CSR_MTVEC_ADDR, saved_mtvec);
  RVX_CSR_WRITE(RVX_CSR_MTVEC_ADDR, (uintptr_t)trap_priority_handler);
}

static void tear_down(RvxTestSuite *suite)
{
  (void)suite;
  RVX_CSR_CLEAR(RVX_CSR_MSTATUSL_ADDR, GLOBAL_IRQ_MASK);
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, 0U);
  MSIP = 0U;
  RVX_CSR_WRITE(RVX_CSR_MTVEC_ADDR, saved_mtvec);
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, saved_mie);
  RVX_CSR_WRITE(RVX_CSR_MSTATUSL_ADDR, saved_mstatus);
}

static void check_pair(RvxTestSuite *suite, uint32_t older_pc, uint32_t younger_pc, uint32_t value, uint32_t after,
                       uint32_t expected_cause, bool expect_older, uint32_t expected_mtval)
{
  RVX_TEST_ASSERT_EQ(suite, trap_count, 1U);
  RVX_TEST_ASSERT_EQ(suite, trap_causes[0], expected_cause);
  RVX_TEST_ASSERT_EQ(suite, trap_pcs[0], expect_older ? older_pc : younger_pc);
  RVX_TEST_ASSERT_EQ(suite, trap_values[0], expected_mtval);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);
  if (expect_older)
    RVX_TEST_ASSERT_EQ(suite, value, 0x12345678U);
}

// Keep the two instructions adjacent, including in compressed builds.
#define PROBE_PAIR(older, younger, target_addr, expected_cause, expect_older, expected_value)                          \
  do                                                                                                                   \
  {                                                                                                                    \
    uint32_t older_pc, younger_pc, value, after, scratch;                                                              \
    trap_count = 0;                                                                                                    \
    asm volatile(".option push\n.option norvc\n"                                                                       \
                 "la %[scratch], 3f\nsw %[scratch], 0(%[resume])\n"                                                    \
                 "la %[old_pc], 1f\nla %[young_pc], 2f\n"                                                              \
                 "li %[value], 0x12345678\nli %[after], 0\n"                                                           \
                 "1: " older "\n"                                                                                      \
                 "2: " younger "\n"                                                                                    \
                 "addi %[after], %[after], 1\n"                                                                        \
                 "3: addi %[after], %[after], 2\n.option pop\n"                                                        \
                 : [old_pc] "=&r"(older_pc), [young_pc] "=&r"(younger_pc), [value] "=&r"(value), [after] "=&r"(after), \
                   [scratch] "=&r"(scratch)                                                                            \
                 : [address] "r"(target_addr), [resume] "r"(&trap_resume)                                              \
                 : "memory");                                                                                          \
    check_pair(suite, older_pc, younger_pc, value, after, expected_cause, expect_older, expected_value);               \
  } while (0)

#define CHECK_YOUNGER_EXCEPTION(instruction, cause, value)                                                             \
  do                                                                                                                   \
  {                                                                                                                    \
    PROBE_PAIR("lw %[value], 0(%[address])", instruction, INVALID_ADDRESS, RVX_CAUSE_LOAD_ACCESS_FAULT, true,          \
               INVALID_ADDRESS);                                                                                       \
    PROBE_PAIR("sw %[value], 0(%[address])", instruction, INVALID_ADDRESS, RVX_CAUSE_STORE_AMO_ACCESS_FAULT, true,     \
               INVALID_ADDRESS);                                                                                       \
    PROBE_PAIR("lw %[value], 0(%[address])", instruction, (uintptr_t) & valid_word, cause, false, value);              \
  } while (0)

static void older_data_faults(RvxTestSuite *suite)
{
  uint32_t valid_word = 0xabcdef01U;
  CHECK_YOUNGER_EXCEPTION(".word 0", RVX_CAUSE_ILLEGAL_INSTRUCTION, 0U);
  CHECK_YOUNGER_EXCEPTION("ecall", RVX_CAUSE_ENVIRONMENT_CALL_FROM_M_MODE, 0U);
  CHECK_YOUNGER_EXCEPTION("ebreak", RVX_CAUSE_BREAKPOINT, younger_pc);
  CHECK_YOUNGER_EXCEPTION("lw zero, 1(%[address])", RVX_CAUSE_LOAD_ADDRESS_MISALIGNED, (uintptr_t)&valid_word + 1U);
  CHECK_YOUNGER_EXCEPTION("sw zero, 1(%[address])", RVX_CAUSE_STORE_AMO_ADDRESS_MISALIGNED,
                          (uintptr_t)&valid_word + 1U);
#ifndef __riscv_compressed
  CHECK_YOUNGER_EXCEPTION("jalr zero, 2(%[address])", RVX_CAUSE_INSTRUCTION_ADDRESS_MISALIGNED,
                          (uintptr_t)&valid_word + 2U);
#endif
}

static void older_exceptions(RvxTestSuite *suite)
{
  PROBE_PAIR(".word 0", "lw zero, 0(%[address])", INVALID_ADDRESS, RVX_CAUSE_ILLEGAL_INSTRUCTION, true, 0U);
  PROBE_PAIR("ecall", "sw zero, 0(%[address])", INVALID_ADDRESS, RVX_CAUSE_ENVIRONMENT_CALL_FROM_M_MODE, true, 0U);
  PROBE_PAIR("ebreak", "lw zero, 0(%[address])", INVALID_ADDRESS, RVX_CAUSE_BREAKPOINT, true, older_pc);
}

static void misaligned_accesses(RvxTestSuite *suite)
{
  uint32_t valid_word = 0xabcdef01U;
  // RISC-V permits either relative priority for misalignment versus access faults;
  // RVX checks alignment before issuing the data-bus request.
  PROBE_PAIR("lw %[value], 0(%[address])", "addi zero, zero, 0", INVALID_ADDRESS + 1U,
             RVX_CAUSE_LOAD_ADDRESS_MISALIGNED, true, INVALID_ADDRESS + 1U);
  PROBE_PAIR("sw %[value], 0(%[address])", "addi zero, zero, 0", INVALID_ADDRESS + 1U,
             RVX_CAUSE_STORE_AMO_ADDRESS_MISALIGNED, true, INVALID_ADDRESS + 1U);
  PROBE_PAIR("lw %[value], 0(%[address])", "addi zero, zero, 0", (uintptr_t)&valid_word + 1U,
             RVX_CAUSE_LOAD_ADDRESS_MISALIGNED, true, (uintptr_t)&valid_word + 1U);
  PROBE_PAIR("sw %[value], 0(%[address])", "addi zero, zero, 0", (uintptr_t)&valid_word + 1U,
             RVX_CAUSE_STORE_AMO_ADDRESS_MISALIGNED, true, (uintptr_t)&valid_word + 1U);
  RVX_TEST_ASSERT_EQ(suite, valid_word, 0xabcdef01U);
#ifndef __riscv_compressed
  PROBE_PAIR("jalr zero, 2(%[address])", "addi zero, zero, 0", INVALID_ADDRESS,
             RVX_CAUSE_INSTRUCTION_ADDRESS_MISALIGNED, true, INVALID_ADDRESS + 2U);
#endif
}

#ifdef __riscv_compressed
static void split_fetch_over_decode(RvxTestSuite *suite)
{
  volatile uint32_t *const last_word = (volatile uint32_t *)(INVALID_ADDRESS - 4U);
  *last_word = 0x00730001U;
  uint32_t scratch, after;
  trap_count = 0;

  // The mapped halfword could begin ECALL if the missing halfword were zero.
  asm volatile(".option push\n.option norvc\n"
               "la %[scratch], 2f\nsw %[scratch], 0(%[resume])\n"
               "li %[after], 0\n"
               "jalr ra, 0(%[target])\n"
               "addi %[after], %[after], 1\n"
               "2: addi %[after], %[after], 2\n.option pop\n"
               : [scratch] "=&r"(scratch), [after] "=&r"(after)
               : [resume] "r"(&trap_resume), [target] "r"(INVALID_ADDRESS - 2U)
               : "ra", "memory");

  RVX_TEST_ASSERT_EQ(suite, trap_count, 1U);
  RVX_TEST_ASSERT_EQ(suite, trap_causes[0], RVX_CAUSE_INSTRUCTION_ACCESS_FAULT);
  RVX_TEST_ASSERT_EQ(suite, trap_pcs[0], INVALID_ADDRESS - 2U);
  RVX_TEST_ASSERT_EQ(suite, trap_values[0], INVALID_ADDRESS);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);
}
#endif

static void exception_and_pending_interrupt(RvxTestSuite *suite)
{
  uint32_t exception_pc, scratch, after;
  uint32_t pending;
  trap_count = 0;
  MSIP = 1U;
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, SOFTWARE_IRQ_MASK);
  RVX_CSR_READ(RVX_CSR_MIP_ADDR, pending);
  RVX_TEST_ASSERT_EQ(suite, pending & SOFTWARE_IRQ_MASK, SOFTWARE_IRQ_MASK);

  // An interrupt may be taken before the ECALL or after it; both must be delivered.
  asm volatile(".option push\n.option norvc\n"
               "la %[scratch], 2f\nsw %[scratch], 0(%[resume])\n"
               "la %[pc], 1f\nli %[after], 0\n"
               "csrsi mstatus, 8\n"
               "1: ecall\n"
               "addi %[after], %[after], 1\n"
               "2: addi %[after], %[after], 2\n.option pop\n"
               : [pc] "=&r"(exception_pc), [scratch] "=&r"(scratch), [after] "=&r"(after)
               : [resume] "r"(&trap_resume)
               : "memory");

  for (unsigned int i = 0; i < 1000U && trap_count < 2U; ++i)
    asm volatile("nop");
  RVX_CSR_CLEAR(RVX_CSR_MSTATUSL_ADDR, GLOBAL_IRQ_MASK);
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, 0U);
  MSIP = 0U;

  RVX_TEST_ASSERT_EQ(suite, trap_count, 2U);
  RVX_TEST_ASSERT(
      suite,
      (trap_causes[0] == RVX_CAUSE_SOFTWARE_IRQ_M && trap_causes[1] == RVX_CAUSE_ENVIRONMENT_CALL_FROM_M_MODE) ||
          (trap_causes[1] == RVX_CAUSE_SOFTWARE_IRQ_M && trap_causes[0] == RVX_CAUSE_ENVIRONMENT_CALL_FROM_M_MODE));
  const unsigned int exception_index = trap_causes[0] == RVX_CAUSE_ENVIRONMENT_CALL_FROM_M_MODE ? 0U : 1U;
  RVX_TEST_ASSERT_EQ(suite, trap_pcs[exception_index], exception_pc);
  if (exception_index == 0U)
    RVX_TEST_ASSERT_EQ(suite, trap_pending[0] & SOFTWARE_IRQ_MASK, SOFTWARE_IRQ_MASK);
  else
    RVX_TEST_ASSERT_EQ(suite, trap_pcs[0], exception_pc);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);
}

static void exception_with_masked_interrupt(RvxTestSuite *suite)
{
  uint32_t exception_pc, scratch, after;
  trap_count = 0;
  MSIP = 1U;
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, SOFTWARE_IRQ_MASK);

  asm volatile(".option push\n.option norvc\n"
               "la %[scratch], 2f\nsw %[scratch], 0(%[resume])\n"
               "la %[pc], 1f\nli %[after], 0\n"
               "1: ecall\n"
               "addi %[after], %[after], 1\n"
               "2: addi %[after], %[after], 2\n.option pop\n"
               : [pc] "=&r"(exception_pc), [scratch] "=&r"(scratch), [after] "=&r"(after)
               : [resume] "r"(&trap_resume)
               : "memory");

  const uint32_t count_before_enable = trap_count;
  uint32_t pending_before_enable;
  RVX_CSR_READ(RVX_CSR_MIP_ADDR, pending_before_enable);
  RVX_CSR_SET(RVX_CSR_MSTATUSL_ADDR, GLOBAL_IRQ_MASK);
  for (unsigned int i = 0; i < 1000U && trap_count < 2U; ++i)
    asm volatile("nop");
  RVX_CSR_CLEAR(RVX_CSR_MSTATUSL_ADDR, GLOBAL_IRQ_MASK);
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, 0U);
  MSIP = 0U;

  RVX_TEST_ASSERT_EQ(suite, count_before_enable, 1U);
  RVX_TEST_ASSERT_EQ(suite, pending_before_enable & SOFTWARE_IRQ_MASK, SOFTWARE_IRQ_MASK);
  RVX_TEST_ASSERT_EQ(suite, trap_count, 2U);
  RVX_TEST_ASSERT_EQ(suite, trap_causes[0], RVX_CAUSE_ENVIRONMENT_CALL_FROM_M_MODE);
  RVX_TEST_ASSERT_EQ(suite, trap_pcs[0], exception_pc);
  RVX_TEST_ASSERT_EQ(suite, trap_pending[0] & SOFTWARE_IRQ_MASK, SOFTWARE_IRQ_MASK);
  RVX_TEST_ASSERT_EQ(suite, trap_causes[1], RVX_CAUSE_SOFTWARE_IRQ_M);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);
}

static const RvxTestCase test_cases[] = {
    {"Older data faults take precedence over younger exceptions.", older_data_faults},
    {"Older exceptions suppress younger data accesses.", older_exceptions},
    {"Misaligned accesses are rejected before bus access.", misaligned_accesses},
#ifdef __riscv_compressed
    {"A split instruction fetch fault takes precedence over decoding.", split_fetch_over_decode},
#endif
    {"A pending interrupt and an exception are both delivered.", exception_and_pending_interrupt},
    {"A masked interrupt remains pending through an exception.", exception_with_masked_interrupt},
};

const RvxTestSuiteDescriptor rvx_integration_trap_priority_test_suite = {
    .name = "Trap Priority",
    .test_cases = test_cases,
    .test_case_count = RVX_ARRAY_SIZE(test_cases),
    .set_up = set_up,
    .tear_down = tear_down,
};
