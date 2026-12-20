# RISC-V Architectural Tests

The tests use the ACT4 test suite and Sail 0.17.1 to generate self-checking ELFs.
Run `make` here to build the RVX simulator and execute the I, E, M, Zca (C),
Zicsr, Zmmul, and Sm tests on RVX.

To run individual test suites, use the corresponding `make` targets:

```sh
make test-i
make test-c
make test-zca
make test-e
make test-zmmul
make test-m
make test-zicsr
make test-sm
```