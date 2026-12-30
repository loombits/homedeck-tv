# App options and Move mode

[Back to index](../functional.md)

## App options menu

- **Opens with:** long-press OK (held 0.6 s, or as soon as the remote starts repeating the key) or the Menu key on any app tile in the dock or grid.
- **Looks like:** a small panel next to the tile, with the app's name at the top and one option
  per line. The rest of the screen dims.
- **Remote:** Up / Down move between options, OK chooses, Back closes the menu without doing anything.

| Option | Shown when | What it does |
|---|---|---|
| Move | Always | Starts [Move mode](#move-mode) for this tile |
| Add to favourites | Tile is in the grid | Adds the app to the end of the dock. If the dock already has 8 apps, the option is greyed out with "Dock is full (8 apps)" under it |
| Remove from favourites | Tile is in the dock | Moves the app out of the dock to the end of the grid |
| Hide | Always | Removes the tile from the home screen. It can be brought back in [Settings → Hidden apps](settings.md#hidden-apps). A 4-second message confirms: "<app> hidden. Unhide it in Settings." |
| App info | Always | Opens the TV's own app information screen (storage, force stop, permissions). If the TV does not offer that screen, shows "Not available on this TV" |
| Uninstall | App can be uninstalled (not a system app) | Opens the TV's own "Uninstall this app?" prompt. HomeDeck does nothing else; if the user confirms, the tile disappears when the TV reports the app is gone |

- The Settings gear tile has no options menu (long-press and Menu on it do nothing).

## Move mode

- **Starts from:** "Move" in the App options menu.
- **Looks like:** the tile lifts slightly (bigger shadow), with small arrow marks on each side.
  A hint at the bottom says: "Use the arrows to move. Press OK or Back to drop."

| Key | What happens |
|---|---|
| Left / Right | Swaps the tile with its neighbour in that direction |
| Up / Down (in the grid) | Moves the tile to the row above or below, same column |
| Down from the dock | Moves the tile out of the dock into the top row of the grid |
| Up from the grid's top row | Moves the tile into the dock, if the dock has fewer than 8 apps. If full, the tile stays and a short "Dock is full" message shows |
| OK or Back | Drops the tile where it is. The new order is saved straight away |
| Home | Drops the tile and saves, then behaves as Home normally does |

- The Settings gear always stays at the end of the dock; tiles cannot be moved past it.

## How the order is kept

- The order of the dock and the grid is saved on the TV and survives restarts.
- **New app installed:** appears at the end of the grid. Nothing else moves.
- **App uninstalled:** its tile disappears quietly. No message. The remaining tiles close the gap.
- **App updated:** stays exactly where it was. Its banner or icon refreshes if the update changed it.
- **Hidden app uninstalled:** dropped from the hidden list quietly.
- **First ever start:** the dock is empty and the grid lists apps in alphabetical order. The
  [first-run](first-run.md) steps hint at how to add favourites.
