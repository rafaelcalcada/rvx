# Contributing to RVX

Thank you for your interest in contributing to RVX! Contributions to the hardware, software, tests, and documentation are welcome.

This guide describes how to report issues, set up the development environment, and submit changes to the project.

## Reporting Issues

Use [GitHub Issues](https://github.com/rafaelcalcada/rvx/issues) to report bugs, suggest improvements, request new features, or report problems in the [documentation](https://rafaelcalcada.github.io/rvx/).

Before opening a new issue, check whether a similar issue already exists.

When reporting a bug, include the following information whenever applicable:

- A clear description of the problem.
- Steps to reproduce the issue.
- Expected and actual behavior.
- The RVX version or commit hash.
- Relevant hardware configuration, FPGA board, simulator, or toolchain version.
- Relevant logs, waveforms, or code examples.

For significant changes or new features, consider opening an issue before starting implementation to discuss the proposed approach.

## Development Environment

The recommended way to develop RVX is to use the development container provided in the [`.devcontainer`](.devcontainer/) directory. It includes the tools needed to build, simulate, format, lint, and test the project.

To set up the development environment:

1. Install Git, Docker, Visual Studio Code, and the Dev Containers extension for Visual Studio Code.
2. Fork the [RVX repository](https://github.com/rafaelcalcada/rvx) on GitHub.
3. Clone your fork, including its submodules (replace `<username>` with your GitHub username):

   ```bash
   git clone --recurse-submodules https://github.com/<username>/rvx.git
   cd rvx
   ```

4. Open the repository folder in Visual Studio Code.
5. Open the Command Palette and run `Dev Containers: Reopen in Container`.

The development container is configured to format source files on save and provide Verilog linting through Verilator.

If you have already cloned the repository without its submodules, or need to update them after switching branches, run the following command from the repository root:

```bash
git submodule update --init --recursive
```

## Contribution Workflow

1. Create a new branch from an up-to-date `main` branch.
2. Implement your changes following the [RVX Coding Standards](CODING_STANDARDS.md).
3. Add or update tests and documentation as needed. See [Building the RVX documentation](docs/README.md) for SDK reference generation and local preview commands.
4. Format and lint the modified source files and run the test suite.
5. Commit your changes and push your branch to your fork.
6. Open a pull request against the `main` branch of the RVX repository.

Keep changes focused. Submit a separate pull request for each independent improvement, feature, or bug fix, and avoid unrelated modifications.

## Coding Standards

All code contributions must comply with the [RVX Coding Standards](CODING_STANDARDS.md), which define formatting rules, naming conventions, and implementation practices for hardware and software development.

Use the formatting and linting tools specified in the coding standards. Before submitting a pull request, ensure that all modified source files have been formatted and linted as applicable.

## Commit Messages

Keep commits small, focused, and logically related. Write clear and descriptive commit messages in English, using the imperative mood.

Examples:

- `Fix SPI receive logic`
- `Add UART loopback test`
- `Improve GPIO register documentation`
- `Refactor instruction decoder`

A commit may modify multiple files when those changes are necessary to achieve a single purpose.

## Testing

All code changes must be tested before submitting a pull request. New features and bug fixes should include appropriate test coverage.

To run the complete test suite, execute the following command from the repository root within the RVX development container:

```bash
make -C tests
```

The test suite includes hardware unit tests, ACT4 architectural tests, integration tests, and a quick CoreMark run.

Run a single suite with `make -C tests unit`, `make -C tests act4`, `make -C tests integration`, or `make -C tests coremark`.

Individual testbenches can also be run separately. For example, to run the GPIO testbench:

```bash
make -C tests/unit/peripherals/gpio
```

When modifying hardware, test relevant configurations, boundary conditions, and corner cases. Include regression tests for bug fixes whenever practical.

All existing tests must pass before submitting a pull request.

## Pull Requests

Provide a clear title and description explaining what has changed, why the changes are needed, and how they were validated. Reference related issues whenever applicable.

Before submitting a pull request, ensure that:

- [ ] The changes are focused and do not include unrelated modifications.
- [ ] The code complies with the RVX Coding Standards.
- [ ] All modified source files have been formatted and linted as applicable.
- [ ] All existing tests pass.
- [ ] Tests have been added or updated where applicable.
- [ ] Documentation has been updated where applicable.

Be responsive to review feedback and update your pull request as needed.

## License

RVX is distributed under the [MIT License](LICENSE.md). By contributing to RVX, you agree that your contributions may be distributed under the applicable license of the project or component being modified.

Preserve existing copyright and license notices and respect the licensing requirements of any third-party material included in your contribution.
