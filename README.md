# Decentralized Stablecoin (DSC) Project – Foundry

A decentralized, algorithmic, overcollateralized stablecoin pegged to USD, built with Foundry and Solidity.

Here is the deployed contract of DSCEngine on Sepolia testnet [DSCEngine](https://sepolia.etherscan.io/address/0xD86852B0BbC1f503eA218e2bA570c7289D5B94d5#code) 

## Overview

The DSC (Decentralized Stablecoin) project is designed to maintain a stable value of **1 DSC = $1 USD**.  

### Key Characteristics
- **Peg**: Anchored to the US Dollar.
- **Stability Mechanism**: Algorithmic minting and burning (autonomous & permissionless).
- **Collateral Type**: Exogenous collateral – currently supports:
  - wETH (Wrapped Ether)
  - wBTC (Wrapped Bitcoin)
- **Overcollateralized**: Users must provide more collateral value than the amount of DSC minted.


## Requirements

- [git](https://git-scm.com/book/en/v2/Getting-Started-Installing-Git)

- [foundry](https://getfoundry.sh/)

## Quickstart

```
git clone https://github.com/Cyfrin/foundry-defi-stablecoin-cu
cd foundry-defi-stablecoin-cu
forge build
```

## Updates

To be sure that everything runs smothly, you should install the versions of openzeppelin and chainlink repos that I used when I built this project. When you clone repo, run:
```make install```
and right versions will be installed on your machine

# Usage

## Start a local node

```
make anvil
```

## Deploy

This will default to your local node. You need to have it running in another terminal in order for it to deploy.

```
make deploy
```

# Deployment to a testnet

1. Setup environment variables

You'll want to set your `SEPOLIA_RPC_URL` and `PRIVATE_KEY` as environment variables. You can add them to a `.env` file

Optionally, add your `ETHERSCAN_API_KEY` if you want to verify your contract on [Etherscan](https://etherscan.io/).
`SEPOLIA_RPC_URL`: This is URL of sepolia testnet node. You can get setup for free from [Alchemy](https://alchemy.com/)

2. Get testnet ETH

For me, the easiest way to get testnet ETH is with [Google Faucet](https://cloud.google.com/application/web3/faucet/ethereum/sepolia).

3. Deploy

```
make deploy ARGS="--network sepolia"
```

# Final word

Non of this could be done without [Patrick Collins and Cyfrin team](https://www.cyfrin.io/updraft). Thank you for effort that you are putting to have one of the best resources for blockchain development.

