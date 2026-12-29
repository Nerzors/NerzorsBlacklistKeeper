<div align="center">
<img src="https://media.nerzors.de/addons/nbk/nbk_banner_v1-1.en.webp" width="680" alt="Nerzors Blacklist Keeper"/>

<p>
  <a href="https://www.curseforge.com/wow/addons/nerzorsblacklistkeeper">
    <img src="https://img.shields.io/badge/CurseForge-1B1F2B?style=for-the-badge&logo=curseforge&logoColor=e04e14&labelColor=1B1F2B" alt="CurseForge"/>
  </a>
  <a href="https://www.curseforge.com/wow/addons/nerzorsblacklistkeeper">
    <img src="https://img.shields.io/badge/WoWUp-1B1F2B?style=for-the-badge&logoColor=A87CE8&labelColor=1B1F2B" alt="WoWUp"/>
  </a>
  <a href="https://addons.wago.io/addons/nerzorsblacklistkeeper">
    <img src="https://img.shields.io/badge/Wago.io-1B1F2B?style=for-the-badge&logoColor=A87CE8&labelColor=1B1F2B" alt="Wago.io"/>
  </a>
</p>

<p>
  <img src="https://cf.way2muchnoise.eu/1554935.svg?gameVersionTypeId=517" alt="CurseForge Downloads"/>
  <img src="https://img.shields.io/github/v/release/Nerzors/NerzorsBlacklistKeeper?style=flat-square&color=252669&labelColor=1B1F2B" alt="Latest Release"/>
  <img alt="downloads" src="https://img.shields.io/github/downloads/Nerzors/NerzorsBlacklistKeeper/total?style=flat&color=252669&labelColor=1B1F2B&label=total%20downloads" />
  <img src="https://img.shields.io/github/last-commit/Nerzors/NerzorsBlacklistKeeper?style=flat-square&color=A87CE8&labelColor=1B1F2B" alt="Last Commit"/>
  <img src="https://img.shields.io/github/issues/Nerzors/NerzorsBlacklistKeeper?style=flat-square&color=252669&labelColor=1B1F2B" alt="Open Issues"/>
  <img src="https://img.shields.io/github/stars/Nerzors/NerzorsBlacklistKeeper?style=flat-square&color=A87CE8&labelColor=1B1F2B" alt="Stars"/>
</p>

