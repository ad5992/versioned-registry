# Gas and storage notes

Each accepted `put` appends a `Record` to the per-key array.

## Storage shape

- `value`: copied into contract storage.
- `version`: 64-bit counter, assigned from the current array length.
- `updatedAt`: block timestamp truncated to 64 bits.
- `writer`: account that appended the record.

## Practical limits

- A single write costs more as the stored value grows.
- Batch writes amortize transaction overhead but still copy every value.
- `getBatch` is a view call; its cost depends on the number of requested records and value sizes.
- Keeping the default 16 KiB value limit avoids oversized single transactions.

## Tuning

Use `setLimits` to lower the maximum value size for applications with small payloads. Raise `maxBatchSize` only after measuring representative batches on the target chain. The hard cap in the contract is 128 entries per batch.
