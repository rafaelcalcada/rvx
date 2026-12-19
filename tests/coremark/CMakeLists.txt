# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

cmake_minimum_required(VERSION 3.28)

project(rvx_coremark LANGUAGES C ASM)

set(RVX_RAM_SIZE_IN_BYTES 65536)
set(RVX_MIN_FREE_SPACE_IN_BYTES 4096)
set(RVX_ARCH "rv32imc_zicsr" CACHE STRING "RISC-V architecture for the benchmark")
set(RVX_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../sdk")
set(COREMARK_ITERATIONS 1000 CACHE STRING "Number of CoreMark iterations")
find_package(RVX CONFIG REQUIRED)

set(COREMARK_SOURCES
  upstream/core_list_join.c
  upstream/core_main.c
  upstream/core_matrix.c
  upstream/core_state.c
  upstream/core_util.c
  barebones/core_portme.c
  barebones/ee_printf.c
)

set(COREMARK_INCLUDE_DIRS
  ${CMAKE_CURRENT_SOURCE_DIR}/upstream
  ${CMAKE_CURRENT_SOURCE_DIR}/barebones
)

function(create_coremark_target TARGET_NAME RUN_DEFINE)
  add_executable(${TARGET_NAME} ${COREMARK_SOURCES})
  target_include_directories(${TARGET_NAME} PRIVATE ${COREMARK_INCLUDE_DIRS})
  target_compile_options(${TARGET_NAME} PRIVATE -O2)
  target_compile_definitions(${TARGET_NAME} PRIVATE
    ITERATIONS=${COREMARK_ITERATIONS}
    "COMPILER_FLAGS=\"-O2 -march=${RVX_ARCH} -mabi=${RVX_ABI}\""
    ${RUN_DEFINE}=1
  )
  target_link_libraries(${TARGET_NAME} PRIVATE rvx_sdk)
  rvx_generate_boot_image(${TARGET_NAME})
endfunction()

create_coremark_target(rvx_coremark_validation VALIDATION_RUN)
create_coremark_target(rvx_coremark_performance PERFORMANCE_RUN)
