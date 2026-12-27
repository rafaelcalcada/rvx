// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

#include "rvx_integration_test_framework.h"

// The simulator supplies 2 MiB of RAM starting at 0x1000.
#define RAM_START 0x00001000U
#define RAM_END 0x00201000U
// The boot ROM holds 512 bytes but its instruction bus region spans 4 KiB.
#define ROM_END 0x00000200U
#define MSIP_ADDR 0x40006000
#define MSIP (*(volatile uint32_t *)MSIP_ADDR)
#define UART_TX_ADDR 0x40000000U
#define GPIO_OUTPUT_ADDR 0x40002008U
#define MSTATUS_MIE (1U << 3)
#define MSTATUS_MPIE (1U << 7)
#define MSTATUS_MPP (3U << 11)

static volatile uint32_t trap_count, trap_cause, trap_pc, trap_value, trap_status, trap_resume;
static uint32_t saved_mtvec, saved_mie, saved_mstatus;

static __attribute__((interrupt("machine"), aligned(4))) void access_fault_handler(void)
{
  RVX_CSR_READ(RVX_CSR_MCAUSE_ADDR, trap_cause);
  RVX_CSR_READ(RVX_CSR_MEPC_ADDR, trap_pc);
  RVX_CSR_READ(RVX_CSR_MTVAL_ADDR, trap_value);
  RVX_CSR_READ(RVX_CSR_MSTATUSL_ADDR, trap_status);
  ++trap_count;
  RVX_CSR_WRITE(RVX_CSR_MEPC_ADDR, trap_resume);
}

static void set_up(RvxTestSuite *suite)
{
  (void)suite;
  RVX_CSR_READ(RVX_CSR_MSTATUSL_ADDR, saved_mstatus);
  RVX_CSR_CLEAR(RVX_CSR_MSTATUSL_ADDR, MSTATUS_MIE);
  RVX_CSR_READ(RVX_CSR_MIE_ADDR, saved_mie);
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, 0U);
  RVX_CSR_READ(RVX_CSR_MTVEC_ADDR, saved_mtvec);
  RVX_CSR_WRITE(RVX_CSR_MTVEC_ADDR, (uintptr_t)access_fault_handler);
}

static void tear_down(RvxTestSuite *suite)
{
  (void)suite;
  RVX_CSR_CLEAR(RVX_CSR_MSTATUSL_ADDR, MSTATUS_MIE);
  RVX_CSR_WRITE(RVX_CSR_MTVEC_ADDR, saved_mtvec);
  RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, saved_mie);
  RVX_CSR_WRITE(RVX_CSR_MSTATUSL_ADDR, saved_mstatus);
}

static void begin_probe(bool interrupts_enabled)
{
  trap_count = 0;
  // Start MPIE opposite to MIE so a failure to copy MIE on entry is observable.
  RVX_CSR_WRITE(RVX_CSR_MSTATUSL_ADDR, interrupts_enabled ? MSTATUS_MIE : MSTATUS_MPIE);
}

static void check_trap(RvxTestSuite *suite, uint32_t cause, uint32_t pc, uint32_t address, bool interrupts_enabled)
{
  uint32_t status;
  RVX_CSR_READ(RVX_CSR_MSTATUSL_ADDR, status);
  RVX_TEST_ASSERT_EQ(suite, trap_count, 1U);
  RVX_TEST_ASSERT_EQ(suite, trap_cause, cause);
  RVX_TEST_ASSERT_EQ(suite, trap_pc, pc);
  RVX_TEST_ASSERT_EQ(suite, trap_value, address);
  RVX_TEST_ASSERT_EQ(suite, trap_status & (MSTATUS_MIE | MSTATUS_MPIE | MSTATUS_MPP),
                     MSTATUS_MPP | (interrupts_enabled ? MSTATUS_MPIE : 0U));
  RVX_TEST_ASSERT_EQ(suite, status & (MSTATUS_MIE | MSTATUS_MPIE | MSTATUS_MPP),
                     MSTATUS_MPIE | (interrupts_enabled ? MSTATUS_MIE : 0U));
}

static void default_trap_vector(RvxTestSuite *suite)
{
  RVX_TEST_ASSERT_EQ(suite, (uintptr_t)RVX_DEFAULT_TRAP_HANDLER & 3U, 0U);
  RVX_TEST_ASSERT_EQ(suite, saved_mtvec, (uintptr_t)RVX_DEFAULT_TRAP_HANDLER);
}

