# Contributing

[English README](README.md) · [Türkçe](CONTRIBUTING.tr.md)

Build with the tools in [README](README.md). Keep a change focused and add a regression test for observable behaviour. Use English in code and commits. Update English and Turkish documentation together. Maintain all shipped translations for new interface text.

```sh
cargo fmt --all --check
cargo clippy --release --all-targets --locked -- -D warnings
cargo test --release --locked
python scripts/rust_notices.py --check
python tests/contract/distribution.py
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
```

Review the [module boundaries](docs/architecture.md) before introducing new dependencies. Use test data without addresses, personal locations, private schedules or machine paths. Keep physical device tests separate and describe exactly what was verified. Include a screenshot or short recording with visual changes.


Read the [license guide](docs/licenses.md) when updating dependencies. Use the [release checklist](docs/testing.md) for packaging. For new interface text, run Qt Linguist as described in the README and check all eight translation catalogues. Contributions to the application are covered by the [MIT License](LICENSE).
