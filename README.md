# AutoMountGear

A standalone addon for **World of Warcraft: Forever**. When you mount, it equips the items you picked for chosen slots (e.g. *Carrot on a Stick* in Trinket 2). When you dismount, it equips what you wore in those slots before. Slots without a pick are never touched.

## Features

- Pick an item per equipment slot from a window that mirrors the character sheet
- Swaps on mount, restores on dismount (any mount, including forced dismounts)
- Remembers your previous gear across `/reload` and logout
- Combat-safe: swaps are deferred until combat ends
- Minimap button (left-click: window, right-click: enable/disable, drag to move)
- English and Danish (`/amg lang en|da`)

## Usage

- `/amg` – open the window
- `/amg minimap` – show/hide the minimap button
- `/amg lang en|da` – change language (`/reload` to update the window)
- `/amg debug` – toggle debug output

Hover a slot to open the item picker. Drag an item onto a slot to pick it; right-click a slot to clear it.

## Installation

Copy the `AutoMountGear` folder to `World of Warcraft\_forever_\Interface\AddOns\`.

## Known limitations

- A slot that was empty before mounting is not emptied again on dismount
- Items in the bank are not found
- Equipping an unbound BoE item triggers the game's bind confirmation

## License

MIT – see [LICENSE](LICENSE).
