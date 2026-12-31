## Overview
pScripts Bridge is a Core library required for [pScripts](https://pscripts-store.com) resources. It provides essential functions and configuration options to ensure that scripts work seamlessly on your server.
## Features
- Configure your framework, target system, sound system, and other essential settings in one place.
- Plug-and-Play: Once set up, all our resources will work effortlessly without additional configuration.
- Open-Source: Modify and extend the library to fit your server's needs.
## Documentation
Setup guide: https://pscripts-store.com/docs/information/p-bridge
## Scripts using p_bridge
Police, EMS, DOJ and mechanic jobs with MDTs, banking, inventory and more for ESX, QBCore and Qbox: https://pscripts-store.com/scripts
## Changelog
### 1.5.2
- Fixed every item being reported as missing on one_inventory (`43 of 43 missing in the inventory`). If item definitions still can't be read, the console now shows the reason once.
### 1.5.1
- Added OSP Banking (`osp-banking`, beta) support for society accounts.
### 1.5.0
- Fixed inventory hooks of a stopped or restarted script still being called (`Hook 'swapItems' callback p_bridge:swapItems:2 of p_bridge errored`) on ox_inventory, one_inventory and hex_4_inventory.
## Support
For issues or feature requests, open a ticket on the [Discord](https://discord.gg/piotreqscripts).
