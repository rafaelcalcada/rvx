// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

#include "rvx.h"
#include "rvx_integration_test_framework.h"

#define RVX_MSIP_REGISTER (*(volatile uint32_t *)0x40006000U)
#define RVX_MSIP_UPPER_BYTE (*(volatile uint8_t *)0x40006001U)
#define RVX_SOFTWARE_IRQ_MASK (1U << 3)
#define RVX_TIMER_IRQ_MASK (1U << 7)
#define RVX_EXTERNAL_IRQ_MASK (1U << 11)

static uint32_t saved_mtvec;
static volatile uint32_t irq_causes[3];
static volatile unsigned int irq_count;
static volatile bool leave_pending_on_first_trap;

static uint32_t read_pending_irqs(void)
{
  uint32_t pending;
  RVX_CSR_READ(RVX_CSR_MIP_ADDR, pending);
  return pending;
}

static __attribute__((interrupt("machine"), aligned(4))) void software_irq_test_trap_handler(void)
{
  uint32_t cause;
  RVX_CSR_READ(RVX_CSR_MCAUSE_ADDR, cause);
  const unsigned int index = irq_count++;

  if (index < RVX_ARRAY_SIZE(irq_causes))
    irq_causes[index] = cause;
  else
    RVX_CSR_WRITE(RVX_CSR_MIE_ADDR, 0U);

  if (cause == RVX_CAUSE_EXTERNAL_IRQ_M)
  {
    const uint8_t source_id = rvx_plic_claim_source(RVX_PLIC0);
    if (source_id == RVX_PLIC0_SOURCE_UART0 && rvx_uart_rx_ready(RVX_UART0))
      (void)rvx_uart_read(RVX_UART0);
    rvx_plic_complete_source(RVX_PLIC0, source_id);
  }
  else if (cause == RVX_CAUSE_SOFTWARE_IRQ_M && !(index == 0 && leave_pending_on_first_trap))
    RVX_MSIP_REGISTER = 0U;
  else if (cause == RVX_CAUSE_TIMER_IRQ_M)
    rvx_timer_set_compare(RVX_TIMER0, UINT64_MAX);
}

static void software_irq_test_suite_set_up(RvxTestSuite *suite)
{
  (void)suite;
  rvx_interrupt_disable_m();
  RVX_CSR_READ(RVX_CSR_MTVEC_ADDR, saved_mtvec);
  RVX_CSR_WRITE(RVX_CSR_MTVEC_ADDR, (uintptr_t)software_irq_test_trap_handler);
}

static void software_irq_test_suite_tear_down(RvxTestSuite *suite)
{
  (void)suite;
  RVX_CSR_WRITE(RVX_CSR_MTVEC_ADDR, saved_mtvec);
}

static void software_irq_test_register(RvxTestSuite *suite)
{
  RVX_TEST_ASSERT_EQ(suite, RVX_MSIP_REGISTER, 0U);
  RVX_TEST_ASSERT_EQ(suite, read_pending_irqs() & RVX_SOFTWARE_IRQ_MASK, 0U);

  RVX_MSIP_REGISTER = UINT32_MAX;
  RVX_TEST_ASSERT_EQ(suite, RVX_MSIP_REGISTER, 1U);
  RVX_MSIP_UPPER_BYTE = 0U;
  RVX_CSR_CLEAR(RVX_CSR_MIP_ADDR, RVX_SOFTWARE_IRQ_MASK);
  RVX_TEST_ASSERT_EQ(suite, RVX_MSIP_REGISTER, 1U);
  RVX_TEST_ASSERT_EQ(suite, read_pending_irqs() & RVX_SOFTWARE_IRQ_MASK, RVX_SOFTWARE_IRQ_MASK);

  RVX_MSIP_REGISTER = 0U;
  RVX_TEST_ASSERT_EQ(suite, RVX_MSIP_REGISTER, 0U);
  RVX_TEST_ASSERT_EQ(suite, read_pending_irqs() & RVX_SOFTWARE_IRQ_MASK, 0U);
}

