// SPDX-License-Identifier: MIT
// Copyright (c) 2020-2026 RVX Project Contributors

#include "rvx.h"
#include "rvx_integration_test_framework.h"

#define RVX_UART_TIMEOUT_ITERATIONS 100000U

typedef struct
{
  uint32_t baud_register_reset_value;
  uint32_t read_register_reset_value;
  uint32_t status_register_reset_value;
} RvxUartResetValues;

static volatile uint8_t uart_received_byte;
static volatile bool uart_received_byte_flag;
static RvxUartResetValues uart_reset_values;

static void uart_test_suite_set_up(RvxTestSuite *suite);
static void uart_test_initialization(RvxTestSuite *suite);
static void uart_test_clock_divider_configuration(RvxTestSuite *suite);
static void uart_test_baud_rate_configuration(RvxTestSuite *suite);
static void uart_test_baud_register_reset(RvxTestSuite *suite);
static void uart_test_read_register_reset(RvxTestSuite *suite);
static void uart_test_status_register_reset(RvxTestSuite *suite);
static void uart_test_receive_after_test_output(RvxTestSuite *suite);
static void uart_test_busy_wait_transfer(RvxTestSuite *suite);
static void uart_test_interrupt_transfer(RvxTestSuite *suite);
static bool wait_tx_ready(RvxUart *uart);
static bool wait_rx_ready(RvxUart *uart);
static bool wait_for_received_byte(void);
static void transfer_byte_busy_wait(RvxTestSuite *suite, uint8_t tx_byte);
static void transfer_byte_interrupt(RvxTestSuite *suite, uint8_t tx_byte);

/// @brief Interrupt handler for UART0.
void rvx_uart0_interrupt_handler(void)
{
  // The PLIC latches requests, so a request raised while polling may still be pending after the byte was read.
  if (!rvx_uart_rx_ready(RVX_UART0))
    return;
  uart_received_byte = rvx_uart_read(RVX_UART0);
  uart_received_byte_flag = true;
}

static void uart_test_suite_set_up(RvxTestSuite *suite)
{
  (void)suite;
  rvx_plic_enable_source(RVX_PLIC0, RVX_PLIC0_SOURCE_UART0);
  rvx_plic_set_priority(RVX_PLIC0, RVX_PLIC0_SOURCE_UART0, RVX_PLIC_MAX_PRIORITY);

  uart_reset_values.baud_register_reset_value = RVX_UART0->RVX_UART_BAUD_REG;
  uart_reset_values.read_register_reset_value = RVX_UART0->RVX_UART_READ_REG;
  uart_reset_values.status_register_reset_value = RVX_UART0->RVX_UART_STATUS_REG;

  rvx_uart_set_baud_rate(RVX_UART0, 1000000U);
}

static void uart_test_initialization(RvxTestSuite *suite)
{
  RVX_TEST_ASSERT_EQ(suite, RVX_UART0->RVX_UART_BAUD_REG, 50);
}

static void uart_test_clock_divider_configuration(RvxTestSuite *suite)
{
  static const struct
  {
    uint32_t clock_divider;
    uint32_t expected_register;
  } cases[] = {
      {1250U, 1250U},
      {104U, 104U},
      {52U, 52U},
      {50U, 50U},
      {1U, 1U},
      {2U, 2U},
      {3U, 3U},
      {UINT32_MAX, UINT32_MAX},
      {2147483648U, 2147483648U},
      {0U, 123U},
  };

  for (size_t index = 0; index < RVX_ARRAY_SIZE(cases); index++)
  {
    RvxUart uart = {.RVX_UART_BAUD_REG = 123U};
    rvx_uart_set_clock_divider(&uart, cases[index].clock_divider);

    RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_BAUD_REG, cases[index].expected_register);
    RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_WRITE_REG, 0U);
    RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_READ_REG, 0U);
    RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_STATUS_REG, 0U);
  }
}

static void uart_test_baud_rate_configuration(RvxTestSuite *suite)
{
  RvxUart uart = {.RVX_UART_BAUD_REG = 123U};

  rvx_uart_set_baud_rate(&uart, 9600U);
  RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_BAUD_REG, 5208U);

  rvx_uart_set_baud_rate(&uart, 9000000U);
  RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_BAUD_REG, 6U);

  rvx_uart_set_baud_rate(&uart, 0U);
  RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_BAUD_REG, 6U);

  rvx_uart_set_baud_rate(&uart, 50000001U);
  RVX_TEST_ASSERT_EQ(suite, uart.RVX_UART_BAUD_REG, 6U);
}

static void uart_test_baud_register_reset(RvxTestSuite *suite)
{
  RVX_TEST_ASSERT_EQ(suite, uart_reset_values.baud_register_reset_value, 0);
}

static void uart_test_read_register_reset(RvxTestSuite *suite)
{
  RVX_TEST_ASSERT_EQ(suite, uart_reset_values.read_register_reset_value, 0);
}

static void uart_test_status_register_reset(RvxTestSuite *suite)
{
  RVX_TEST_ASSERT_EQ(suite, uart_reset_values.status_register_reset_value, 0);
}

static void uart_test_receive_after_test_output(RvxTestSuite *suite)
{
  RVX_TEST_ASSERT(suite, rvx_uart_rx_ready(RVX_UART0));
  RVX_TEST_ASSERT_EQ(suite, rvx_uart_read(RVX_UART0), '\n');
  RVX_TEST_ASSERT(suite, !rvx_uart_rx_ready(RVX_UART0));
}

