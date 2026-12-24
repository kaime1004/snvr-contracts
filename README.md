# SNVR contracts

Solidity source for the SNVR token contracts on Oasis Sapphire mainnet.

## Addresses

SNVR: `0x2a05B6Cb535031224ffe01f6654dF035c40DBE69`  
https://explorer.oasis.io/mainnet/sapphire/address/0x2a05B6Cb535031224ffe01f6654dF035c40DBE69

tSNVR: `0xE4d0f4eE59726A33FB46607B5Dc8F17232CB42C0`  
https://explorer.oasis.io/mainnet/sapphire/address/0xE4d0f4eE59726A33FB46607B5Dc8F17232CB42C0

Chain ID: 23294

## Files

- `contracts/SnvrToken.sol` — SNVR
- `contracts/TSnvr.sol` — tSNVR wrapper

SNVR keeps balances in contract state. Transfer events show from/to and do not include the amount. Supply is fixed in the constructor.

tSNVR is a public 1:1 wrapper. wrap locks SNVR and mints tSNVR. unwrap burns tSNVR and returns SNVR.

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

## License

MIT. See LICENSE.