[Install](#installation) &nbsp;|&nbsp; [Features](#features) &nbsp;|&nbsp; [Modules](#modules) &nbsp;|&nbsp; [Commands](#slash-commands) &nbsp;|&nbsp; [Guide](https://blacklistkeeper.com/en/docs/getting-started) &nbsp;|&nbsp; [Changelog](https://github.com/Nerzors/NerzorsBlacklistKeeper/blob/HEAD/CHANGELOG.md)

</div>

> [!NOTE]
> **New in NBK 3.1:** the group finder on WoW: Forever, listed and remembered players marked in
> `/who`, Korean and Chinese, and a safe place for other addons in NBK:
> [patch notes](https://blacklistkeeper.com/en/patch-notes/v3-1-0).
> **Coming from NBK 2 or Core-Only?** There is nothing to do: at its first start NBK 3
> takes over your lists and settings by itself, and NBK 2's data stays as it was.
> Where your settings are now: [patch notes of 3.0](https://blacklistkeeper.com/en/patch-notes/v3-0-0).

> *"Trust is earned in dungeons and lost in one bad behavior."*

**Nerzors Blacklist Keeper (NBK)** is a modular addon for World of Warcraft that helps you
keep track of the players you never want to group with again... and the good ones too.

Keep your own blacklist with reasons and notes. NBK warns you when a listed player joins
your group or shows up in the group finder, puts the reason into the tooltip and mutes
their chat. A positive **Remember** list with star ratings and your recent groups sit right
beside it. Think of it as your own personal Codex of Allies and Adversaries, minus the
Light's judgment, plus a mute button.

---

| Property | Value |
|----------|-------|
| Author | Nerzors · [www.nerzors.de](https://www.nerzors.de) |
| Co-Author | Veplo (Discord: Veplo) - [Git](https://github.com/veplo-ops) - [cf](https://www.curseforge.com/members/veplo/projects) |
| Language | see [Languages](#languages) (follows your client, or pick one in the settings) |
| Game Version | Retail, Classic Era, Classic MoP and WoW: Forever |
| Versioning | semantic versioning - `3.0.1` for fixes, `3.1.0` for new features. The version is the same on every client. |

---

## Features

- **Blacklist** with your own reasons, notes, mute and class. Put whole **guilds** on it
  too. Add a player with a right-click on them in game, from the window or by command.
- **Player card** - reason, notes and every list a player is on, in one place. Players who
  rename keep their entry.
- **Start page** - your group (or the last one), your newest entries and whom you met again.
- **One search for all lists**, at the top of the main window.
- **Group warning** - one window for every listed player in your group, plus chat line and
  sound if you like.
- **Tooltip** - reason, note and stars right in the player's tooltip.
- **Muting** - hide the chat of muted players and decline their trades, invites and duels.
- **Ignore list** - the game's /ignore list in NBK, with date and reason from your
  blacklist, and the ignore lists of all your characters on one page.
- **Remember & groups** - remember good players with 1 to 5 stars, rate your group right in
  its row, and an optional question after a Mythic+ run (Retail). Your recent groups are
  kept, too.
- **Chat filter & messages** - a word filter, and a page that keeps what NBK hid from muted
  players.
- **Group finder** - marks groups with listed or remembered players on Retail and WoW: Forever,
  and warns when you apply or a listed player applies to your group (Retail).
- **/who list** - listed players in red, remembered ones in green.
- **Sharing** - send your blacklist and Remember list to your guild, group, friends or one
  player, over Battle.net too. Nothing changes without your click.
- **Statistics you can click** - a bar opens the blacklist with exactly these players.
- **Settings ordered by task**, with their own search. Rarely needed switches wait under
  "Expert options". **Undo** instead of "Are you sure?".
- **Introduction and tour** for new players, **streamer mode**, ready-made **macros**, a
  minimap icon and a data broker icon.
- **Five themes** - Aegis, Nerzors, Midnight, Forever∞ and ModernBlizz - and a window size
  from 80 to 130 %.

The whole guide with live demos: [blacklistkeeper.com/en/docs](https://blacklistkeeper.com/en/docs/getting-started).

---

## Installation

1. Install from one of the **official sources** listed in
   [`LICENSE.md`](LICENSE.md): GitHub Releases, CurseForge or Wago.io. The CurseForge app or
   WoWUp is the easiest way and keeps NBK up to date.
2. By hand: unpack so that each folder lands directly in your AddOns directory
   (`_retail_`, `_classic_era_`, `_classic_` or `_forever_` - the same files work in all):

   ```
   World of Warcraft/_retail_/Interface/AddOns/
   ├── NerzorsBlacklistKeeper                (core)
   ├── NerzorsBlacklistKeeper_Store          (required - keeps your data)
   ├── NerzorsBlacklistKeeper_People         (Remember & groups)
   ├── NerzorsBlacklistKeeper_Chat           (chat filter & messages)
   ├── NerzorsBlacklistKeeper_IgnoreManager  (ignore lists of all characters)
   ├── NerzorsBlacklistKeeper_GroupFinder    (group finder, Retail and WoW: Forever)
   ├── NerzorsBlacklistKeeper_Sync           (sharing)
   ├── NerzorsBlacklistKeeper_ChatFilters    ┐
   ├── NerzorsBlacklistKeeper_Recents        ├ data from NBK 2 - no code, for the takeover
   └── NerzorsBlacklistKeeper_RememberMe     ┘
   ```

   Updating by hand from NBK 2: delete every `NerzorsBlacklistKeeper*` folder first. Your
   data is not in there but in the game's `WTF` folder, and it stays.
3. Switch modules on and off **in NBK itself**: Settings > "Modules". That counts for every
   character, after one reload. `NerzorsBlacklistKeeper_Store` must always stay on.

---

## Modules

| Folder | What it adds | Required? |
| --- | --- | --- |
| `NerzorsBlacklistKeeper` | Core: blacklist and guilds, player card, warnings, tooltip, muting, ignore list, statistics, settings, slash commands. | **Yes** |
| `_Store` | Keeps your data. | **Yes** |
| `_People` | Remember & groups: star ratings, group rating, Mythic+ question *(Retail)*, recent groups. | Optional |
| `_Chat` | Chat filter & messages: word filter and message history of muted players. | Optional |
| `_IgnoreManager` | The ignore lists of all your characters, and tools for them. | Optional |
| `_GroupFinder` | Marks and warnings in the group finder. *(Retail and WoW: Forever)* | Optional |
| `_Sync` | Sharing with guild, group, friends and Battle.net friends. | Optional |
| `_ChatFilters`, `_Recents`, `_RememberMe` | Data from NBK 2: no code, they only keep the old data for the takeover. They can stay on. | - |

> **NBK Core-Only** gets no more updates. Install this addon instead: your list comes along,
> and you switch off the modules you don't need under Settings > "Modules".

---

## Coming from NBK 2?

At its first start NBK 3.0 takes over your blacklist, remembered players, recent groups,
messages and settings by itself, after a backup. The window "Your data from NBK 2" shows what
came. What lived in a module that was switched off in NBK 2 is named there, and "Switch on
and reload" fetches it. Later: Settings > "Data" > "Take over from NBK 2" or `/nbk takeover`.

The takeover only reads NBK 2's data, it never changes it. Where every setting of 2.5 is now:
[patch notes](https://blacklistkeeper.com/en/patch-notes/v3-0-0).

---

## External Modules

Addons by others:

| Module | Author | Purpose |
|--------|--------|---------|
| [tRP3_NBK](https://github.com/Nerzors/tRP3_NBK) | Veplo | Total RP 3 integration - surfaces blacklist status inside TRP3 profiles |

**For addon developers:** NBK comes with `LibNBKApi-1.0` for Plater scripts, WeakAuras or
your own UI. It reads the lists and reports changes. Since NBK 3.1 (`NBKApi.VERSION >= 3`) your
addon can also show a page of its own in NBK's settings and, when the player allows it, put
players on the blacklist. It can only add, never change or remove. Guide with examples:
[for developers](https://blacklistkeeper.com/en/docs/developers).

```lua
local NBKApi = LibStub and LibStub("LibNBKApi-1.0", true)
if NBKApi and NBKApi:IsUnitBlacklisted("mouseover") then
    -- ...
end
```

---

## Languages

The language follows your game client, or pick one under Settings > "Look" > "Language".

| Locale | Status |
|--------|--------|
| English (`enUS`) | Full |
| Deutsch (`deDE`) | Full |
| Italian (`itIT`) | Community review |
| French (`frFR`) | Full |
| Portuguese (`ptBR`) | Community review |
| Spanish (Latin America) (`esMX`) | Full |
| Spanish (Spain) (`esES`) | Full |
| Russian (`ruRU`) | Community review |
| Korean (`koKR`) | Community review |
| Chinese, simplified (`zhCN`) | Community review |
| Chinese, traditional (`zhTW`) | Community review |
| Other locales | Fall back to English |

*Community review* means the translation is complete but hasn't been proofread by a native
speaker yet - corrections are very welcome. The "What's new?" release notes stay in English
and German.

---

## Slash commands

| Command | Action |
| --- | --- |
| `/nbk` | Open and close the main window |
| `/nbk settings` | Open the settings (also `/nbk config`) |
| `/nbk add <name[-realm]> [reason]` | Add a player |
| `/nbk remove <name[-realm]>` | Remove a player |
| `/nbk undo` | Bring back the player you removed last |
| `/nbk check <name[-realm]>` | Check whether a player is listed |
| `/nbk target add [reason]` | Add your target (opens its card if it is listed already) |
| `/nbk target remember [1-5]` | Remember your target *(requires `_People`)* |
| `/nbk guild add <guild[-realm]> [reason]` | Put a guild on the blacklist |
| `/nbk rate` | Rate your group *(requires `_People`)* |
| `/nbk share guild` | Send your list to your guild, likewise `party`, `raid` or a name *(requires `_Sync`)* |
| `/nbk streamer` | Streamer mode on and off |
| `/nbk news` | Reopen the "What's new?" window |
| `/nbk takeover` | Take NBK 2's data over again (only what is missing) |
| `/nbk report` | A bug report to copy, without names of players |

`/blacklistkeeper` works as a long-form alias for `/nbk`. All commands and the macros:
[commands and macros](https://blacklistkeeper.com/en/docs/commands).

---

## Sharing

With the `_Sync` module NBK sends entries straight to other NBK users over the game's addon
channel - no server in between. NBK 2 and NBK 3 understand each other.

- Only entries marked "May be shared" leave your game. Private entries stay with you.
- A whole list opens a preview first; you see what is new and decide. Under "Receive from"
  you choose from whom NBK takes anything at all.
- **Share automatically** (opt-in) sends every new entry right away to your guild, friends
  online or certain characters.
- **Battle.net**: with Battle.net friends who play the same game right now, sharing reaches
  other realms and the other faction too.

> Note: the game only delivers addon whispers when you are in touch: friends, guild, group or
> after a normal whisper. Your guild is the most reliable way.

---

## Embedded Libraries

-   [LibStub](https://www.wowace.com/projects/libstub)
-   [CallbackHandler-1.0](https://www.wowace.com/projects/callbackhandler)
-   [LibDeflate](https://github.com/SafeteeWoW/LibDeflate)
-   [LibDataBroker-1.1](https://github.com/tekkub/libdatabroker-1-1)
-   NerzorsUILib-2.0 (NBK's own interface library)

Libraries retain their original licenses.

---

## Support

| Platform | Link |
|----------|------|
| 🧭 Addon Website | [blacklistkeeper.com](https://blacklistkeeper.com/en/) |
| 📖 Guide | [blacklistkeeper.com/en/docs](https://blacklistkeeper.com/en/docs/getting-started) |
| 💬 Feedback | [blacklistkeeper.com/en/feedback](https://blacklistkeeper.com/en/feedback) |
| 🐞 Bug Tracker | [Known bugs](https://blacklistkeeper.com/en/bugs) · [Report a bug](https://blacklistkeeper.com/en/bugs/report) |
| 🌐 Website | [www.nerzors.de](https://www.nerzors.de/en/) |
| 🐛 Issues | [GitHub Issues](https://github.com/Nerzors/NerzorsBlacklistKeeper/issues) |
| 📬 Addon Mail | [nbk.addon@nerzors.de](mailto:nbk.addon@nerzors.de) |
| ✉️ General Contact | [dev@nerzors.de](mailto:dev@nerzors.de) |

<div align="center">
<sub>Created with 🩸&♥️ by Nerzors & Veplo | because someone has to remember who pulled without asking.</sub>
</div>