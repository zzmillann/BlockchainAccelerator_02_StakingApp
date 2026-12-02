// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";

contract StakingToken is ERC20 , Ownable {
    constructor(string memory _name, string memory _symbol) ERC20(_name, _symbol) Ownable(msg.sender) {}

    function mint(uint256 cantidad_) external onlyOwner {
        _mint(msg.sender, cantidad_);
    }

    function burn(uint256 cantidad_) external onlyOwner {
        _burn(msg.sender, cantidad_);
    }

    function decimals() public view virtual override returns (uint8) {
        return 18;
    }


}

