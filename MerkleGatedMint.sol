// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title MerkleProof
/// @notice Sorted-pair Merkle proof helpers for a single allowlist tree.
/// @dev Leaves are hashed by the calling contract before proof verification.
library MerkleProof {
    /// @notice Hash two nodes in sorted order.
    /// @param left First node.
    /// @param right Second node.
    /// @return pairHash Sorted pair hash.
    function hashPair(bytes32 left, bytes32 right) internal pure returns (bytes32 pairHash) {
        if (left <= right) {
            pairHash = keccak256(bytes.concat(left, right));
        } else {
            pairHash = keccak256(bytes.concat(right, left));
        }
    }

    /// @notice Verify a leaf against a Merkle root.
    /// @param proof Sibling path ordered from leaf level to root level.
    /// @param root Expected Merkle root.
    /// @param leaf Double-hashed leaf value.
    /// @return valid True when the folded path matches the root.
    function verify(bytes32[] calldata proof, bytes32 root, bytes32 leaf) internal pure returns (bool valid) {
        bytes32 computed = leaf;
        for (uint256 i = 0; i < proof.length; i++) {
            computed = hashPair(computed, proof[i]);
        }
        valid = computed == root;
    }
}

/// @title MerkleGatedMint
/// @notice Minting contract gated by a Merkle allowlist with per-leaf caps.
/// @dev Each leaf commits to an account and a maximum mint count. The cap is
/// supplied again at mint time and rechecked against the committed leaf.
contract MerkleGatedMint {
    using MerkleProof for bytes32[];

    /// @notice Largest cap accepted by the contract.
    uint256 public constant MAX_CAP = 32;

    /// @notice Current owner and Merkle root administrator.
    address public owner;

    /// @notice Root of the active allowlist tree.
    bytes32 public merkleRoot;

    /// @notice When true, all mint entry points revert.
    bool public paused;

    /// @notice Total number of successful mints.
    uint256 public totalMinted;

    /// @notice Number of mints consumed for each leaf.
    mapping(bytes32 => uint256) public mintedByLeaf;

    /// @notice Number of mints consumed by each account across all leaves.
    mapping(address => uint256) public mintedByAccount;

    /// @notice Emitted when ownership is transferred.
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /// @notice Emitted when the Merkle root changes.
    event MerkleRootUpdated(bytes32 indexed previousRoot, bytes32 indexed newRoot);

    /// @notice Emitted when the pause flag changes.
    event PauseChanged(bool indexed paused);

    /// @notice Emitted for every successful mint.
    event LeafMinted(
        address indexed account,
        bytes32 indexed leaf,
        uint256 cap,
        uint256 leafMinted,
        uint256 totalMintedAfter
    );

    /// @notice Caller is not the owner.
    error NotOwner();

    /// @notice Minting is paused.
    error ContractPaused();

    /// @notice Zero address is not accepted.
    error ZeroAddress();

    /// @notice Merkle root must be non-zero.
    error InvalidMerkleRoot();

    /// @notice Cap must be between one and MAX_CAP.
    error InvalidCap();

    /// @notice Committed cap has already been consumed.
    error CapExceeded();

    /// @notice Proof does not match the active root.
    error InvalidProof();

    /// @notice Batch input lengths differ.
    error ArrayLengthMismatch();

    /// @notice Restricts a function to the owner.
    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    /// @notice Deploy with an initial Merkle root.
    /// @param root Initial allowlist root.
    constructor(bytes32 root) {
        if (root == bytes32(0)) revert InvalidMerkleRoot();
        owner = msg.sender;
        merkleRoot = root;
        emit OwnershipTransferred(address(0), msg.sender);
        emit MerkleRootUpdated(bytes32(0), root);
    }

    /// @notice Mint one token for the caller using a committed leaf cap.
    /// @param proof Sibling path for the caller and cap.
    /// @param max Cap committed inside the leaf.
    /// @return leaf Double-hashed leaf that was consumed.
    function mint(bytes32[] calldata proof, uint256 max) external returns (bytes32 leaf) {
        leaf = _mintOne(msg.sender, proof, max);
    }

    /// @notice Mint multiple tokens for the caller in one transaction.
    /// @param proofs Sibling paths, one per leaf.
    /// @param caps Committed caps, one per leaf.
    /// @return mintedCount Number of leaves consumed.
    function mintBatch(bytes32[][] calldata proofs, uint256[] calldata caps)
        external
        returns (uint256 mintedCount)
    {
        if (proofs.length != caps.length) revert ArrayLengthMismatch();
        if (proofs.length == 0) revert InvalidProof();
        for (uint256 i = 0; i < proofs.length; i++) {
            _mintOne(msg.sender, proofs[i], caps[i]);
            mintedCount++;
        }
    }

    /// @notice Return the double-hashed leaf for an account and cap.
    /// @param account Account committed in the leaf.
    /// @param max Cap committed in the leaf.
    /// @return leaf Double-hashed leaf value.
    function leafFor(address account, uint256 max) public pure returns (bytes32 leaf) {
        leaf = keccak256(bytes.concat(keccak256(abi.encode(account, max))));
    }

    /// @notice Check whether a proof is valid for an account and cap.
    /// @param proof Sibling path to verify.
    /// @param account Account committed in the leaf.
    /// @param max Cap committed in the leaf.
    /// @return valid True when the proof matches the active root.
    function verify(bytes32[] calldata proof, address account, uint256 max)
        external
        view
        returns (bool valid)
    {
        if (max == 0 || max > MAX_CAP) return false;
        valid = proof.verify(merkleRoot, leafFor(account, max));
    }

    /// @notice Return remaining mints for an account and cap.
    /// @param account Account committed in the leaf.
    /// @param max Cap committed in the leaf.
    /// @return remaining Remaining mints, or zero for an invalid cap.
    function remainingFor(address account, uint256 max) external view returns (uint256 remaining) {
        if (max == 0 || max > MAX_CAP) return 0;
        bytes32 leaf = leafFor(account, max);
        uint256 used = mintedByLeaf[leaf];
        remaining = used >= max ? 0 : max - used;
    }

    /// @notice Replace the active Merkle root.
    /// @param newRoot New allowlist root.
    function setMerkleRoot(bytes32 newRoot) external onlyOwner {
        if (newRoot == bytes32(0)) revert InvalidMerkleRoot();
        bytes32 previousRoot = merkleRoot;
        merkleRoot = newRoot;
        emit MerkleRootUpdated(previousRoot, newRoot);
    }

    /// @notice Pause or resume minting.
    /// @param value New pause flag.
    function setPaused(bool value) external onlyOwner {
        paused = value;
        emit PauseChanged(value);
    }

    /// @notice Transfer contract ownership.
    /// @param newOwner Next owner.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previousOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(previousOwner, newOwner);
    }

    /// @notice Internal mint path shared by single and batch entry points.
    /// @param account Account receiving the mint.
    /// @param proof Sibling path for the account and cap.
    /// @param max Cap committed inside the leaf.
    /// @return leaf Double-hashed leaf that was consumed.
    function _mintOne(address account, bytes32[] calldata proof, uint256 max)
        internal
        returns (bytes32 leaf)
    {
        if (paused) revert ContractPaused();
        if (max == 0 || max > MAX_CAP) revert InvalidCap();
        leaf = leafFor(account, max);
        if (!proof.verify(merkleRoot, leaf)) revert InvalidProof();
        uint256 already = mintedByLeaf[leaf];
        if (already >= max) revert CapExceeded();
        unchecked {
            mintedByLeaf[leaf] = already + 1;
        }
        mintedByAccount[account] += 1;
        totalMinted += 1;
        emit LeafMinted(account, leaf, max, already + 1, totalMinted);
    }
}
