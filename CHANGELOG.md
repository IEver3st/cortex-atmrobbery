# Changelog

All notable changes to cortex-atmrobbery are listed here. Versions follow semantic versioning.

## 1.1.1 (2026-12-26)

### Fixed
- Fixed garbled textures when attaching a tow strap or pulling wall ATMs on servers with Cortex Banking Assets 1.1.0. Supports Cortex Banking Assets 1.1.0 and 1.2.0. Updating from 1.1.0 requires no banking upgrade, config changes, or database changes.

## 1.1.0 (2026-12-10)

### Added
- `/atmstrap` command to hook a wall ATM to a vehicle and pull it free. Pull angle and speed govern breakaway, tumble and landing, leaving the torn cabinet, hanging sign and fractured wall behind until repair.
- Server-side validation for driver and vehicle, synced landings and dyed cash handling. Another player can claim an abandoned machine under normal rules.
- Set `Config.Tow.enabled` to `false` to disable vehicle pulls. Freestanding ATMs remain hand-robbery only.
- Framework support for QBCore and ESX alongside Qbox through `cortex-lib`, working with `qb-inventory`, `ps-inventory`, ESX inventories and `ox_inventory`. Ships `install/qb_items.lua` and `install/esx_items.sql`.
- On ESX without `ox_inventory`, `black_money` rewards credit the black money account; without a `black_money` item, or with `money`/`cash` rewards, payouts go to cash.
- Fresh server startup is verified on Qbox with `ox_inventory`, QBCore with `qb-inventory` and ESX with its default inventory, including all 8 migrations. The QBCore and ESX code has not been run in game yet. Test it on a test server first.
- Prying, screw and wiring steps skip redundant frame work when nothing moved.
- Maze Bank and Pacific Standard ATMs from Cortex Banking 1.3.0 can be opened by hand, though they cannot be pulled out by vehicle.

### Changed
- Torn-off cabinets and hanging signs match the rebuilt ATMs from `cortex-banking` 1.3.0 with `cortex-banking-assets` 1.2.0.
- `ox_inventory` is no longer a hard requirement.
- Switching characters now ends an active robbery with the kicked notice on every framework; disconnecting still simply releases the machine.
- ATM proximity checks stay idle until a crowbar or strap is ready, and sparks and HUD drawing stop when idle.
- Cancelling a strap while loading releases the machine. Ambiguous inventory replies immediately update visible cash bundles and tell the player to check their balance.
- Reduced motion reacts live to setting changes.

### Fixed
- At 27 locations, including all ten ATMs in the Pacific Standard lobby, the machine now sits a few centimetres farther out from the wall while open. The wall previously covered the circuit board and put the wires out of reach during hand robberies.

### Action required
- Merge `Config.Tow` into your config, replace the whole resource including the new `stream` folders, and have players reconnect so updated models load.
- Update `cortex-lib` to 4.6.0 or newer first; older versions stop startup with `"cortex-lib framework bridge v2+ is required"`.
- For the rebuilt machines, `cortex-banking` 1.3.0 with `cortex-banking-assets` 1.2.0 is recommended. QBCore and ESX servers need `cortex-banking` 1.2.0 or newer. Add `atm_toolkit` from your framework's install file and copy `install/images/atm_toolkit.png` into your inventory images folder.

## 1.0.0 (2026-11-24)

First release.

### Added
- Rob any Cortex Banking ATM by hand in four stages on the machine itself: pry the service door with a crowbar, back out the cover plate screws, read and work the wiring, then pull the cassette and take the bundles.
- Every machine is wired at random from six roles (bolt coil, mains, two alarm loop wires, tamper line, dead). The meter reads each one, and the server alone knows which is which.
- Mistakes cost strikes: a slipped bar, a cammed screw, a dead short, mains into the wrong line. Too many and the machine locks down and rings.
- Dye packs, a tamper alarm with a 10-90 to police, a shock from the mains, and sparks from a bricked board.
- Other players see the whole robbery: the door and plate on the floor, the open bay, the cassette, dye smoke, the alarm.
- A robbed machine stays out of service in Cortex Banking until it is repaired.
- Own hand tool models (crowbar, driver, side cutters, probe, jumper clip and an ΩHMIGOD multimeter with a live LCD).
- `/atmrob` admin command, a Discord audit log through a server convar, and a work light toggle in the Cortex settings tab.
