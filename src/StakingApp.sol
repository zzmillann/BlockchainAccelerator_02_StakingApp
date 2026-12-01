// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;


import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";



//Custom Errors

contract StakingApp is Ownable  {

    //Variables
    uint256 public constant REWARD_PER_TOKEN = 0.00001 ether ;
   
    IERC20 public addressToken;
    uint256 public stakingPeriod;
    uint256 public enableTime;
    mapping (address => Staker ) public stakers;

    //Structs 
    struct Staker {

        uint256 balance;
        uint256 lastDepositTime;
        uint256 rewards;
    }

    //Eventos
    event ChangeStakingPeriod ( uint256 NewStakingPeriodAfter);
    event  DepositTokens(address from , uint256 amount);
    event  WithdrawTokens(address from , uint256 amount);
    event  ClaimReward(address from , uint256 amount);
    
    //Constructor
    constructor(address _addressToken, address _owner , uint256 _stakingPeriod,  uint256 _enableTime ) Ownable(_owner) {
        
        addressToken = IERC20(_addressToken);
        stakingPeriod = _stakingPeriod;
        enableTime = _enableTime;
    }


    //External Functions


    //1. Deposit 

    function depositToken (uint256 _amount) external  {

        Staker storage s = stakers[msg.sender];

        require(s.balance > 0);


         _updateReward();

       s.balance += _amount;
       s.lastDepositTime = block.timestamp;

       addressToken.transferFrom(msg.sender , address(this) , _amount);



       emit DepositTokens(msg.sender , _amount);

    }

    //2. Withdraw

    function withdrawToken () external  {


        Staker storage s = stakers[msg.sender];

        require(s.balance > 0 , "No tienes tokens depositados");
        
        uint256 balance = s.balance;

        _updateReward();

        uint256 balancewithdraw = s.balance;
        s.balance = 0;

        addressToken.transfer(msg.sender , balance);


        emit WithdrawTokens(msg.sender , balancewithdraw );

    }

    function claimReward () external  {

        Staker storage s = stakers[msg.sender];
        

        _updateReward();

        require (s.rewards > 0 , "No tienes rewards disponibles " );



        uint256 rewardAmount = s.rewards;    

        s.rewards = 0;

        (bool success, ) = msg.sender.call{value: rewardAmount}("");
        require(success, "Transfer failed.");

        emit ClaimReward(msg.sender , rewardAmount);

        
    }



    function changeStakingPeriod (uint256 _newStakingPeriod) external  onlyOwner {
        
        stakingPeriod = _newStakingPeriod;
        
        emit ChangeStakingPeriod (_newStakingPeriod);

    }



    receive() external payable onlyOwner() {}

        function withdrawBalance(uint256 _amount) external onlyOwner {
            require(_amount > 0, "No puedes retirar cantidades nulas");
            require(_amount <= address(this).balance, "No hay tanto ETH en el contrato");

            (bool success, ) = msg.sender.call{value: _amount}("");
            require(success, "Transfer failed.");
        }

        
    //Internal Functions

    function _updateReward () internal {

        Staker storage s = stakers[msg.sender];

        uint256 tiempoTranscurrido = block.timestamp - s.lastDepositTime;

       


        s.rewards += s.balance * REWARD_PER_TOKEN * tiempoTranscurrido / (1e18 * 1 days);


        s.lastDepositTime = block.timestamp;


    }




}
