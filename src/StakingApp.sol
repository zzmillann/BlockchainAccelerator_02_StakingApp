// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;


import "../lib/openzeppelin-contracts/contracts/access/Ownable.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import "../lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";



//Custom Errors

contract StakingApp is Ownable  {

    //Variables
    uint256 public constant REWARD_PER_TOKEN = 0.00001 ether ; // Valor que se gana por cada token que el usuario tiene en staking 
   
    IERC20 public addressToken; // Direccion del token que vamos a usar para el staking
    uint256 public stakingPeriod; //Periodo de tiempo que el usuario debe mantener sus tokens en staking para poder retirarlos

    mapping (address => Staker ) public stakers; // Mapeo de los usuarios que hacen staking y sus datos

    //Structs 
    struct Staker {

        uint256 balance; // Cantidad de tokens que el usuario tiene en staking
        uint256 lastDepositTime; // Ultima vez que el usuario deposito tokens en staking
        uint256 rewards; // Cantidad de rewards que el usuario tiene acumulados
    }

    //Eventos
    event ChangeStakingPeriod ( uint256 NewStakingPeriodAfter);
    event  DepositTokens(address from , uint256 amount);
    event  WithdrawTokens(address from , uint256 amount);
    event  ClaimReward(address from , uint256 amount);
    
    //Constructor
    constructor(address _addressToken, address _owner , uint256 _stakingPeriod ) Ownable(_owner) {
        
        addressToken = IERC20(_addressToken);
        stakingPeriod = _stakingPeriod;
    }


    //External Functions


    //1. Deposit 

    function depositToken (uint256 _amount) external  {

        Staker storage s = stakers[msg.sender]; // Lo primero que hacemos es obtener la informacion del usuario que esta haciendo staking

        require(_amount > 0, "La cantidad a depositar debe ser mayor que cero"); // Comprobamos que la cantidad a depositar sea mayor que cero


         _updateReward(); // Actualizamos los rewards del usuario antes de hacer el deposito, esto explicado facil , 
                          //si el usuario tiene 100 tokens en staking y hace un deposito de 50 tokens, los rewards que
                          // se le van a dar por esos 100 tokens se calculan antes de hacer el deposito, ya que si no lo hacemos asi,
                          // el usuario estaria ganando rewards por los 150 tokens que tiene en staking, cuando en realidad
                          // solo deberia estar ganando rewards por los 100 tokens que tenia antes del deposito.


       s.balance += _amount; // Actualizamos el balance del usuario sumando la cantidad que ha depositado
       s.lastDepositTime = block.timestamp; // Actualizamos la ultima vez que el usuario ha depositado tokens en staking con el timestamp actual, 
                                            //esto es importante para calcular los rewards

       addressToken.transferFrom(msg.sender , address(this) , _amount); // Transferimos los tokens del usuario al contrato, para que el contrato tenga los tokens en staking



       emit DepositTokens(msg.sender , _amount);

    }

    //2. Withdraw

    function withdrawToken (uint256 _amount) external  {


        Staker storage s = stakers[msg.sender]; // Lo primero que hacemos es obtener la informacion del usuario que esta haciendo staking

        require(block.timestamp - s.lastDepositTime >= stakingPeriod, "Aun no ha pasado el periodo de staking"); // Comprobamos que el usuario haya pasado el periodo de staking, si no lo ha pasado, no puede retirar sus tokens
       
        require(s.balance >= _amount , "No tienes suficientes tokens depositados"); // Comprobamos que el usuario tenga suficientes tokens en staking, si no tiene tokens, no puede retirar nada
        require(_amount > 0 , "No puedes retirar cantidades nulas"); // Comprobamos que la cantidad a retirar sea mayor que cero, si no es mayor que cero, no puede retirar nada

        _updateReward(); // Actualizamos los rewards del usuario antes de hacer el retiro, esto explicado facil , 
                          //si el usuario tiene 100 tokens en staking y hace un retiro de 50 tokens, los rewards que
                          // se le van a dar por esos 100 tokens se calculan antes de hacer el retiro, ya que si no lo hacemos asi,
                          // el usuario estaria ganando rewards por los 150 tokens que tiene en staking, cuando en realidad
                          // solo deberia estar ganando rewards por los 100 tokens que tenia antes del retiro.

        s.balance -= _amount; // Actualizamos el balance del usuario, ya que ha retirado una parte de sus tokens

        addressToken.transfer(msg.sender , _amount); // Transferimos los tokens del contrato al usuario, para que el usuario reciba sus tokens retirados


        emit WithdrawTokens(msg.sender , _amount );

    }

    function claimReward () external  {

        Staker storage s = stakers[msg.sender]; // Lo primero que hacemos es obtener la informacion del usuario que esta haciendo staking
        

        _updateReward(); // Actualizamos los rewards del usuario antes de hacer el claim, esto explicado facil , 
                          //si el usuario tiene 100 tokens en staking y hace un claim de sus rewards, los rewards que
                          // se le van a dar por esos 100 tokens se calculan antes de hacer el claim, ya que si no lo hacemos asi,
                          // el usuario estaria ganando rewards por los 100 tokens que tiene en staking, cuando en realidad
                          // solo deberia estar ganando rewards por los 100 tokens que tenia antes del claim.

        require (s.rewards > 0 , "No tienes rewards disponibles " ); // Comprobamos que el usuario tenga rewards disponibles, si no tiene rewards, no puede hacer el claim



        uint256 rewardAmount = s.rewards;     // Guardamos la cantidad de rewards que el usuario tiene acumulados en una variable temporal

        s.rewards = 0; // Actualizamos los rewards del usuario a cero, ya que el usuario va a reclamar sus rewards

        (bool success, ) = msg.sender.call{value: rewardAmount}(""); // Transferimos los rewards del contrato al usuario, para que el usuario reciba sus rewards reclamados
        require(success, "Transfer failed."); // Comprobamos que la transferencia de rewards al usuario haya sido exitosa, si no lo ha sido, revertimos la transaccion

        emit ClaimReward(msg.sender , rewardAmount);

        
    }



    function changeStakingPeriod (uint256 _newStakingPeriod) external  onlyOwner { // Funcion que permite al owner del contrato cambiar el periodo de staking, esto es importante para poder ajustar el periodo de staking segun las necesidades del proyecto
        
        stakingPeriod = _newStakingPeriod; 
        
        emit ChangeStakingPeriod (_newStakingPeriod);

    }



    receive() external payable onlyOwner() {} // Funcion que permite al owner del contrato recibir ETH, esto es importante para poder pagar los rewards a los usuarios que hacen staking

    function withdrawBalance(uint256 _amount) external onlyOwner { // Funcion que permite al owner del contrato retirar el balance del contrato, esto es importante para poder retirar el ETH que se ha enviado al contrato para pagar los rewards a los usuarios que hacen staking
            require(_amount > 0, "No puedes retirar cantidades nulas");
            require(_amount <= address(this).balance, "No hay tanto ETH en el contrato");

            (bool success, ) = msg.sender.call{value: _amount}("");
            require(success, "Transfer failed.");
    }

        
    //Internal Functions

    function _updateReward () internal { // Funcion interna que actualiza los rewards del usuario, esto es importante para poder calcular los rewards que el usuario tiene acumulados

        Staker storage s = stakers[msg.sender];

        uint256 tiempoTranscurrido = block.timestamp - s.lastDepositTime;

       


        s.rewards += s.balance * REWARD_PER_TOKEN * tiempoTranscurrido / (1e18 * 1 days);


        s.lastDepositTime = block.timestamp;


    }




}
