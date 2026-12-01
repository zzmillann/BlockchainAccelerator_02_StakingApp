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
    uint256 public enableTime;
    uint256 public rewardAmount ;
    mapping (address => uint256 ) public balances  ;
    mapping (address => uint256 ) public lastDepositTime  ;



    //Eventos
    event ChangeStakingPeriod ( uint256 NewStakingPeriodAfter);
    event  DepositTokens(address from , uint256 amount);
    event  WithdrawTokens(address from , uint256 amount);
    event  ClaimReward(address from , uint256 amount);
    
    //Constructor
    constructor(address _addressToken, address _owner , uint256 _stakingPeriod, uint256 _fixedStakingAmount, uint256 _enableTime, uint256 _rewardAmount ) Ownable(_owner) {
        
        addressToken = _addressToken;
        stakingPeriod = _stakingPeriod;
        fixedStakingAmount = _fixedStakingAmount;
        enableTime = _enableTime;
        rewardAmount = _rewardAmount;
    }


    //External Functions


    //1. Deposit 

    function depositToken (uint256 _amount) external  {
        require(_amount == fixedStakingAmount , "Cantidad insuficiente o incorrecta");
        require(balances[msg.sender] == 0);

       IERC20(addressToken).transferFrom(msg.sender , address(this) , _amount);

       balances[msg.sender] += _amount;
       lastDepositTime[msg.sender] = block.timestamp;

       emit DepositTokens(msg.sender , _amount);

    }

    //2. Withdraw

    function withdrawToken () external  {



        require(balances[msg.sender] > 0 , "No tienes tokens depositados");
        
        uint256 balance = balances[msg.sender];

        balances[msg.sender] = 0;
        lastDepositTime[msg.sender] = 0;

        IERC20(addressToken).transfer(msg.sender , balance);


        emit WithdrawTokens(msg.sender , balance );

    }

    function claimReward () external {

        uint256 tiempoTranscurrido = block.timestamp - lastDepositTime[msg.sender];

        require (balances[msg.sender] > 0 , "No tienes tokens depositados");
        require (tiempoTranscurrido >= stakingPeriod , "Aun no ha pasado el tiempo de staking");

        lastDepositTime[msg.sender] = block.timestamp;

        (bool success, ) = msg.sender.call{value: rewardAmount}("");
        require(success, "Transfer failed.");

        emit ClaimReward(msg.sender , rewardAmount);

        
    }



    function changeStakingPeriod (uint256 _newStakingPeriod) external  onlyOwner {
        
        stakingPeriod = _newStakingPeriod;
        
        emit ChangeStakingPeriod (_newStakingPeriod);

    }






    //Internal Functions




}