static void software_irq_test_masking_and_retrigger(RvxTestSuite *suite)
{
  irq_count = 0;
  leave_pending_on_first_trap = true;
  RVX_MSIP_REGISTER = 1U;

  RVX_CSR_SET(RVX_CSR_MSTATUSL_ADDR, RVX_CSR_MSTATUSL_MIE_BITMASK);
  const uint32_t pending_with_msie_clear = read_pending_irqs();
  const unsigned int count_with_msie_clear = irq_count;
  RVX_CSR_CLEAR(RVX_CSR_MSTATUSL_ADDR, RVX_CSR_MSTATUSL_MIE_BITMASK);

  RVX_CSR_SET(RVX_CSR_MIE_ADDR, RVX_SOFTWARE_IRQ_MASK);
  const uint32_t pending_with_mie_clear = read_pending_irqs();
  const unsigned int count_with_mie_clear = irq_count;

  RVX_CSR_SET(RVX_CSR_MSTATUSL_ADDR, RVX_CSR_MSTATUSL_MIE_BITMASK);
  const uint32_t pending_after_delivery = read_pending_irqs();
  rvx_interrupt_disable_m();
  RVX_MSIP_REGISTER = 0U;

  RVX_TEST_ASSERT_EQ(suite, count_with_msie_clear, 0U);
  RVX_TEST_ASSERT_EQ(suite, count_with_mie_clear, 0U);
  RVX_TEST_ASSERT_EQ(suite, pending_with_msie_clear & RVX_SOFTWARE_IRQ_MASK, RVX_SOFTWARE_IRQ_MASK);
  RVX_TEST_ASSERT_EQ(suite, pending_with_mie_clear & RVX_SOFTWARE_IRQ_MASK, RVX_SOFTWARE_IRQ_MASK);
  RVX_TEST_ASSERT_EQ(suite, irq_count, 2U);
  RVX_TEST_ASSERT_EQ(suite, irq_causes[0], 0x80000003U);
  RVX_TEST_ASSERT_EQ(suite, irq_causes[1], 0x80000003U);
  RVX_TEST_ASSERT_EQ(suite, pending_after_delivery & RVX_SOFTWARE_IRQ_MASK, 0U);
}

static void software_irq_test_priority(RvxTestSuite *suite)
{
  const uint32_t all_irq_masks = RVX_EXTERNAL_IRQ_MASK | RVX_SOFTWARE_IRQ_MASK | RVX_TIMER_IRQ_MASK;
  irq_count = 0;
  leave_pending_on_first_trap = false;

  // The simulator loops the test runner's UART output back to RX.
  rvx_timer_set_compare(RVX_TIMER0, 0U);
  RVX_MSIP_REGISTER = 1U;
  RVX_TEST_ASSERT_EQ(suite, read_pending_irqs() & all_irq_masks, all_irq_masks);

  rvx_interrupt_enable_m();
  const uint32_t pending_after_delivery = read_pending_irqs();
  rvx_interrupt_disable_m();
  RVX_MSIP_REGISTER = 0U;
  rvx_timer_set_compare(RVX_TIMER0, UINT64_MAX);

  RVX_TEST_ASSERT_EQ(suite, irq_count, 3U);
  RVX_TEST_ASSERT_EQ(suite, irq_causes[0], RVX_CAUSE_EXTERNAL_IRQ_M);
  RVX_TEST_ASSERT_EQ(suite, irq_causes[1], RVX_CAUSE_SOFTWARE_IRQ_M);
  RVX_TEST_ASSERT_EQ(suite, irq_causes[2], RVX_CAUSE_TIMER_IRQ_M);
  RVX_TEST_ASSERT_EQ(suite, pending_after_delivery & all_irq_masks, 0U);
}

static const RvxTestCase software_irq_test_cases[] = {
    {"MSIP resets to zero and only bit 0 is writable through MMIO.", software_irq_test_register},
    {"Masked software interrupts stay pending and retrigger until cleared.", software_irq_test_masking_and_retrigger},
    {"External, software, and timer interrupts are serviced in priority order.", software_irq_test_priority},
};

const RvxTestSuiteDescriptor rvx_integration_software_irq_test_suite = {
    .name = "RVX SDK - Machine software interrupt tests",
    .test_cases = software_irq_test_cases,
    .test_case_count = RVX_ARRAY_SIZE(software_irq_test_cases),
    .set_up = software_irq_test_suite_set_up,
    .tear_down = software_irq_test_suite_tear_down,
};