// The first younger instruction writes MSIP; MRET must skip it and set the resume marker.
#define TEST_DATA_FAULT(op, reg, cause, target_addr, enabled)                                                          \
  do                                                                                                                   \
  {                                                                                                                    \
    uint32_t pc, value, before, after, scratch;                                                                         \
    MSIP = 0U;                                                                                                         \
    begin_probe(enabled);                                                                                              \
    asm volatile(".option push\n.option norvc\n"                                                                       \
                 "la %[scratch], 2f\nsw %[scratch], 0(%[resume])\n"                                                      \
                 "la %[pc], 1f\nli %[value], 0xa5a5a5a5\nli %[before], 0\nli %[after], 0\n"                              \
                 "li %[scratch], " MACRO_STRINGIFY(MSIP_ADDR) "\naddi %[before], %[before], 1\n"                        \
                 "1: " op " " reg ", 0(%[address])\n"                                                                  \
                 "sw %[before], 0(%[scratch])\naddi %[after], %[after], 1\n"                                             \
                 "2: addi %[after], %[after], 2\n.option pop\n"                                                         \
                 : [pc] "=&r"(pc), [value] "=&r"(value), [before] "=&r"(before), [after] "=&r"(after),                   \
                   [scratch] "=&r"(scratch)                                                                             \
                 : [address] "r"(target_addr), [resume] "r"(&trap_resume)                                                 \
                 : "memory");                                                                                          \
    check_trap(suite, (cause), pc, (target_addr), (enabled));                                                             \
    RVX_TEST_ASSERT_EQ(suite, value, 0xa5a5a5a5U);                                                                       \
    RVX_TEST_ASSERT_EQ(suite, before, 1U);                                                                               \
    RVX_TEST_ASSERT_EQ(suite, after, 2U);                                                                                \
    RVX_TEST_ASSERT_EQ(suite, MSIP, 0U);                                                                                 \
    MSIP = 0U;                                                                                                          \
  } while (0)

#define TEST_LOAD(op, reg, target_addr, enabled) \
  TEST_DATA_FAULT(op, reg, RVX_CAUSE_LOAD_ACCESS_FAULT, target_addr, enabled)

#define TEST_STORE(op, target_addr, enabled) \
  TEST_DATA_FAULT(op, "%[value]", RVX_CAUSE_STORE_AMO_ACCESS_FAULT, target_addr, enabled)

static void loads(RvxTestSuite *suite)
{
  TEST_LOAD("lb", "%[value]", RAM_END + 1U, true);
  TEST_LOAD("lbu", "%[value]", RAM_END + 3U, true);
  TEST_LOAD("lh", "%[value]", RAM_END + 2U, true);
  TEST_LOAD("lhu", "%[value]", RAM_END + 2U, true);
  TEST_LOAD("lw", "%[value]", RAM_END, true);
  TEST_LOAD("lw", "zero", RAM_END, false);
}

static void stores(RvxTestSuite *suite)
{
  volatile uint32_t *const last = (volatile uint32_t *)(RAM_END - 4U);
  *last = 0x87654321U;
  TEST_STORE("sb", RAM_END + 3U, true);
  TEST_STORE("sh", RAM_END + 2U, true);
  TEST_STORE("sw", RAM_END, true);
  TEST_STORE("sw", MSIP_ADDR + 4U, false);
  // Boot ROM is executable but absent from the data bus. Avoid tohost at address zero.
  TEST_STORE("sw", 4U, true);
  RVX_TEST_ASSERT_EQ(suite, *last, 0x87654321U);
  RVX_TEST_ASSERT_EQ(suite, *(volatile uint32_t *)RAM_START, 0x52565830U);
}

