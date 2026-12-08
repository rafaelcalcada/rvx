# RVX simulator

Build the simulator with CMake and Verilator:

```sh
make -C simulator
```

By default, the executable is `simulator/build/rvx_simulator` and the C, M,
and Zmmul extensions are enabled. Set the following Make variables to change
the configuration:

| Variable | Default | Description |
|---|---|---|
| `BUILD_DIR` | `build` | Build directory, relative to `simulator` or absolute |
| `OUTPUT_DIR` | `BUILD_DIR` | Executable output directory, relative to `simulator` or absolute |
| `ENABLE_C` | `ON` | Enable the C extension |
| `ENABLE_M` | `ON` | Enable the M extension |
| `ENABLE_ZMMUL` | `ON` | Enable the Zmmul extension |

For example, to build RV32I with Zmmul in a separate directory:

```sh
make -C simulator BUILD_DIR=build-zmmul ENABLE_C=OFF ENABLE_M=OFF ENABLE_ZMMUL=ON
```

Set `OUTPUT_DIR` separately to place the executable elsewhere. Paths containing
spaces are supported for `OUTPUT_DIR`; depending on the Verilator version, the
build directory itself may not support spaces.

Use the same `BUILD_DIR` with `make install` or `make clean`. When `OUTPUT_DIR`
is separate, pass it to `make install` as well. Rebuilding an existing
directory with different extension settings reconfigures it. Separate build
and output directories allow configurations to coexist. `make clean` removes
the default build directory; for a custom build directory, it cleans generated
build products while retaining the CMake configuration.

The extension options are also available directly through CMake:

```sh
cmake -S simulator -B simulator/build-zmmul \
  -DENABLE_C=OFF -DENABLE_M=OFF -DENABLE_ZMMUL=ON \
  -DRVX_OUTPUT_DIR=build-zmmul
cmake --build simulator/build-zmmul
```

Run `rvx_simulator --help` for simulator execution options.
