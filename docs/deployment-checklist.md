# Deployment checklist

1. Build the contract with `scripts/compile.sh` and inspect the ABI.
2. Confirm the constructor root is the intended allowlist root.
3. Verify that every leaf uses `leafFor(account, max)` with the published cap.
4. Check that caps are within `MAX_CAP` before publishing the tree.
5. Deploy and record the contract address and deployment block.
6. Transfer ownership to the operational multisig if required.
7. Publish the root, leaf format, and cap policy together.
8. Run a read-only `verify` call for at least one known account.
9. Confirm `paused` is false before opening minting.
10. Monitor `LeafMinted` events for cap consumption.
