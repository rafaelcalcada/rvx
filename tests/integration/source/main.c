// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

#include "rvx.h"
#include "rvx_integration_test_framework.h"

extern const RvxTestSuiteDescriptor rvx_integration_uart_test_suite;
extern const RvxTestSuiteDescriptor rvx_integration_gpio_test_suite;
extern const RvxTestSuiteDescriptor rvx_integration_i2c_test_suite;
extern const RvxTestSuiteDescriptor rvx_integration_spi_test_suite;
extern const RvxTestSuiteDescriptor rvx_integration_timer_test_suite;
extern const RvxTestSuiteDescriptor rvx_integration_software_irq_test_suite;
extern const RvxTestSuiteDescriptor rvx_integration_access_fault_test_suite;
extern const RvxTestSuiteDescriptor rvx_integration_trap_priority_test_suite;

static const RvxTestSuiteDescriptor *const rvx_integration_test_suites[] = {
    &rvx_integration_uart_test_suite,
    &rvx_integration_gpio_test_suite,
    &rvx_integration_i2c_test_suite,
    &rvx_integration_spi_test_suite,
    &rvx_integration_timer_test_suite,
    &rvx_integration_software_irq_test_suite,
    &rvx_integration_access_fault_test_suite,
    &rvx_integration_trap_priority_test_suite,
};

static const size_t rvx_integration_test_suite_count = RVX_ARRAY_SIZE(rvx_integration_test_suites);

const RvxSetup rvx_setup = {.clock_frequency = 50000000U, .trap_handler = RVX_DEFAULT_TRAP_HANDLER};

extern void rvx_timer0_interrupt_handler(void);
extern void rvx_uart0_interrupt_handler(void);

// Interrupt handler for the integration tests.
// Dispatches to the appropriate peripheral-specific handler based on the cause code.
void rvx_interrupt_handler(uint32_t interrupt_cause)
{
  if (interrupt_cause == RVX_CAUSE_EXTERNAL_IRQ_M)
  {
    const uint8_t source_id = rvx_plic_claim_source(RVX_PLIC0);
    if (source_id == RVX_PLIC0_SOURCE_UART0)
      rvx_uart0_interrupt_handler();
    rvx_plic_complete_source(RVX_PLIC0, source_id);
  }
  else if (interrupt_cause == RVX_CAUSE_TIMER_IRQ_M)
    rvx_timer0_interrupt_handler();
}

int main(void)
{
  rvx_init(&rvx_setup);

  rvx_plic_enable_source(RVX_PLIC0, RVX_PLIC0_SOURCE_UART0);
  rvx_plic_set_priority(RVX_PLIC0, RVX_PLIC0_SOURCE_UART0, RVX_PLIC_MAX_PRIORITY);

  const bool all_tests_passed = rvx_test_run_suites(rvx_integration_test_suites, rvx_integration_test_suite_count);

  if (all_tests_passed)
    rvx_uart_print(RVX_UART0, "\nPassed all RVX integration tests.\n\n");
  else
    rvx_uart_print(RVX_UART0, "\nERROR: Some RVX integration tests failed. Check the test output for details.\n\n");

  // The simulator follows the riscv-tests tohost convention: 1 means pass, (code << 1) | 1 with code != 0 means fail.
  volatile uint32_t *const simulator_status = (volatile uint32_t *)0x00000000;
  *simulator_status = all_tests_passed ? 1U : ((1U << 1) | 1U);

  return all_tests_passed ? 0 : 1;
}