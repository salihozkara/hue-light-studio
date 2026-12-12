# Contributing

Build with the tools in [README](README.md). Keep a change focused and add a regression test for observable behaviour. Use English in source, documentation and commit messages. Maintain all shipped translations for new interface text.

```sh
cargo fmt --all --check
cargo clippy --release --all-targets --locked -- -D warnings
cargo test --release --locked
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
```

Review the [module boundaries](docs/architecture.md) before introducing new dependencies. Use test data without addresses, personal locations, private schedules or machine paths. Keep physical device tests separate and describe exactly what was verified. Include a screenshot or short recording with visual changes.
