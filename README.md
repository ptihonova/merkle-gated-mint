# merkle-gated-mint

Merkle-gated minting contract for allowlisted accounts. Each leaf commits to an account and a per-leaf cap; the `mint(proof, max)` entry point verifies the proof, increments leaf usage, and emits an event for every successful mint.

## Quick start

```bash
git clone https://github.com/ptihonova/merkle-gated-mint.git
cd merkle-gated-mint
./scripts/compile.sh
```

Expected build output:

```text
solc 0.8.20
MerkleGatedMint.sol -> build/MerkleGatedMint.bin
MerkleGatedMint.sol -> build/MerkleGatedMint.abi
optimizer enabled, runs=200
```

## Proof model

A leaf is computed as:

```text
leaf = keccak256(bytes.concat(keccak256(abi.encode(account, max))))
```

The `max` value is part of the committed leaf, so a caller cannot raise their own cap by changing the argument. Proof nodes are sorted before each pair hash, which makes the verifier independent of sibling order.

## Contract interface

| Function | Purpose |
| --- | --- |
| `mint(proof, max)` | Mint one token for `msg.sender` using a committed cap. |
| `mintBatch(proofs, caps)` | Mint several leaves in one transaction. |
| `leafFor(account, max)` | Return the double-hashed leaf for off-chain tree construction. |
| `remainingFor(account, max)` | View the remaining mints for a committed leaf. |
| `verify(proof, account, max)` | Check a proof without changing state. |

## Example

Assume the tree contains one leaf for `0x1111...` with cap `3`. After two successful mints, a third call succeeds and a fourth reverts with `CapExceeded()`.

```text
mint(proof, 3) -> LeafMinted(account, leaf, 3, 1, 1)
mint(proof, 3) -> LeafMinted(account, leaf, 3, 2, 2)
mint(proof, 3) -> LeafMinted(account, leaf, 3, 3, 3)
mint(proof, 3) -> revert CapExceeded()
```

## Development and tests

The repository is intentionally build-tool agnostic. `scripts/compile.sh` invokes `solc` directly and writes ABI and bytecode artifacts. A syntax-only check is:

```bash
solc --bin --abi MerkleGatedMint.sol
```

The contract has no imports, constructors with external calls, or third-party dependencies. Compilation is the primary CI gate.

## Limitations

- The Merkle root is mutable by the owner; root changes do not reset existing leaf usage.
- Caps are fixed per committed leaf and cannot be edited after tree publication.
- Minting is free; the contract does not accept payment or refunds.
- Proof generation and tree construction are off-chain responsibilities.

## License

MIT. See `LICENSE`.
