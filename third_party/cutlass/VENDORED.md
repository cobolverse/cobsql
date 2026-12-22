# cutlass (vendored)

[cutlass](https://github.com/cobolverse/cutlass) runs the unit tests in
`tests/unit/*.cut`. It is one Python file with no dependencies, so it is
vendored here: the tests run offline, and every clone runs the same version.

- Source: <https://github.com/cobolverse/cutlass>
- Commit: `8d0cb2ce7bbe70806caad3c05d038e4ed01d2ca82061d25a17e2002f7c6fd21c`
- License: MIT (`LICENSE`, beside this file)

Don't edit `cutlass.py` here; fix it upstream, then run `make update-cutlass`,
which fetches the newest commit and rewrites this file. The same commit is in
`project.yaml` under `toolchain.cutlass`, and `make check-standard` fails if the
two disagree.
