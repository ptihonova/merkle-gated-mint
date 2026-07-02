# Gas and storage notes

## Storage layout
- `owner` occupies one slot and changes only through ownership transfer.
- `merkleRoot` occupies one slot and changes only through the admin root update.
- `paused` packs into the same slot as `owner` when the compiler can pack addresses and booleans.
- `totalMinted` is a monotonically increasing counter.
- `mintedByLeaf` and `mintedByAccount` are the only mappings written during minting.

## Mint path costs
- Proof verification is O(n) in the proof length and uses no storage reads.
- Each successful mint performs one leaf lookup, one leaf write, one account write, and one total counter write.
- Event data adds calldata-independent log cost; indexed fields are `account` and `leaf`.
- The sorted pair hash removes the need to encode path direction.

## Operational notes
- Keep proof lengths short by using a balanced tree.
- Root updates do not clear `mintedByLeaf`, so reused leaves remain spent.
- `remainingFor` is a view helper and does not change state.
