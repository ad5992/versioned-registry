# versioned-registry

Append-only versioned registry for bytes32-keyed records. Every `put` appends a new version, `get` reads an exact version, and `getLatest` returns the newest one.

```bash
solc --bin --abi VersionedRegistry.sol
```

The contract keeps per-key history in storage, enforces value and batch bounds, and exposes an owner-controlled pause switch. Ownership moves through a two-step handoff.

Compile and inspect the ABI with `bash scripts/compile.sh`. Run the contract check with `bash scripts/check.sh`.

Versions start at 1 and increase by one per accepted write. Batch calls preserve input order, so duplicate keys receive consecutive versions in the same transaction.
