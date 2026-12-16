# Merkle proof format

Leaves are built off-chain with the same encoding as `leafFor`:

```text
leaf = keccak256(bytes.concat(keccak256(abi.encode(account, max))))
```

A proof is a list of sibling hashes ordered from the leaf level to the root level. The contract sorts each pair before hashing, so callers do not need to encode left or right positions.

## Construction steps
1. Collect `(account, max)` pairs.
2. Hash each pair with `leafFor`.
3. Sort leaves and build a balanced tree.
4. Store the sibling path for each leaf.
5. Publish the root and the leaf list.

## Validation
- `verify(proof, account, max)` returns true only for the active root.
- `remainingFor(account, max)` returns zero when the cap is spent.
- A root change invalidates old proofs without resetting spent leaves.
