# SNVR contracts

Solidity source for the SNVR token and routing contracts on Oasis Sapphire mainnet.

## Addresses

SNVR: `0x2a05B6Cb535031224ffe01f6654dF035c40DBE69`  
https://explorer.oasis.io/mainnet/sapphire/address/0x2a05B6Cb535031224ffe01f6654dF035c40DBE69

tSNVR: `0xE4d0f4eE59726A33FB46607B5Dc8F17232CB42C0`  
https://explorer.oasis.io/mainnet/sapphire/address/0xE4d0f4eE59726A33FB46607B5Dc8F17232CB42C0

Routing V6 (vault): `0x5AA30e9501e6A92C94D84ceDC17482dCd929Cddb`  
https://explorer.oasis.io/mainnet/sapphire/address/0x5AA30e9501e6A92C94D84ceDC17482dCd929Cddb

Chain ID: 23294

## Files

- `contracts/SnvrToken.sol` — SNVR
- `contracts/TSnvr.sol` — tSNVR wrapper
- `contracts/SnvrRoutingV6.sol` — routing vault (V6)

SNVR keeps balances in contract state. Transfer events show from/to and do not include the amount. Supply is fixed in the constructor.

tSNVR is a public 1:1 wrapper. wrap locks SNVR and mints tSNVR. unwrap burns tSNVR and returns SNVR.

Routing V6 holds SNVR deposits. Only the depositor can claim a deposit to its bound recipient, or cancel it within the cancel window. The 1% fee is taken at deposit: 0.5% burn and 0.5% operations. The owner can change the cancel window for future deposits. The contract has no owner withdrawal function.

## Build

- solc 0.8.24
- optimizer off
- evmVersion paris
- Hardhat

`SnvrToken.sol` imports `@oasisprotocol/sapphire-contracts` 0.2.18 (`SiweAuth`).

Constructor args used at deploy:

- SNVR domain: `app.snvr.org`
- SNVR initial supply: 1000000000 tokens, 9 decimals
- tSNVR snvr address: `0x2a05B6Cb535031224ffe01f6654dF035c40DBE69`
- Routing V6 snvr address: `0x2a05B6Cb535031224ffe01f6654dF035c40DBE69`
- Routing V6 ops address: `0x1AB2F9AF9831c153dfF7A4f93b7F5eD243fEbA7a`
- Routing V6 cancel window: 86400 seconds

## License

MIT. See LICENSE.
