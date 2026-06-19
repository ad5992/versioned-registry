# Deployment checklist

`VersionedRegistry.sol` is a single-file contract with no imports. The checklist below covers a conservative production rollout.

## Before deploying

1. Compile with the target solc release and confirm `VersionedRegistry.abi` is present.
2. Record the compiler version and optimizer settings used for the deployment.
3. Decide the initial value limit and batch limit. The constructor starts at 16384 bytes and 32 entries.
4. Confirm the deployer address is the intended initial owner.

## Deploy

1. Deploy `VersionedRegistry` from the reviewed source.
2. Read back `owner()`, `maxValueBytes()`, and `maxBatchSize()`.
3. Put a small record and read it back with both `get` and `getLatest`.
4. Verify the emitted `RecordPut` event has the expected key, version, writer, and length.

## After deploying

1. If the deployer is not the long-term owner, start `transferOwnership`.
2. Have the new owner call `acceptOwnership`.
3. Publish the ABI and deployed address to application teams.
4. Monitor `PausedChanged`, `LimitsUpdated`, and ownership events.

## Operational notes

- Use `setPaused(true)` before a coordinated migration.
- Keep batch sizes well below the configured maximum for predictable gas.
- Changing limits does not rewrite existing records.
