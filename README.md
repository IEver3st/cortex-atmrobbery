# Cortex ATM Robbery

[![Cortex ATM Robbery](https://raw.githubusercontent.com/IEver3st/gsd-tebex-media/main/heroes/atmrobbery.jpg)](https://gsdmods.com/scripts/cortex-atm-robbery?utm_source=github&utm_medium=readme&utm_campaign=cortex-atm-robbery)

Rob a Cortex Banking ATM with your own hands. Pry the service door off with a crowbar, back the screws out of the cover plate, read the wiring with a multimeter, bridge and cut the right wires, then pull the cash cassette and take the bundles out one by one. Every step happens on the machine itself, close up, with the mouse. Every machine is wired differently, and the server decides what each wire does.

Free addon for [Cortex Banking](https://gsdmods.com/scripts/cortex-banking?utm_source=github&utm_medium=readme&utm_campaign=cortex-atm-robbery-1-1).

## Vehicle pull

With an ATM toolkit in your inventory, park a vehicle 4 to 8 metres in front of a wall ATM. Run `/atmstrap` from the driver's seat (or bind it in FiveM key bindings), walk to the machine within 60 seconds and press **G** to attach the strap, then get back into the same vehicle and drive away from the wall. Run `/atmstrap` again to cancel before the machine breaks free.

Each side of the cabinet loads separately, and your pull speed, angle and slight variations in mounting strength decide when it breaks free. As the cabinet peels away in stages, the rails snap back, the sign hangs from one corner and the machine tumbles under gravity while concrete debris breaks loose in view of nearby players. The landing spot and final sign angle sync across clients, while small chips scatter locally and ground debris settles along gentle slopes. Wait for the machine to stop moving; if the drawer lands blocked, the cash cassette pops free beside it. Press **G** at the cassette and click the top bundles to collect them. Vehicle pulls always trigger the alarm and dye packs, and bundles pay 30% by default. Anyone can take over an abandoned machine under the standard police, toolkit and cooldown checks.

`Config.Tow` configures availability, strap range, pull distance and drive-away time. Set `enabled = false` to keep hand robberies only. Only the three base wall ATM models can be pulled with a vehicle. Maze Bank, Pacific Standard and the freestanding store ATM remain hand-only. Any custom ATM placement needs an accurate heading and clear ground in front for the cabinet to fall.

## Hand robbery

1. **Service door.** Hold a crowbar, face the machine and press **G**. Set the bar in a seam, pull down and hold it in the band until the seam gives. Pull too hard and the bar slips. Three seams and the door comes off.
2. **Cover plate.** Seat the driver on a screw and circle counter-clockwise. Turn too fast and the driver cams out. Four screws and the plate drops.
3. **Wiring.** Six coloured wires and a terminal strip. Probe each wire with the meter (**1**) to read it, cut with the cutters (**2**), and bridge two terminals with a jumper lead (**3**). Readings go in your notes (**Tab**). The aim is to fire the bolt solenoid without tripping the alarm loop, the dye pack or the mains.
4. **Cassette.** Pull the drawer out by its handle (**4** for your hand), then take the bundles one at a time from the top layer down.

Mistakes are strikes. After `Config.Strikes` the machine locks itself down and the alarm goes off. A dyed cassette still pays, at `Config.Reward.dyedShare` of the value.

Other players see the robbery: the door and plate on the floor, the open bay, sparks from a shorted board, dye smoke, the alarm. A robbed machine is out of service for Cortex Banking until it is repaired (`Config.Cooldown.repairMinutes`).

## Requirements

- OneSync.
- [`cortex-lib`](https://github.com/IEver3st/cortex-lib/releases/latest) 4.6.0 or newer, started first.
- Qbox, QBCore or ESX.
- `cortex-banking` 1.1.0 or newer and `cortex-banking-assets` 1.1.0 or newer. QBCore and ESX servers need `cortex-banking` 1.2.0 or newer, and `cortex-banking` 1.3.0 with `cortex-banking-assets` 1.2.0 is recommended for the rebuilt machines. The robbery works on Cortex ATMs, the service door and open bay are part of the 1.1.0 models, and Banking 1.1.0 takes a robbed machine out of service.
- An inventory: ox_inventory, cortex-inventory, qb-inventory, ps-inventory or ESX's own.
- Optional: `cortex-dispatch` for police alerts. Without it the alert goes to `police:server:policeAlert`.

## Updating to 1.1.1

To update from 1.1.0, replace `cortex-atmrobbery` (including `stream`) while keeping your `config.lua` and `locales`. Restart the resource and reconnect to load the updated models. No banking upgrade, config changes, or database changes are needed.

## Updating to 1.1.0

Back up your config and locale files before updating. Replace the entire resource (including `stream`), merge your existing settings into the updated files and keep the new `Config.Tow` block and strap prompts. Update `cortex-lib` to 4.6.0 or newer first. For the rebuilt machines, `cortex-banking` 1.3.0 with `cortex-banking-assets` 1.2.0 is recommended. Restart the resource and have players reconnect so the updated models load. Servers that already have the toolkit item do not need a database migration.

## Install

1. Put `cortex-atmrobbery` in your resources and `ensure cortex-atmrobbery` after `cortex-lib`, `cortex-banking-assets`, `cortex-banking` and your inventory.
2. Add the kit item. QBCore: paste `install/qb_items.lua` into `qb-core/shared/items.lua`. ESX: run `install/esx_items.sql`. Copy `install/images/atm_toolkit.png` into your inventory's image folder. ox_inventory: add it to `ox_inventory/data/items.lua` (the same entry is in `install/ox_inventory_items.lua`) and copy the image to `ox_inventory/web/images`:

   ```lua
   ['atm_toolkit'] = {
       label = 'ATM service kit',
       weight = 1200,
       stack = false,
       close = true,
       description = 'Driver, side cutters, a multimeter and jumper leads. For servicing ATMs, officially.',
   },
   ```

3. The crowbar is the game's `WEAPON_CROWBAR`, and the cash is paid as `black_money`. Both come with ox_inventory. Change either in `config.lua`.
4. On Cortex Inventory, add `'cortex-atmrobbery'` to the trusted resources list in `config/suite-trust.lua`, or it refuses the item checks and the payout.
5. Restart the server. Players need to reconnect once to load the new models.

Robbable ATMs are the game's own map ATMs, checked on the server against `server/placements.lua`. If your maps add ATMs, list each one in `Config.ExtraAtms` with its model, its exact position and its heading, as your map file or CodeWalker gives them. An entry without a heading is skipped with a warning in the server console, and an entry more than 25 cm off its ATM is refused:

```lua
Config.ExtraAtms = {
    { model = 'cortex_atm_02', coords = vec3(-56.12, -1752.30, 28.42), heading = 50.0 },
}
```

Machines and cooldowns live in memory. Restarting `cortex-atmrobbery` puts every machine back in service and clears every cooldown. Restarting one of its dependencies stops it, so start it again afterwards.

The robbery needs Cortex Banking's own ATM models, so leave `Config.Atm.CortexModels` on in Cortex Banking. The bands on the cash bundles print $2,000; if you change `Config.Reward.perBundle`, the hover label shows the real value.

## Configuration

Everything is in `config.lua`.

| Setting | What it does |
| --- | --- |
| `Config.Keys.start` | Default key to start or keep working a machine. Players can rebind it under Settings, Key Bindings, FiveM. |
| `Config.Tools` | The crowbar and kit item names. Set `kit = false` to need only the crowbar. |
| `Config.ExtraAtms` | ATMs added by your maps, so they can be robbed too. |
| `Config.Police.required` | Officers on duty (`jobType`) before a machine can be opened. |
| `Config.Police.witnessChance` | Chance that prying a door sends a tampering alert before any alarm. |
| `Config.Police.send` | Where alerts go. Replace it to use your own dispatch. |
| `Config.Cooldown` | Minutes between robberies per player, until a robbed machine is repaired, and until an abandoned one resets. |
| `Config.Strikes` | Mistakes allowed before a machine locks down. |
| `Config.Pry`, `Config.Screws` | How tight the lever band is, how long to hold it, and how fast a screw may turn. |
| `Config.Wires.jumperLeads` | Leads in the kit. |
| `Config.Wires.shockDamage` | Health lost when you cut the mains. |
| `Config.Cassette` | Bundles per cassette (a range) and how long the alarm rings. |
| `Config.Reward` | Item paid, value per bundle and the share a dyed bundle keeps. |
| `Config.Camera` | Field of view and distance of the work camera. |

Players can turn the work light off in the Cortex settings tab (Activities, ATM Robbery).

### Logs

Set a Discord webhook for the audit log in `server.cfg`. It is a convar so it never reaches clients:

```
set cortex_atmrobbery_webhook "https://discord.com/api/webhooks/..."
```

## Admin

`/atmrob` needs the ACE `command.atmrob`.

- `/atmrob list` lists every machine being worked or waiting for repair.
- `/atmrob reset <id|all>` puts machines back in service.
- `/atmrob cooldown <server id>` clears a player's cooldown.

## For developers

Cortex Banking exports `SetMachineOutOfService(key, coords)`. Pass a unique key and the machine's coords to stop players using that ATM, and `nil` coords to put it back. Any player at that machine is sent away from its screen.

The driver's client simulates the falling cabinet while the server validates the driver's position, routing bucket, movement bounds and settle time before syncing the final pose and unlocking loot. Nearby players receive the validated motion samples, and if the driver disconnects or the cabinet fails to settle, the server places it at a reachable landing spot after 8.5 seconds.

The server owns rewards and robbery state. Clients only request actions (pry a seam, turn a screw, cut a wire, bridge two terminals, pull or take a bundle), and the server verifies range, required inventory items, current stage, minimum step duration and rate limits before approving. Wire roles never leave the server.

## Support

[gsdmods.com](https://gsdmods.com)

## More from Cortex

### Standout Paid Scripts

| Script | What it adds |
| --- | --- |
| [**Cortex PolCam**](https://gsdmods.com/scripts/cortex-polcam?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=polcam) | Helicopter FLIR camera with vehicle/ped tracking, thermal/NVG & synced searchlight |
| [**Cortex MDT**](https://gsdmods.com/scripts/cortex-mdt?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=mdt) | Full police CAD/MDT with live PolCam/CCTV feeds (pairs natively with free `ALPR` & `Dispatch`) |
| [**Cortex Arges**](https://gsdmods.com/scripts/cortex-arges?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=arges) | Remote articulated patrol roof spotlights with look-to-aim, car tracking & QR remote |
| [**Cortex Caseboard**](https://gsdmods.com/scripts/cortex-caseboard?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=caseboard) & [**Whiteboard**](https://gsdmods.com/scripts/cortex-whiteboard?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=whiteboard) | Red-string detective corkboards & 28 live drawable boards everyone sees in real time |
| [**Cortex Computer**](https://gsdmods.com/scripts/cortex-computer?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=computer) | Playable in-world desktop computers & synced multi-monitor setups |
| [**New & Full Catalog →**](https://gsdmods.com/scripts?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=catalog) | Zoned Holiday Weather, Synced NYE Fireworks, 3D Police Bumper Grappler, Banking, Vending, HUD & more |

### Save with Bundles (One-Time or All-Access)

- [**Cortex LEO Kit**](https://gsdmods.com/scripts/cortex-leo-kit?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=bundle-leo) — Complete unified police stack in one lifetime purchase.
- [**Cortex Complete**](https://gsdmods.com/scripts/cortex-complete?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=bundle-complete) — 21-script Season 1 lifetime collection, zero subscription.
- [**Cortex Interface Kit**](https://gsdmods.com/scripts/cortex-interface-kit?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=bundle-interface) — HUD, Chat, Spawn, Multicharacter & Loading Screen in one design.
- [**Cortex All-Access**](https://gsdmods.com/scripts/cortex-all-access?utm_source=github&utm_medium=social&utm_campaign=cortex-atm-robbery&utm_content=bundle-all-access) — Every current paid script + every new release on day one (monthly or annual).
