// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;


import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";



//Custom Errors

contract StakingApp is Ownable  {

    //Variables
     
    address public addressToken;
    uint256 public stakingPeriod;
    uint256 public fixedStakingAmount;
    mapping (address => uint256 ) public balances ;



    //Eventos
    event ChangeStakingPeriod ( uint256 NewStakingPeriodAfter);
    event  DepositTokens(address from , uint256 amount);

    //Constructor
    constructor(address _addressToken, address _owner , uint256 _stakingPeriod, uint256 _fixedStakingAmount ) Ownable(_owner) {
        
        addressToken = _addressToken;
        stakingPeriod = _stakingPeriod;
        fixedStakingAmount = _fixedStakingAmount;
    }


    //External Functions


    //1. Deposit 

    function depositToken (uint256 _amount) external payable {
        require(_amount == fixedStakingAmount , "Cantidad insuficiente o incorrecta");
        require(balances[msg.sender] == 0);

       IERC20(addressToken).transferFrom(msg.sender , address(this) , _amount);

       balances[msg.sender] += _amount;

    }




    function changeStakingPeriod (uint256 _newStakingPeriod) external  onlyOwner {
        
        stakingPeriod = _newStakingPeriod;
        
        emit ChangeStakingPeriod (_newStakingPeriod);

    }






    //Internal Functions




}
