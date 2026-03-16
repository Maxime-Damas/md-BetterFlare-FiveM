# 🔥 FiveM Flare Hold Script (Synced)

A lightweight and optimized **FiveM** script that allows players to hold an active flare in their hand instead of throwing it. This script is fully synchronized, ensuring that all nearby players see the particle effects and dynamic lighting.

## ✨ Features

* **Handheld Utility:** Use the flare as a real signaling tool without it being forced out of your inventory as a projectile.
* **Full Synchronization:** Smoke effects (PTFX) and dynamic red lighting are visible to all networked players.
* **Vehicle Compatibility:**
    * **On Foot:** Plays a dedicated holding animation.
    * **In Vehicle:** Only active when the player is aiming (arm out the window).
* **Smart Bone Mapping:**
    * Automatically attaches to the right or left hand based on the player's seat in a vehicle.
    * Attaches directly to the weapon entity "muzzle" for maximum visual precision.
* **Resource Management:** The flare is consumed from the player's inventory upon expiration or manual deactivation.
* **Auto-Extinguish:** Flares automatically burn out after 60 seconds (configurable).

## 🎮 Controls & Commands

| Action | Key / Command | Condition |
| :--- | :--- | :--- |
| **Ignite Flare** | `G` | Must have Flare selected in hand |
| **Extinguish** | `H` | While flare is currently active |
| **Chat Command** | `/flare` | Quick stop via console/chat |

---

## 🛠️ Installation

1.  Download the repository.
2.  Copy the folder into your server's `resources/` directory.
3.  Rename the folder to `flare-script`.
4.  Add `ensure flare-script` to your `server.cfg`.

## ⚙️ Configuration (client.lua)

Basic settings can be adjusted at the top of the `client.lua` file:

```lua
local ACTIVATE_KEY    = 47      -- Default: G
local STOP_KEY        = 74      -- Default: H
local LIGHT_DURATION  = 60000   -- 60,000ms (1 minute)