// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Clones} from "@openzeppelin/contracts/proxy/Clones.sol";
import {TimeVault} from "../src/TimeVault.sol";
import {VaultFactory} from "../src/VaultFactory.sol";
import {VaultFixture} from "./utils/VaultFixture.sol";

/// @dev Uses the OpenZeppelin library directly, the way an attacker would, to make clones of the
///      shared implementation that did not come from the factory.
contract ForeignCloner {
    function cloneWithArgs(address implementation, bytes memory args) external returns (address) {
        return Clones.cloneWithImmutableArgs(implementation, args);
    }

    function clonePlain(address implementation) external returns (address) {
        return Clones.clone(implementation);
    }
}

/// @dev Pays with Solidity's `transfer`, which forwards only a 2,300 gas stipend.
contract StipendPayer {
    function pay(address payable to) external payable {
        to.transfer(msg.value);
    }
}

/// @notice v0.3.1 (ADR-22): every vault is a 97-byte EIP-1167 clone made by VaultFactory. These
///         tests cover what the clone design adds: who can initialise, what the address commits to,
///         that nothing can be upgraded, and that vaults share code but not state. The behaviour
///         of a vault itself is covered by TimeVaultTest, which also runs against clones.
contract VaultFactoryTest is VaultFixture {
    address internal constant ETH = address(0);
    uint64 internal constant DELAY = 3 days;
    bytes32 internal constant SECRET = keccak256("thirty-two random bytes on paper");
    bytes32 internal constant PANIC_HASH = keccak256(abi.encodePacked(SECRET));
    bytes32 internal constant SALT = bytes32(uint256(7));

    address internal owner = makeAddr("owner");
    address internal guardian = makeAddr("guardian");
    address internal recovery = makeAddr("recovery");
    address internal friend = makeAddr("friend");
    address internal attacker = makeAddr("attacker");

    TimeVault internal impl;

    function setUp() public {
        vm.warp(1_800_000_000);
        _deployClockAndFactory();
        impl = factory.implementation();
    }

    function _create() internal returns (TimeVault) {
        return factory.createVault(owner, guardian, recovery, DELAY, PANIC_HASH, ECDSA, SALT);
    }

    function _predict() internal view returns (address) {
        return factory.predictVault(owner, guardian, recovery, DELAY, PANIC_HASH, ECDSA, SALT);
    }

    function _expectedCode(address recovery_, bytes32 panicHash_) internal view returns (bytes memory) {
        return abi.encodePacked(
            hex"363d3d373d3d3d363d73",
            address(impl),
            hex"5af43d82803e903d91602b57fd5bf3",
            recovery_,
            panicHash_
        );
    }

    // ------------------------------------------------------------------
    // The shared implementation is locked
    // ------------------------------------------------------------------

    function test_Factory_PinsClockAndImplementation() public view {
        assertEq(address(factory.cryptoClock()), address(clock));
        assertEq(impl.factory(), address(factory));
        assertEq(address(impl.cryptoClock()), address(clock));
        assertEq(impl.owner(), address(0));
        assertEq(impl.guardian(), address(0));
    }

    function test_Implementation_CannotBeInitialized() public {
        vm.prank(address(factory));
        vm.expectRevert(TimeVault.AlreadyInitialized.selector);
        impl.initialize(attacker, guardian, DELAY, ECDSA);

        vm.prank(attacker);
        vm.expectRevert(TimeVault.NotFactory.selector);
        impl.initialize(attacker, guardian, DELAY, ECDSA);
    }

    /// The implementation has no roles and no clone arguments, so every path that could move
    /// funds or change state is closed on it.
    function test_Implementation_IsNotAVault() public {
        vm.expectRevert(TimeVault.NotAClone.selector);
        impl.recoveryAddress();
        vm.expectRevert(TimeVault.NotAClone.selector);
        impl.panicHash();
        vm.expectRevert(TimeVault.NotAClone.selector);
        impl.panicWithSecret(SECRET);

        vm.startPrank(attacker);
        vm.expectRevert(TimeVault.Unauthorized.selector);
        impl.panic();
        vm.expectRevert(TimeVault.Unauthorized.selector);
        impl.queueWithdrawal(ETH, attacker, 1);
        vm.stopPrank();
        assertFalse(factory.isVault(address(impl)));
    }

    // ------------------------------------------------------------------
    // Clones: initialisation and code
    // ------------------------------------------------------------------

    function test_Clone_CannotBeInitializedTwice() public {
        TimeVault vault = _create();
        vm.prank(address(factory));
        vm.expectRevert(TimeVault.AlreadyInitialized.selector);
        vault.initialize(attacker, guardian, DELAY, ECDSA);

        vm.prank(attacker);
        vm.expectRevert(TimeVault.NotFactory.selector);
        vault.initialize(attacker, guardian, DELAY, ECDSA);
        assertEq(vault.owner(), owner);
    }

    function test_Clone_CodeIsProxyPlusImmutableArgs() public {
        TimeVault vault = _create();
        bytes memory code = address(vault).code;
        assertEq(code.length, 97, "45-byte proxy + 20-byte recovery + 32-byte panic hash");
        assertEq(keccak256(code), keccak256(_expectedCode(recovery, PANIC_HASH)));
        assertEq(vault.recoveryAddress(), recovery);
        assertEq(vault.panicHash(), PANIC_HASH);
    }

    /// No admin, no upgrade function, no fallback: an upgrade call is just an unknown selector,
    /// and after a full life cycle (owner change, guardian change, panic) the code is unchanged.
    function test_Clone_IsNotUpgradeable() public {
        TimeVault vault = _create();
        bytes32 codeHash = address(vault).codehash;

        (bool ok,) =
            address(vault).call(abi.encodeWithSignature("upgradeToAndCall(address,bytes)", attacker, ""));
        assertFalse(ok, "no upgrade entry point");
        (ok,) = address(vault).call(abi.encodeWithSignature("upgradeTo(address)", attacker));
        assertFalse(ok, "no upgrade entry point");

        address newOwner = makeAddr("newOwner");
        address newGuardian = makeAddr("newGuardian");
        vm.startPrank(owner);
        uint256 a = vault.queueSetOwner(newOwner, ML_DSA);
        uint256 b = vault.queueSetGuardian(newGuardian);
        vm.warp(block.timestamp + 7 days);
        vault.execute(a);
        vm.stopPrank();
        vm.prank(newOwner);
        vault.execute(b);
        vm.prank(newGuardian);
        vault.panic();

        assertEq(address(vault).codehash, codeHash);
        assertEq(vault.recoveryAddress(), recovery);
    }

    /// Creating a vault writes three storage slots: owner, ownerScheme, and one packed slot for
    /// guardian, delay, panicked and the initialised flag. Under EIP-8037 each new slot costs
    /// 97,920 gas, so this count is the main per-vault cost after the code itself.
    function test_Clone_CreationWritesThreeSlots() public {
        vm.record();
        TimeVault vault = _create();
        (, bytes32[] memory writes) = vm.accesses(address(vault));
        bytes32[] memory unique = new bytes32[](writes.length);
        uint256 n;
        for (uint256 i = 0; i < writes.length; ++i) {
            bool seen;
            for (uint256 j = 0; j < n; ++j) {
                if (unique[j] == writes[i]) seen = true;
            }
            if (!seen) unique[n++] = writes[i];
        }
        assertEq(n, 3);
    }

    /// The reentrancy guard lives in transient storage (EIP-1153). It still blocks nested calls
    /// (TimeVaultTest reentrancy tests), and it leaves nothing in persistent storage.
    function test_Clone_ReentrancyGuardUsesNoStorage() public {
        TimeVault vault = _create();
        vm.deal(address(vault), 1 ether);
        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 1 ether);
        vm.warp(block.timestamp + DELAY);
        vm.record();
        vm.prank(owner);
        vault.execute(id);
        (, bytes32[] memory writes) = vm.accesses(address(vault));
        bytes32 guardSlot = 0x9b779b17422d0df92223018b32b4d1fa46e071723d6817e2486d003becc55f00;
        for (uint256 i = 0; i < writes.length; ++i) {
            assertTrue(writes[i] != guardSlot, "guard slot written to storage");
        }
        assertEq(vm.load(address(vault), guardSlot), bytes32(0));
    }

    // ------------------------------------------------------------------
    // Addresses: prediction, collisions, front-running
    // ------------------------------------------------------------------

    function test_Create_ReturnsPredictedAddressAndEmits() public {
        address predicted = _predict();
        vm.expectEmit(true, true, true, true, address(factory));
        emit VaultFactory.VaultCreated(predicted, owner, guardian, recovery);
        TimeVault vault = _create();
        assertEq(address(vault), predicted);
        assertTrue(factory.isVault(predicted));
    }

    /// A second call for the same vault stops early with a clear error. Without the check, the
    /// CREATE2 collision would consume all the gas of the call (over 1 billion in this test).
    function test_Create_SameConfigAndSaltTwiceRevertsCheaply() public {
        TimeVault first = _create();
        uint256 before = gasleft();
        vm.expectRevert(abi.encodeWithSelector(VaultFactory.VaultAlreadyExists.selector, address(first)));
        _create();
        assertLt(before - gasleft(), 100_000);
        TimeVault second =
            factory.createVault(owner, guardian, recovery, DELAY, PANIC_HASH, ECDSA, bytes32(0));
        assertTrue(address(second) != _predict());
    }

    /// Changing any one argument moves the address, so an address names one configuration.
    function test_Create_AddressCommitsToEveryArgument() public {
        address base = _predict();
        address other = makeAddr("other");
        address[7] memory variants = [
            factory.predictVault(other, guardian, recovery, DELAY, PANIC_HASH, ECDSA, SALT),
            factory.predictVault(owner, other, recovery, DELAY, PANIC_HASH, ECDSA, SALT),
            factory.predictVault(owner, guardian, other, DELAY, PANIC_HASH, ECDSA, SALT),
            factory.predictVault(owner, guardian, recovery, DELAY + 1, PANIC_HASH, ECDSA, SALT),
            factory.predictVault(owner, guardian, recovery, DELAY, bytes32(0), ECDSA, SALT),
            factory.predictVault(owner, guardian, recovery, DELAY, PANIC_HASH, ML_DSA, SALT),
            factory.predictVault(owner, guardian, recovery, DELAY, PANIC_HASH, ECDSA, bytes32(0))
        ];
        for (uint256 i = 0; i < variants.length; ++i) {
            assertTrue(variants[i] != base);
            for (uint256 j = i + 1; j < variants.length; ++j) {
                assertTrue(variants[i] != variants[j]);
            }
        }
    }

    /// A front-runner who copies the user's call creates exactly the user's vault. The user's own
    /// call then reverts, but nothing is lost: the vault at the address is configured as asked.
    function test_FrontRun_CopiedCallCreatesTheSameVault() public {
        vm.prank(attacker);
        TimeVault vault = _create();

        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(VaultFactory.VaultAlreadyExists.selector, address(vault)));
        _create();

        assertEq(vault.owner(), owner);
        assertEq(vault.guardian(), guardian);
        assertEq(vault.recoveryAddress(), recovery);
        assertEq(vault.delay(), DELAY);
        assertEq(vault.panicHash(), PANIC_HASH);
        assertEq(vault.ownerScheme(), ECDSA);
    }

    /// Ether sent to a predicted address before the vault exists is held by that vault, and an
    /// attacker cannot occupy the address with other settings.
    function test_Counterfactual_FundsSentBeforeCreationBelongToTheVault() public {
        address predicted = _predict();
        vm.deal(predicted, 5 ether);

        // The attacker tries to take the address with their own owner key: different address.
        vm.prank(attacker);
        TimeVault fake = factory.createVault(attacker, guardian, recovery, DELAY, PANIC_HASH, ECDSA, SALT);
        assertTrue(address(fake) != predicted);
        assertEq(address(fake).balance, 0);

        TimeVault vault = _create();
        assertEq(address(vault), predicted);
        assertEq(address(vault).balance, 5 ether);

        vm.prank(owner);
        uint256 id = vault.queueWithdrawal(ETH, friend, 5 ether);
        vm.warp(block.timestamp + DELAY);
        vm.prank(owner);
        vault.execute(id);
        assertEq(friend.balance, 5 ether);
    }

    // ------------------------------------------------------------------
    // Clones that did not come from the factory
    // ------------------------------------------------------------------

    function test_ForeignClone_CannotBeInitializedAndIsNotAVault() public {
        ForeignCloner cloner = new ForeignCloner();
        TimeVault foreign =
            TimeVault(payable(cloner.cloneWithArgs(address(impl), abi.encodePacked(attacker, bytes32(0)))));
        assertEq(address(foreign).code.length, 97);

        vm.prank(attacker);
        vm.expectRevert(TimeVault.NotFactory.selector);
        foreign.initialize(attacker, guardian, DELAY, ECDSA);
        assertFalse(factory.isVault(address(foreign)), "same code shape, but never initialised");

        TimeVault plain = TimeVault(payable(cloner.clonePlain(address(impl))));
        assertFalse(factory.isVault(address(plain)));
        vm.expectRevert(TimeVault.NotAClone.selector);
        plain.recoveryAddress();
    }

    function test_IsVault_RejectsOtherAccounts() public {
        TimeVault vault = _create();
        assertTrue(factory.isVault(address(vault)));
        assertFalse(factory.isVault(owner), "an account without code");
        assertFalse(factory.isVault(address(factory)));
        assertFalse(factory.isVault(address(clock)));

        // A clone made by another factory with the same clock points to another implementation.
        VaultFactory otherFactory = new VaultFactory(clock);
        TimeVault otherVault =
            otherFactory.createVault(owner, guardian, recovery, DELAY, PANIC_HASH, ECDSA, SALT);
        assertTrue(otherFactory.isVault(address(otherVault)));
        assertFalse(factory.isVault(address(otherVault)));
    }

    // ------------------------------------------------------------------
    // Shared code, separate state
    // ------------------------------------------------------------------

    function test_Isolation_VaultsShareCodeButNotState() public {
        address recoveryB = makeAddr("recoveryB");
        TimeVault a = _create();
        TimeVault b = factory.createVault(owner, guardian, recoveryB, DELAY, bytes32(0), ECDSA, SALT);
        vm.deal(address(a), 3 ether);
        vm.deal(address(b), 4 ether);

        vm.prank(owner);
        a.queueWithdrawal(ETH, friend, 1 ether);
        assertEq(a.nextOpId(), 1);
        assertEq(b.nextOpId(), 0);

        vm.prank(guardian);
        a.panic();
        address[] memory assets = new address[](1);
        assets[0] = ETH;
        a.sweep(assets);

        assertTrue(a.panicked());
        assertFalse(b.panicked());
        assertEq(recovery.balance, 3 ether);
        assertEq(recoveryB.balance, 0);
        assertEq(address(b).balance, 4 ether);
        assertEq(b.recoveryAddress(), recoveryB);
        assertEq(b.panicHash(), bytes32(0));
    }

    // ------------------------------------------------------------------
    // Known cost of the design
    // ------------------------------------------------------------------

    /// A clone forwards every call with DELEGATECALL, whose first touch of the implementation
    /// costs 2,600 gas. That is more than the 2,300 stipend of Solidity's `transfer` and `send`,
    /// so such payments to a vault fail. A plain call with value works (DESIGN.md, limit 22).
    function test_Receive_TwoThousandThreeHundredGasStipendIsNotEnough() public {
        TimeVault vault = _create();
        StipendPayer payer = new StipendPayer();
        vm.deal(address(this), 2 ether);

        vm.expectRevert();
        payer.pay{value: 1 ether}(payable(address(vault)));

        (bool ok,) = address(vault).call{value: 1 ether}("");
        assertTrue(ok);
        assertEq(address(vault).balance, 1 ether);
    }

    /// Regression guard for the per-user cost under today's mainnet rules (forge runs cancun gas).
    /// Measured numbers for prague and amsterdam rules are in bench/results.
    function test_Gas_CreateVaultStaysSmall() public {
        uint256 before = gasleft();
        _create();
        uint256 used = before - gasleft();
        assertLt(used, 200_000);
    }

    // ------------------------------------------------------------------
    // Fuzz
    // ------------------------------------------------------------------

    function testFuzz_Create_MatchesPredictionAndSettings(
        address owner_,
        address guardian_,
        address recovery_,
        uint64 delay_,
        bytes32 panicHash_,
        bytes32 salt_
    ) public {
        vm.assume(owner_ != address(0) && guardian_ != address(0) && recovery_ != address(0));
        vm.assume(owner_ != guardian_ && recovery_ != owner_ && recovery_ != guardian_);
        delay_ = uint64(bound(delay_, impl.MIN_DELAY(), impl.MAX_DELAY()));

        address predicted =
            factory.predictVault(owner_, guardian_, recovery_, delay_, panicHash_, ECDSA, salt_);
        vm.assume(predicted != recovery_);
        TimeVault vault = factory.createVault(owner_, guardian_, recovery_, delay_, panicHash_, ECDSA, salt_);

        assertEq(address(vault), predicted);
        assertEq(vault.owner(), owner_);
        assertEq(vault.guardian(), guardian_);
        assertEq(vault.recoveryAddress(), recovery_);
        assertEq(vault.delay(), delay_);
        assertEq(vault.panicHash(), panicHash_);
        assertTrue(factory.isVault(address(vault)));
        assertEq(keccak256(address(vault).code), keccak256(_expectedCode(recovery_, panicHash_)));
    }
}
