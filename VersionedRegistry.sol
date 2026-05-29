// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VersionedRegistry
/// @notice Append-only versioned records addressed by a bytes32 key.
/// @dev Versions start at 1 and increase by one for every accepted put.
contract VersionedRegistry {
    struct Record {
        bytes value;
        uint64 version;
        uint64 updatedAt;
        address writer;
    }

    address public owner;
    address public pendingOwner;
    bool public paused;
    uint256 public maxValueBytes;
    uint16 public maxBatchSize;

    mapping(bytes32 => Record[]) private _records;

    error Unauthorized();
    error ContractPaused();
    error EmptyValue();
    error ValueTooLarge(uint256 provided, uint256 maximum);
    error NoSuchVersion(bytes32 key, uint64 version);
    error InvalidBatchSize(uint256 provided, uint256 maximum);
    error LengthMismatch();
    error ZeroAddress();
    error VersionOverflow();
    error InvalidLimits();

    event RecordPut(bytes32 indexed key, uint64 indexed version, address indexed writer, uint256 valueLength);
    event LimitsUpdated(uint256 maxValueBytes, uint16 maxBatchSize);
    event PausedChanged(bool paused);
    event OwnershipTransferStarted(address indexed currentOwner, address indexed pendingOwner);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    modifier whenNotPaused() {
        if (paused) revert ContractPaused();
        _;
    }

    /// @notice Deploys the registry with conservative default limits.
    constructor() {
        owner = msg.sender;
        maxValueBytes = 16_384;
        maxBatchSize = 32;
        emit OwnershipTransferred(address(0), msg.sender);
    }

    /// @notice Appends a new version for `key`.
    /// @param key The record namespace.
    /// @param value The bytes to store. Must be non-empty and within the value limit.
    /// @return version The version assigned to the new record.
    function put(bytes32 key, bytes calldata value) external whenNotPaused returns (uint64 version) {
        return _put(key, value);
    }

    /// @notice Appends a batch of records in input order.
    /// @dev Duplicate keys receive consecutive versions in the same transaction.
    /// @param keys Record namespaces.
    /// @param values Values to store for each key.
    /// @return versions Assigned versions, aligned with the input arrays.
    function putBatch(bytes32[] calldata keys, bytes[] calldata values)
        external
        whenNotPaused
        returns (uint64[] memory versions)
    {
        uint256 count = keys.length;
        if (count != values.length) revert LengthMismatch();
        if (count == 0 || count > uint256(maxBatchSize)) revert InvalidBatchSize(count, uint256(maxBatchSize));

        versions = new uint64[](count);
        for (uint256 i = 0; i < count; i++) {
            versions[i] = _put(keys[i], values[i]);
        }
    }

    /// @notice Reads one exact version for `key`.
    /// @param key The record namespace.
    /// @param version The version to read, starting at 1.
    /// @return value Stored bytes.
    /// @return writer Account that appended the version.
    /// @return updatedAt Block timestamp when the version was appended.
    function get(bytes32 key, uint64 version)
        external
        view
        returns (bytes memory value, address writer, uint64 updatedAt)
    {
        return _get(key, version);
    }

    /// @notice Reads multiple exact versions in input order.
    /// @param keys Record namespaces.
    /// @param versions Versions to read for each key.
    /// @return values Stored bytes, aligned with the input arrays.
    /// @return writers Accounts that appended each version.
    /// @return updatedAt Block timestamps for each version.
    function getBatch(bytes32[] calldata keys, uint64[] calldata versions)
        external
        view
        returns (bytes[] memory values, address[] memory writers, uint64[] memory updatedAt)
    {
        uint256 count = keys.length;
        if (count != versions.length) revert LengthMismatch();
        if (count == 0 || count > uint256(maxBatchSize)) revert InvalidBatchSize(count, uint256(maxBatchSize));

        values = new bytes[](count);
        writers = new address[](count);
        updatedAt = new uint64[](count);

        for (uint256 i = 0; i < count; i++) {
            bytes memory value;
            address writer;
            uint64 timestamp;
            (value, writer, timestamp) = _get(keys[i], versions[i]);
            values[i] = value;
            writers[i] = writer;
            updatedAt[i] = timestamp;
        }
    }

    /// @notice Reads the newest version for `key`.
    /// @param key The record namespace.
    /// @return value Stored bytes for the newest version.
    /// @return version Newest version number.
    /// @return writer Account that appended the newest version.
    /// @return updatedAt Block timestamp of the newest version.
    function getLatest(bytes32 key)
        external
        view
        returns (bytes memory value, uint64 version, address writer, uint64 updatedAt)
    {
        uint256 count = _records[key].length;
        if (count == 0) revert NoSuchVersion(key, 0);

        Record storage record = _records[key][count - 1];
        value = record.value;
        version = record.version;
        writer = record.writer;
        updatedAt = record.updatedAt;
    }

    /// @notice Returns how many versions exist for `key`.
    /// @param key The record namespace.
    /// @return count Number of stored versions.
    function versionCount(bytes32 key) external view returns (uint64) {
        return uint64(_records[key].length);
    }

    /// @notice Pauses or resumes writes.
    /// @param paused_ New pause state.
    function setPaused(bool paused_) external onlyOwner {
        paused = paused_;
        emit PausedChanged(paused_);
    }

    /// @notice Updates storage and batch limits.
    /// @dev Batch size is capped at 128 to keep loops bounded.
    /// @param maxValueBytes_ Maximum bytes accepted by one put.
    /// @param maxBatchSize_ Maximum entries accepted by a batch call.
    function setLimits(uint256 maxValueBytes_, uint16 maxBatchSize_) external onlyOwner {
        if (maxValueBytes_ == 0 || maxBatchSize_ == 0 || maxBatchSize_ > 128) revert InvalidLimits();
        maxValueBytes = maxValueBytes_;
        maxBatchSize = maxBatchSize_;
        emit LimitsUpdated(maxValueBytes_, maxBatchSize_);
    }

    /// @notice Starts a two-step ownership handoff.
    /// @param newOwner Address that may accept ownership.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        pendingOwner = newOwner;
        emit OwnershipTransferStarted(owner, newOwner);
    }

    /// @notice Completes an ownership handoff.
    function acceptOwnership() external {
        if (msg.sender != pendingOwner) revert Unauthorized();
        address previousOwner = owner;
        owner = msg.sender;
        pendingOwner = address(0);
        emit OwnershipTransferred(previousOwner, msg.sender);
    }

    function _put(bytes32 key, bytes calldata value) internal returns (uint64 version) {
        if (value.length == 0) revert EmptyValue();
        if (value.length > maxValueBytes) revert ValueTooLarge(value.length, maxValueBytes);

        uint256 count = _records[key].length;
        if (count >= uint256(type(uint64).max)) revert VersionOverflow();

        version = uint64(count + 1);
        _records[key].push();
        Record storage record = _records[key][count];
        record.value = value;
        record.version = version;
        record.updatedAt = uint64(block.timestamp);
        record.writer = msg.sender;

        emit RecordPut(key, version, msg.sender, value.length);
    }

    function _get(bytes32 key, uint64 version)
        internal
        view
        returns (bytes memory value, address writer, uint64 updatedAt)
    {
        if (version == 0 || uint256(version) > _records[key].length) revert NoSuchVersion(key, version);

        Record storage record = _records[key][uint256(version) - 1];
        value = record.value;
        writer = record.writer;
        updatedAt = record.updatedAt;
    }
}
