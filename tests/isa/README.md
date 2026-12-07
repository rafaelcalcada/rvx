# RISC-V Architectural Tests

The tests use the ACT4 test suite and Sail 0.16 to generate self-checking ELFs.
Run `make` here to build the RVX simulator and execute the I, M, Zca (C), Zicsr, Zmmul, and Sm tests on RVX.

Individual suites can also be selected:

```sh
make test-i
make test-c
make test-zca
make test-zmmul
make test-m
make test-zicsr
make test-sm
```