static void valid_boundary(RvxTestSuite *suite)
{
  volatile uint32_t *const first = (volatile uint32_t *)RAM_START;
  volatile uint32_t *const last = (volatile uint32_t *)(RAM_END - 4U);
  trap_count = 0;
  const uint32_t boot_magic = *first;
  *first = 0x87654321U;
  RVX_TEST_ASSERT_EQ(suite, *first, 0x87654321U);
  *first = boot_magic;
  *last = 0x12345678U;
  RVX_TEST_ASSERT_EQ(suite, *last, 0x12345678U);
  RVX_TEST_ASSERT_EQ(suite, *(volatile uint16_t *)(RAM_END - 2U), 0x1234U);
  RVX_TEST_ASSERT_EQ(suite, *(volatile uint8_t *)(RAM_END - 1U), 0x12U);
  *(volatile uint8_t *)(RAM_END - 1U) = 0xabU;
  RVX_TEST_ASSERT_EQ(suite, *last, 0xab345678U);
  *(volatile uint16_t *)(RAM_END - 2U) = 0xcdefU;
  RVX_TEST_ASSERT_EQ(suite, *last, 0xcdef5678U);
  RVX_TEST_ASSERT_EQ(suite, trap_count, 0U);
}

static void peripheral_accesses(RvxTestSuite *suite)
{
  TEST_STORE("sb", UART_TX_ADDR, true);
  TEST_STORE("sb", GPIO_OUTPUT_ADDR, true);
  TEST_STORE("sh", GPIO_OUTPUT_ADDR, true);
  TEST_STORE("sb", GPIO_OUTPUT_ADDR + 1U, true);
  TEST_STORE("sh", GPIO_OUTPUT_ADDR + 2U, true);
  TEST_LOAD("lbu", "%[value]", GPIO_OUTPUT_ADDR + 1U, true);
  TEST_LOAD("lhu", "%[value]", GPIO_OUTPUT_ADDR + 2U, true);
  TEST_STORE("sb", MSIP_ADDR + 1U, true);
  TEST_STORE("sh", MSIP_ADDR + 2U, true);
  TEST_LOAD("lbu", "%[value]", MSIP_ADDR + 1U, true);
}

// Normal returns reach label 1; MRET must skip it and execute label 2.
#define EXECUTE(target_addr, initial_value, probe_addr)                                                                \
  do                                                                                                                   \
  {                                                                                                                    \
    asm volatile(".option push\n.option norvc\n"                                                                      \
                 "la t0, 2f\nsw t0, 0(%[resume])\n"                                                                  \
                 "mv t0, %[initial]\nli t1, 0\nmv t2, %[data_addr]\naddi t0, t0, 1\n"                                    \
                 "li ra, 0\n"                                                                                         \
                 "jalr ra, 0(%[target])\n"                                                                             \
                 "1: addi t1, t1, 1\n"                                                                                \
                 "2: addi t1, t1, 2\nmv %[before], t0\nmv %[after], t1\n"                                             \
                 "la t2, 1b\nsub %[link_delta], ra, t2\n.option pop\n"                                                 \
                 : [before] "=&r"(before), [after] "=&r"(after), [link_delta] "=&r"(link_delta)                          \
                 : [target] "r"(target_addr), [resume] "r"(&trap_resume), [initial] "r"(initial_value),                 \
                   [data_addr] "r"(probe_addr)                                                                         \
                 : "t0", "t1", "t2", "ra", "memory");                                                                 \
  } while (0)

static void instruction_faults(RvxTestSuite *suite)
{
  volatile uint32_t *const end = (volatile uint32_t *)RAM_END;
  uint32_t before, after, link_delta;

  begin_probe(true);
  EXECUTE(RAM_END, 0U, 0U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, RAM_END, RAM_END, true);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);

  begin_probe(true);
  EXECUTE(ROM_END, 0U, 0U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, ROM_END, ROM_END, true);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);

  end[-1] = 0x00128293U; // addi t0, t0, 1
  begin_probe(true);
  EXECUTE(RAM_END - 4U, 0U, 0U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, RAM_END, RAM_END, true);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 2U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);
}

