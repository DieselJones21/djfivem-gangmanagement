# djfivem-gangmanagement

QBX gang management resource with **boss / shared / personal stashes**, **gang money**, **recruit / kick**, and **rank creation**, using **ox_inventory**, **ox_lib**, and **ox_target**.

## Dependencies

- [qbx_core](https://github.com/Qbox-project/qbx_core)
- [ox_lib](https://github.com/overextended/ox_lib)
- [ox_inventory](https://github.com/overextended/ox_inventory)
- [ox_target](https://github.com/overextended/ox_target)
- [oxmysql](https://github.com/overextended/oxmysql)

## Install

1. Drop this folder into your `resources` directory (keep the name `djfivem-gangmanagement` or update `ensure`).
2. Import `sql/gang_management.sql` (optional — tables are also auto-created on start).
3. Add to `server.cfg`:

```cfg
ensure ox_lib
ensure oxmysql
ensure ox_target
ensure ox_inventory
ensure qbx_core
ensure djfivem-gangmanagement
```

4. Grant admin placement permission (reconnect after adding):

```cfg
add_ace group.admin gangmanagement.admin allow
add_principal identifier.license:YOUR_LICENSE group.admin
```

Admins also match the built-in `admin` / `god` aces via `Config.AdminAces`. Boss grades (`isboss = true`) can place when `Config.PlacePermission = 'both'`.

5. Configure stash slots/weights and optional static locations in `config.lua`.

## Features

| Feature | Details |
|---|---|
| Shared stash | All gang members (`ox_inventory` stash) |
| Boss stash | Boss / bankAuth grades only |
| Personal stash | Per-citizenid stash (`owner = true`) |
| Gang money | Deposit / withdraw with DB balance + logs |
| Members | Recruit nearby players, kick, change rank |
| Ranks | Create / edit / delete grades (persisted + applied to qbx_core) |
| Placement | Place one hub point in-world; all 3 stashes + menu on that point |
| Access | `ox_target` on the hub (shared / personal / boss / menu) + `/gangmenu` |

## Config highlights

```lua
Config.StashDefaults = {
    shared = { slots = 50, weight = 100000 },
    boss = { slots = 40, weight = 75000, requireBoss = true },
    personal = { slots = 30, weight = 50000 },
}
```

Per-gang overrides:

```lua
Config.Gangs = {
    ballas = {
        stashes = {
            shared = { slots = 80, weight = 200000 },
        },
        locations = {
            {
                stashType = 'menu',
                coords = vec3(100.0, -100.0, 30.0),
                size = vec3(1.5, 1.5, 2.0),
                rotation = 0.0,
            },
        },
    },
}
```

## Commands

| Command | Description |
|---|---|
| `/gangmenu` | Open management menu |
| `/placestash` | Place one stash hub (shared + boss + personal + menu) |
| `/removestash` | Remove nearest DB-placed hub |

Placement: move to position → **E** confirm → **X** cancel.  
If you are an admin not in a gang, you will be asked which gang the hub belongs to.

Bosses (and admins) can also place/remove from the ox_lib menu.

## Permissions

- **Stashes / money deposit**: gang members (deposit grade configurable)
- **Money withdraw**: grades with `bankAuth` or `isboss` (configurable)
- **Recruit / kick / ranks / boss stash**: boss grades (`isboss` / `bankAuth`) or admin ace
- **Place stashes**: `Config.PlacePermission` = `'boss'`, `'admin'`, or `'both'`

## Exports (server)

```lua
exports['djfivem-gangmanagement']:GetGangBalance(gangName)
exports['djfivem-gangmanagement']:AddGangMoney(gangName, amount)
exports['djfivem-gangmanagement']:RemoveGangMoney(gangName, amount)
```

## Notes

- Stashes are registered with ox_inventory using IDs like `djgang_<gang>_shared`.
- Custom ranks are stored in `dj_gang_ranks` and re-applied to qbx_core on resource start.
- Rank changes use `UpsertGangGrade` / `RemoveGangGrade` (runtime). Persist your official gang definitions in qbx_core as well for long-term setup.
- Gangs themselves still need to exist in qbx_core (`shared/gangs.lua` or `CreateGangs`). This resource manages stashes, money, members, and extra ranks for those gangs.