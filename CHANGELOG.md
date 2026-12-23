# Changelog

## 2.25.3
- **Quest tracker pauses while Questie's tracker is on**

## 2.25.2
- **Fixed: buff times in minutes now written into Blizzard's own text**

## 2.25.1
- **Fixed: buff times not shown at all**

## 2.25.0
- **Buff times in minutes instead of hours**

## 2.24.1
- **Quest tracker: folding a place in the quest log no longer shows untracked quests**

## 2.24.0
- **Missing buffs: Righteous Fury reminder for Protection paladins**

## 2.23.0
- **Auto accept skips low-level (grey) quests**

## 2.22.1
- **Info bar: honor and arena points shown correctly**

## 2.22.0
- **Quest tracker follows the quest log: untracked quests disappear**
- **Mail: "Open all" reports the money you really collected**

## 2.21.2
- **Elite portrait: classic gold and silver dragon only**

## 2.21.1
- **Elite portrait sits right on the player frame**
- **New styles: boss with wings, classic dragons**

## 2.21.0 – Elite Portrait
- **Elite portrait** – frame your own portrait like an elite or rare mob (gold dragon, silver, silver dragon)

## 2.20.5
- Chat: short channel names keep the channel number and a short name (*[1. Gen]*), so channel lines are no longer dropped on clients that protect chat values; web addresses are clickable in channels with short names switched off too.

## 2.20.4
- Quest tracker: cooldown times that the client protects no longer cause an error.

## 2.20.3
- Quest tracker: no "action blocked" in combat any more (a line's height was changed there); a click on an objective in combat no longer opens the map.

## 2.20.2
- Quest tracker: Blizzard's quest tracker is now reliably switched off while ours is on – it is put into a hidden frame, so the game can't show it again (in combat it is made invisible until combat ends). Also caught when the game builds its tracker later. Switching our tracker off brings Blizzard's back.

## 2.20.1
- Quest tracker: a click on an objective or on "Quest Complete!" opens the map at the quest – on clients with map and quest log in one window with the quest selected, otherwise the map of the quest's place (with Questie installed it marks quest givers and goals there).

## 2.20.0
- New: Quest tracker (Quests). All quests of your log, grouped by place like the quest log (zone, dungeon, class, city – the current zone first), with level, dungeon/raid/elite tag, objectives and "Quest Complete!". Quests that need an item get its button in front – one click uses it (with count and cooldown). Places folded in the quest log are read too. Click a place or quest to fold it, Shift-click to link the quest in the chat, right-click to hide a quest; click the title to fold all, Alt + drag to move it. Blizzard's tracker is hidden while it is on (switchable).

## 2.19.4
- Chat: on clients with protected ("secret") chat values the chat windows' AddMessage is no longer replaced, and the chat filters are taken out inside instances – prevents errors in battlegrounds.

## 2.19.3
- Chat: "Copy character name" (and other entries) in the menu of a name in the chat no longer fail. Blizzard's link handling is not replaced any more for our web links (that tainted every click on a link); web links now use the game's own link type for addons.

## 2.19.2
- Info bar: clicking durability, coordinates or guild no longer opens the window from our code (on the newer client that tainted the character window and gave an error about a "secret number value"); the segment clicks the game's own button of the micro menu instead. While in combat the bar only updates its texts and lays itself out again afterwards.

## 2.19.1
- Info bar: the ammunition segment shows only for hunters, warriors and rogues with a bow, gun or crossbow in the ranged slot (it showed for a paladin too). The slots are now asked from the game by name.

## 2.19.0
- Info bar: new segment "Reagents" – the reagents your class needs for its spells with how many you carry (0 in red), from the level the spell is learnt; of druid seeds, priest candles and the like only the one of your current rank. Hover for the names.
- Info bar: new segment "Ammunition" – how much of the equipped ammunition you carry (red under 200, yellow under 500); shown only with a bow, gun or crossbow or ammunition equipped.

## 2.18.0
- Bags: a hunter's quiver or ammo pouch (and other special bags such as soul bags) is no longer shown in the middle of the bags but as its own block underneath. "Free" counts only the bags that take any item.

## 2.17.0
- Auto accept: a hotkey switches accepting and turning in quests on and off, with a line in the chat. Set it on the page of the module (click the button, press the key; Esc removes it) or in the game's Key Bindings under AddOns.

## 2.16.0
- Auto accept: escort quests are no longer accepted for you – the escort starts at once, and in a group everyone should be ready first. They are recognised by their objectives (Escort …, Eskortiert …, Begleitet … sicher …); a chat line says so, and you accept it yourself. Switch: Quests → "Leave escort quests to me".

## 2.15.0
- First release on GitHub and WowUp Hub.
- Danger alarm: now the own version from AllInOneForever. Something on the ground is recognised by how it hurts, with own alarm sounds; no spell lists or sounds of the GTFO addon any more.
- Bags: no filter bar any more (Weapons & Armor, Consumables …); the search stays.