#ifdef __riscv_compressed
static void split_instruction_faults(RvxTestSuite *suite)
{
  volatile uint32_t *const end = (volatile uint32_t *)RAM_END;
  uint32_t before, after, link_delta;

  end[-1] = 0x82930285U; // c.addi t0, 1 followed by the first half of addi t0, t0, 1
  begin_probe(false);
  EXECUTE(RAM_END - 4U, 0U, 0U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, RAM_END - 2U, RAM_END, false);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 2U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);

  begin_probe(true);
  EXECUTE(RAM_END - 2U, 0U, 0U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, RAM_END - 2U, RAM_END, true);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);

  begin_probe(true);
  EXECUTE(RAM_END + 2U, 0U, 0U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, RAM_END + 2U, RAM_END + 2U, true);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);

  end[-2] = 0x82930001U; // c.nop followed by the first half of addi t0, t0, 1
  end[-1] = 0x80820012U; // second half of addi t0, t0, 1 followed by c.jr ra
  begin_probe(true);
  EXECUTE(RAM_END - 8U, 0U, 0U);
  RVX_TEST_ASSERT_EQ(suite, trap_count, 0U);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 2U);
  RVX_TEST_ASSERT_EQ(suite, after, 3U);
}
#endif

static void branch_at_boundary(RvxTestSuite *suite)
{
  volatile uint32_t *const end = (volatile uint32_t *)RAM_END;
  uint32_t before, after, link_delta;

  // Branches resolve before the next fetch, so this checks the boundary
  // without claiming that an invalid speculative request was issued.
  end[-2] = 0x00008067U; // jalr zero, 0(ra)
  end[-1] = 0xfe029ee3U; // bne t0, zero, -4
  begin_probe(true);
  EXECUTE(RAM_END - 4U, 0U, 0U);
  RVX_TEST_ASSERT_EQ(suite, trap_count, 0U);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 3U);

  begin_probe(false);
  EXECUTE(RAM_END - 4U, UINT32_MAX, 0U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, RAM_END, RAM_END, false);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 0U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);
}

static void competing_faults(RvxTestSuite *suite)
{
  volatile uint32_t *const last = (volatile uint32_t *)(RAM_END - 4U);
  volatile uint32_t *const marker = (volatile uint32_t *)(RAM_END - 8U);
  uint32_t before, after, link_delta;

  // The final instruction faults on the data bus while the next fetch faults on the instruction bus.
  *last = 0x0003a283U; // lw t0, 0(t2)
  begin_probe(false);
  EXECUTE(RAM_END - 4U, 0U, RAM_END + 4U);
  check_trap(suite, RVX_CAUSE_LOAD_ACCESS_FAULT, RAM_END - 4U, RAM_END + 4U, false);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);

  *last = 0x0053a023U; // sw t0, 0(t2)
  begin_probe(true);
  EXECUTE(RAM_END - 4U, 0U, RAM_END + 4U);
  check_trap(suite, RVX_CAUSE_STORE_AMO_ACCESS_FAULT, RAM_END - 4U, RAM_END + 4U, true);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);

  // With a valid data address the older store must retire despite the failed fetch.
  *marker = 0U;
  begin_probe(true);
  EXECUTE(RAM_END - 4U, 0U, RAM_END - 8U);
  check_trap(suite, RVX_CAUSE_INSTRUCTION_ACCESS_FAULT, RAM_END, RAM_END, true);
  RVX_TEST_ASSERT_EQ(suite, *marker, 1U);
  RVX_TEST_ASSERT_EQ(suite, link_delta, 0U);
  RVX_TEST_ASSERT_EQ(suite, before, 1U);
  RVX_TEST_ASSERT_EQ(suite, after, 2U);
}

static const RvxTestCase test_cases[] = {
    {"Default trap handler is aligned and installed in mtvec.", default_trap_vector},
    {"Invalid loads preserve the destination, including x0.", loads},
    {"Invalid stores do not modify RAM or adjacent peripherals.", stores},
    {"Valid accesses at the RAM boundary succeed.", valid_boundary},
    {"Unsupported peripheral accesses complete with an access fault.", peripheral_accesses},
    {"Instruction faults after a jump and at the executable boundary.", instruction_faults},
#ifdef __riscv_compressed
    {"Split 32-bit instructions distinguish the faulting half from the instruction PC.", split_instruction_faults},
#endif
    {"Taken branch avoids the invalid fall-through fetch.", branch_at_boundary},
    {"Older data faults take precedence over an invalid younger fetch.", competing_faults},
};

const RvxTestSuiteDescriptor rvx_integration_access_fault_test_suite = {
    .name = "Access Fault",
    .test_cases = test_cases,
    .test_case_count = RVX_ARRAY_SIZE(test_cases),
    .set_up = set_up,
    .tear_down = tear_down,
};
