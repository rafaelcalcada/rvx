# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

cmake_minimum_required(VERSION 3.28)

set(CMAKE_CXX_STANDARD 20)

set(CMAKE_CXX_STANDARD_REQUIRED ON)

project(rvx_simulator LANGUAGES CXX)

set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

option(ENABLE_E "Enable the E ISA" OFF)
option(ENABLE_C "Enable the C extension" ON)
option(ENABLE_M "Enable the M extension" ON)
option(ENABLE_ZMMUL "Enable the Zmmul extension" ON)

set(RVX_OUTPUT_DIR "" CACHE STRING "Simulator executable output directory")
if(RVX_OUTPUT_DIR)
  get_filename_component(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${RVX_OUTPUT_DIR}" ABSOLUTE
    BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
endif()

foreach(extension E C M ZMMUL)
  if(ENABLE_${extension})
    set(VERILATOR_ENABLE_${extension} 1)
  else()
    set(VERILATOR_ENABLE_${extension} 0)
  endif()
endforeach()

find_package(verilator REQUIRED)

set(RVX_ROOT_DIR ${CMAKE_CURRENT_SOURCE_DIR}/..)

set(VERILATOR_INCLUDE_DIRS
  ${RVX_ROOT_DIR}/rtl
  ${RVX_ROOT_DIR}/rtl/core
  ${RVX_ROOT_DIR}/rtl/interconnect
  ${RVX_ROOT_DIR}/rtl/peripherals
  ${RVX_ROOT_DIR}/rtl/memory
)

set(SIMULATOR_SOURCES
  ${CMAKE_CURRENT_SOURCE_DIR}/source/rvx_simulator.cpp
  ${CMAKE_CURRENT_SOURCE_DIR}/source/rvx_simulator_argparser.cpp
)

add_executable(rvx_simulator ${SIMULATOR_SOURCES})

target_include_directories(rvx_simulator PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/include)

# Suppress stringop-overread warnings from Verilator-generated code
target_compile_options(rvx_simulator PRIVATE -Wno-stringop-overread)

verilate(rvx_simulator
  SOURCES ${CMAKE_CURRENT_SOURCE_DIR}/source/rvx_simulator.v
  TOP_MODULE rvx_simulator
  DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/verilated
  PREFIX RvxSimulator
  TRACE_FST
  INCLUDE_DIRS ${VERILATOR_INCLUDE_DIRS}
  VERILATOR_ARGS
    -GENABLE_E=${VERILATOR_ENABLE_E}
    -GENABLE_C=${VERILATOR_ENABLE_C}
    -GENABLE_M=${VERILATOR_ENABLE_M}
    -GENABLE_ZMMUL=${VERILATOR_ENABLE_ZMMUL}
    --Wall
    --default-language 1364-2001
    --timescale 1ns/1ps
    --timing
    --quiet
)

install(TARGETS rvx_simulator)