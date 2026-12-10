// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";

/// @title StakingToken
/// @notice ERC20 token used for staking in StakingApp. Only the owner can mint and burn.
contract StakingToken is ERC20, Ownable {
    /// @dev The deployer becomes the owner of the token.
    constructor(string memory _name, string memory _symbol) ERC20(_name, _symbol) Ownable(msg.sender) {}

    /// @notice Creates `amount_` new tokens and sends them to the owner.
    function mint(uint256 amount_) external onlyOwner {
        _mint(msg.sender, amount_);
    }

    /// @notice Destroys `amount_` tokens from the owner's balance.
    function burn(uint256 amount_) external onlyOwner {
        _burn(msg.sender, amount_);
    }
}
