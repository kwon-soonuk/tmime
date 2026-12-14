// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

/// @dev A contract that cannot receive ether.
contract RejectEther {}

/// @dev On receiving ether, replays a call it was armed with. Used to probe reentrancy guards.
contract ReentrantCaller {
    address public target;
    bytes public payload;
    bool public reentrySucceeded;

    function arm(address target_, bytes calldata payload_) external {
        target = target_;
        payload = payload_;
    }

    /// @dev Lets a test drive the first call from this contract's address.
    function call(address to, bytes calldata data) external returns (bool ok, bytes memory ret) {
        (ok, ret) = to.call(data);
    }

    receive() external payable {
        if (target != address(0)) {
            (bool ok,) = target.call(payload);
            reentrySucceeded = ok;
            // Propagate the failure so the outer transfer fails too.
            require(ok, "reentry blocked");
        }
    }
}
