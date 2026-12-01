# Fogday – Roblox Systems

A collection of custom gameplay systems developed for **Fogday**, a multiplayer zombie survival experience on Roblox.

This repository contains selected LuaU systems built for the game's lobby and gameplay infrastructure.

## 📁 Projects

### 1. Lobby Party System

A multiplayer party and matchmaking system that allows players to form groups using lobby queue platforms.

**Features:**
- Party creation when the first player enters a queue platform.
- Automatic host assignment.
- Party size selection (1–4 players).
- Friends-only party option.
- Automatic host transfer when the current host leaves.
- Party countdown and early start functionality.
- Party member synchronization through RemoteEvents.
- Teleportation of party members using Roblox TeleportService.
- Teleport failure handling.
- Convoy departure timing for multiple parties.

**Main technologies:**
- Roblox Luau
- Players Service
- TeleportService
- RemoteEvents
- TeleportOptions

### 2. Escape Records Module

A ModuleScript designed to manage and retrieve escape time records.

**Planned and implemented functionality:**
- Separate record categories for Solo, Team, and Hard modes.
- OrderedDataStores for ranking escape times.
- Best-time record updates.
- Player name retrieval and caching.
- Team name storage and retrieval.
- Retry handling for DataStore operations.
- Time formatting.

**Main technologies:**
- Roblox Luau
- DataStoreService
- OrderedDataStore
- HttpService

Note: Hard mode is not yet implemented in the game.

## 🛠️ Development

These systems were developed for Fogday using Roblox Studio.

AI tools were used as development assistance during parts of the scripting process. The code was adapted for the project's requirements.

## 🎮 Game

**Fogday – Zombie Survival**

https://www.roblox.com/games/103089937966872/Fogday-Zombie-Survival

## 📌 Notes

- These scripts are project components, not standalone Roblox games.
- Some systems require specific RemoteEvents, folders, objects, and configuration modules in Roblox Studio.
- Features and testing status may change as development continues.

---

**Developer:** LIGHTNING TECHNOLOGY  
**Language:** Luau  
**Platform:** Roblox