static void uart_test_busy_wait_transfer(RvxTestSuite *suite)
{
  transfer_byte_busy_wait(suite, 0xa5);
  transfer_byte_busy_wait(suite, 0x5a);
  transfer_byte_busy_wait(suite, 0xff);
  transfer_byte_busy_wait(suite, 0x00);
  transfer_byte_busy_wait(suite, 0xc3);
  transfer_byte_busy_wait(suite, 0x3c);
  rvx_uart_print(RVX_UART0, "\n  All bytes transferred successfully. ");
}

static void uart_test_interrupt_transfer(RvxTestSuite *suite)
{
  rvx_interrupt_enable_m();
  transfer_byte_interrupt(suite, 0xa5);
  transfer_byte_interrupt(suite, 0x5a);
  transfer_byte_interrupt(suite, 0xff);
  transfer_byte_interrupt(suite, 0x00);
  transfer_byte_interrupt(suite, 0xc3);
  transfer_byte_interrupt(suite, 0x3c);
  rvx_interrupt_disable_m();
  rvx_uart_print(RVX_UART0, "\n  All bytes transferred successfully. ");
}

static bool wait_tx_ready(RvxUart *uart)
{
  for (unsigned int iteration = 0; iteration < RVX_UART_TIMEOUT_ITERATIONS; iteration++)
  {
    if (rvx_uart_tx_ready(uart))
      return true;
  }

  return false;
}

static bool wait_rx_ready(RvxUart *uart)
{
  for (unsigned int iteration = 0; iteration < RVX_UART_TIMEOUT_ITERATIONS; iteration++)
  {
    if (rvx_uart_rx_ready(uart))
      return true;
  }

  return false;
}

static bool wait_for_received_byte(void)
{
  for (unsigned int iteration = 0; iteration < RVX_UART_TIMEOUT_ITERATIONS; iteration++)
  {
    if (uart_received_byte_flag)
      return true;
  }

  return false;
}

/// @brief Transfer a byte via UART using busy-wait and verify reception.
/// @param tx_byte The byte to transmit.
static void transfer_byte_busy_wait(RvxTestSuite *suite, uint8_t tx_byte)
{
  rvx_uart_print(RVX_UART0, "\n  Sending byte: ");
  rvx_test_print_byte(tx_byte);
  rvx_uart_print(RVX_UART0, " -- ASCII ");
  const bool tx_ready = wait_tx_ready(RVX_UART0);
  RVX_TEST_ASSERT(suite, tx_ready);
  if (!tx_ready)
    return;

  rvx_uart_read(RVX_UART0);
  RVX_TEST_ASSERT(suite, !rvx_uart_rx_ready(RVX_UART0));
  rvx_uart_write(RVX_UART0, tx_byte);

  const bool transfer_completed = wait_tx_ready(RVX_UART0);
  RVX_TEST_ASSERT(suite, transfer_completed);
  if (!transfer_completed)
    return;

  const bool byte_received = wait_rx_ready(RVX_UART0);
  RVX_TEST_ASSERT(suite, byte_received);
  if (!byte_received)
    return;

  RVX_TEST_ASSERT_EQ(suite, rvx_uart_read(RVX_UART0), tx_byte);
}

/// @brief Transfer a byte via UART using interrupt and verify reception.
/// @param tx_byte The byte to transmit.
static void transfer_byte_interrupt(RvxTestSuite *suite, uint8_t tx_byte)
{
  rvx_uart_print(RVX_UART0, "\n  Sending byte: ");
  rvx_test_print_byte(tx_byte);
  rvx_uart_print(RVX_UART0, " -- ASCII ");
  const bool tx_ready = wait_tx_ready(RVX_UART0);
  RVX_TEST_ASSERT(suite, tx_ready);
  if (!tx_ready)
    return;

  rvx_uart_read(RVX_UART0);
  RVX_TEST_ASSERT(suite, !rvx_uart_rx_ready(RVX_UART0));
  uart_received_byte_flag = false;
  rvx_interrupt_enable_m();
  rvx_uart_write(RVX_UART0, tx_byte);
  const bool byte_received = wait_for_received_byte();
  rvx_interrupt_disable_m();
  RVX_TEST_ASSERT(suite, byte_received);
  if (!byte_received)
    return;

  uart_received_byte_flag = false;
  RVX_TEST_ASSERT_EQ(suite, uart_received_byte, tx_byte);
}

static const RvxTestCase uart_test_cases[] = {
    {"Initialize UART at 1,000,000 baud with a 50 MHz clock.", uart_test_initialization},
    {"UART BAUD register has its reset value.", uart_test_baud_register_reset},
    {"UART READ register has its reset value.", uart_test_read_register_reset},
    {"UART STATUS register has its reset value.", uart_test_status_register_reset},
    {"UART loopback receives the test output newline.", uart_test_receive_after_test_output},
    {"Configure UART clock dividers and ignore zero.", uart_test_clock_divider_configuration},
    {"Configure UART baud rates to the closest supported values.", uart_test_baud_rate_configuration},
    {"Send and receive bytes using polling.", uart_test_busy_wait_transfer},
    {"Send and receive bytes using interrupts.", uart_test_interrupt_transfer},
};

const RvxTestSuiteDescriptor rvx_integration_uart_test_suite = {
    .name = "RVX SDK - UART tests",
    .test_cases = uart_test_cases,
    .test_case_count = RVX_ARRAY_SIZE(uart_test_cases),
    .set_up = uart_test_suite_set_up,
};