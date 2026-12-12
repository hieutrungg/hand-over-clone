# HANDS OVER gameplay research report

**Checked December 9, 2026.** The strongest numerical findings are **three default lives in Doll Machine** after the November 25 patch, and a launch-era community report of **usually six clicks per Glove Mode turn**, with **+3 for Pressure** and **−3 for Relief**. The patch confirms the Doll Machine value. The Glove Mode values come from a community transcription and remain unverified against the current build. [CONFIRMED + November 25 patch][nov25] [UNVERIFIED] [Launch card guide][launch-cards]

A **CONFIRMED** tag identifies what the linked source establishes for the stated version or scope. The card table preserves the requested English names and gives demo aliases where the sources differ. I checked public descriptions and listings. The gameplay video player was unavailable for frame-by-frame verification.

## Steam app IDs and versions

| App ID | Finding |
|---|---|
| **4661070** | ArtDock’s Windows Early Access release, launched **November 13, 2026**. The English `appdetails` endpoint returned `success: true` and identifies this app as the game. [CONFIRMED + Steam store][store] [CONFIRMED + Steam API][api] |
| **4787260** | The closed playtest app. Its store URL redirects to **4661070**, and SteamDB identifies it as a disabled beta linked to the full game. [CONFIRMED + Playtest store URL][playtest-store] [CONFIRMED + SteamDB playtest record][playtest-db] |
| **4787260 API** | The requested English endpoint yielded no accessible payload. [UNVERIFIED] [Attempted Steam API endpoint][playtest-api] |
| **5224010** | The separately numbered demo, released **October 15, 2026**. The demo material below is scoped to that edition. [CONFIRMED + SteamDB demo record][demo-db] |

## 1. Round and match structure

| Detail | Finding |
|---|---|
| Player count | ArtDock confirms **up to five** per Early Access match. The demo guide and a launch-era community guide give a **two-player minimum**. [CONFIRMED + Steam store][store] [CONFIRMED + Demo guide’s two-player rule][demo-rules] [Launch-era Steam guide][strategy] |
| Objective | The last player remaining at the table wins. [CONFIRMED + Steam API description][api] |
| Turns | The demo guide says the machine randomly selects the first player. On a normal Jaw turn, a safe press passes play to another player. A losing press costs one life or hand in the guide’s terminology. [CONFIRMED + Demo turn guide][demo-rules] |
| Hands and elimination | A failed move can cost a hand or knock a player out of a round. ArtDock clarified that a player can continue after losing a hand. A fan guide describes one-handed play and a two-life limb system, but I found no primary source establishing the exact starting total or elimination threshold for Jaw. [CONFIRMED + Steam store][store] [CONFIRMED + ArtDock’s October demo announcement][oct-demo] [UNVERIFIED] [Fan guide’s limb rules][trials] |
| Doll Machine lives | **Three lives by default** after November 25, with health modifiers available. [CONFIRMED + November 25 patch][nov25] |
| Round count, timer, ties | Fixed or maximum round count, numeric turn timer, timeout resolution, simultaneous final eliminations, and tie handling. [UNVERIFIED] |

## 2. Devices, buttons, and mines

| Device or rule | Finding |
|---|---|
| **Jaw Machine** | A Crocodile Dentist-style device. Players press teeth one at a time, and ArtDock’s basic example has one losing tooth. The demo card catalogue describes some turns with more than one trapped button. [CONFIRMED + Steam store][store] [CONFIRMED + Official reveal description][reveal] [CONFIRMED + Demo card catalogue][demo-cards] |
| Jaw mine changes | **Sabotage** adds a trapped button for the current round. **Removal** removes one while preserving the last mine. **Cleanse** clears negative effects while leaving trapped buttons in place. [CONFIRMED + Demo card catalogue][demo-cards] |
| Jaw device counts | Total buttons, baseline mine count by difficulty, placement rules, and any automatic increase in mines from round to round. The store’s one-tooth example is the only baseline example I could verify. [UNVERIFIED] [Steam store][store] |
| **Box Machine** | A handle-operated pressure game. ArtDock documents pressure progression by difficulty. The reveal describes a Pie Face-style challenge, and launch coverage describes a spiked glove as its penalty. [CONFIRMED + November 25 patch][nov25] [CONFIRMED + Official reveal description][reveal] [CONFIRMED + Automaton reveal coverage][automaton] |
| **Doll Machine** | A reaction-based mode with difficulty and health modifiers. The November 25 patch increased the early-round timing grace period. [CONFIRMED + November 25 patch][nov25] |
| **SIMON-like challenge** | The official reveal describes **memory challenges**. The exact input sequence, lights or buttons, scoring, and whether the teased memory game is the released Doll Machine remain open. [CONFIRMED + Official reveal description][reveal] [UNVERIFIED] |
| **Buzz Wire** | Guide a ring along a wire while avoiding contact. ArtDock says the mode has multiple puzzles and difficulty modifiers. It was added November 25. [CONFIRMED + November 25 patch][nov25] |
| Other devices | A fan wiki describes a separate five-finger fillet trial. Its cited screenshot shows imagery, and I found no official mode listing or rules for a separately playable trial. [UNVERIFIED] [Fan device catalogue][trials] |

## 3. Influence Cards

ArtDock confirms that Influence Cards can change the odds, protect players, sabotage opponents, and trigger events. The demo guide describes a card allocation at the start of each round and says cards are played on your own turn before pressing a button. **Keep** retains leftover cards and refills the hand. **Replace** exchanges the hand for a fresh set. Exact deal size, hand limit, copies per card, rarity tiers, and general draw weights remain unverified. [CONFIRMED + Steam store][store] [CONFIRMED + Demo turn guide][demo-rules] [UNVERIFIED]

The November 15–16 Steam guide says it took its information from the game files and lists **26 card types**, matching the 20 standard and six Glove entries below. This establishes the scope of that catalogue. Availability by mode and completeness after later patches remain open. [CONFIRMED + Launch card guide][launch-cards] [UNVERIFIED]

| Card | Published effect and evidence |
|---|---|
| **Mimic** | Copies the last card played by a previous player. With no prior card it is spent without effect. Another Mimic is ineligible. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Steal** | Takes one random card from a random opponent. It has no effect if opponents have no cards left. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Reset** | Resets turn order and randomly chooses the active player. The caster is eligible. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Shuffle** (*Redraw* in the demo catalogue) | Replaces every opponent’s cards with random cards. The launch guide specifies that each opponent keeps the same card count. [CONFIRMED + Demo card catalogue][demo-cards] [CONFIRMED + Launch card guide][launch-cards] |
| **Event** | Triggers a random event. Outcomes range from harmless to fatal, and the caster can be affected. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Scan** | Privately reveals the status of one random button until your turn ends. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Hint** | Privately reveals one trapped button until your turn ends. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Double Turn** (*Double*) | The next player must press twice during their turn. Applies for one turn and does not stack. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Cleanse** | Clears negative effects. Trapped buttons remain in play. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Pass** | Ends your turn immediately. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Silence** | Blocks the next player’s card use during their turn, with **Cleanse** as the exception. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Rescue** (*Save*) | If the next press hits a trapped button while the one-turn effect is active, the machine jams and the round ends. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Sabotage** | Adds one trapped button after your turn. Added mines expire when the round ends. [CONFIRMED + Launch card guide][launch-cards] [Demo card catalogue][demo-cards] |
| **Mix-Up** (*Shuffle*) | Described as repositioning buttons without changing their states. Both catalogues also say unpressed buttons stay in place, leaving the exact set of buttons that moves unclear. [CONFIRMED + Published demo wording][demo-cards] [UNVERIFIED] |
| **Reverse** | Reverses the machine’s direction after your turn ends. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Trap** | Gives the next player a chance to lose a hand on a safe press. Applies for one turn and does not stack. The demo catalogue says **20%**. The launch guide instead shows `{0}%` and says **20% is added to the base chance**. The exact Early Access base chance and final formula remain open. [CONFIRMED + Demo card catalogue][demo-cards] [CONFIRMED + Launch guide wording][launch-cards] [UNVERIFIED] |
| **Removal** (*Purify*) | Removes one mine when two or more remain. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Return** | Puts the next card you play back in your hand. Return itself and Event are ineligible. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Bound** (*Leashed*) | Prevents the next player from skipping their turn and disables their skip cards while active. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Replacement** (*Swap*) | Spends itself and replaces every other card in your hand with a random card. [CONFIRMED + Demo card catalogue][demo-cards] |
| **Pressure** | Reportedly adds **3** required clicks for one turn. It does not stack. [UNVERIFIED] [Launch card guide][launch-cards] |
| **Relief** | Reportedly subtracts **3** required clicks. Reaching zero immediately passes play to the next player. [UNVERIFIED] [Launch card guide][launch-cards] |
| **Heal** | The launch guide says it restores **one life** immediately. The November 25 patch confirms the Healing Card can no longer be drawn at full health and is now less common than Event in Box Machine. The one-life value remains community-sourced. [UNVERIFIED] [Launch card guide][launch-cards] [CONFIRMED + November 25 draw rules][nov25] |
| **Weaken** | Reportedly lowers the machine’s tension and trigger risk immediately. The effect carries across the turn handoff. [UNVERIFIED] [Launch card guide][launch-cards] |
| **Strengthen** | Reportedly raises tension and trigger risk starting at the turn handoff and lasting through the round. [UNVERIFIED] [Launch card guide][launch-cards] |
| **Transfer** | Reportedly adds the clicks you already made this turn to the next player’s required click count. [UNVERIFIED] [Launch card guide][launch-cards] |

## 4. Glove Mode core rules

- **Confirmed Box Machine rules.** Players turn a handle, and pressure progression varies by difficulty. Since November 25, right-click turns the handle faster. The official reveal presents the broader challenge as a dangerous take on Pie Face. [CONFIRMED + November 25 patch][nov25] [CONFIRMED + Official reveal description][reveal]
- **Reported Glove Mode rules.** The launch guide’s Glove section describes a turn with **usually six required clicks**, modified by cards, and a tension level that affects the risk of triggering the machine. This fits the Box Machine description, although the sources use different names. [UNVERIFIED] [Launch card guide][launch-cards] [English card guide][english-cards]
- **Still open.** Starting health, exact pressure gained per click, trigger threshold or probability curve, what the failure costs, reset behavior, and how click counts vary by difficulty. [UNVERIFIED]

## 5. Eliminated players and ghosts

- ArtDock’s November 12 roadmap says it was exploring activities for eliminated players. The November 25 patch also lists ghost improvements as future work. [CONFIRMED + ArtDock roadmap][roadmap] [CONFIRMED + November 25 patch][nov25]
- A fan wiki reports that eliminated players remain seated as translucent spectators who can watch and use hand emotes. I could not verify which ghost actions, if any, directly affect surviving players, cards, machines, or the result. [UNVERIFIED] [Fan guide’s spectator description][trials]

## 6. Locations, characters, events, and patches

| Item | Finding |
|---|---|
| Rooms | Steam describes dark rooms centered on a shared table. The date-reveal trailer shows a barn setting. ArtDock added a location inspired by the film *Signs* on November 25. The full selectable room list and the new location’s in-game name remain unverified. [CONFIRMED + Steam store][store] [CONFIRMED + Trailer coverage with timestamps][gamebrief] [CONFIRMED + November 25 patch][nov25] |
| Characters | ArtDock names **Lucas, Garb, and Lisa** as recipients of new skins. The full playable roster, unlock conditions, and character-specific gameplay effects remain unverified. [CONFIRMED + November 25 patch][nov25] |
| Event outcomes | The launch guide reports three outcomes: a random player is shot, spiders crawl on the group without damage, or an infant attacks a random player who can escape by rapidly pressing **F**. I found no official event table, exact selection weights, or current-build confirmation of all three outcomes. [UNVERIFIED] [Launch card guide][launch-cards] [English card guide][english-cards] |
| **November 25** | Added **Buzz Wire**, the *Signs*-inspired location, and skins for Lucas, Garb, and Lisa. Box pressure now builds faster on Easy and slower on Hard than before. The patch also changed Box healing draws and handle input, and rebalanced Doll Machine with health and difficulty modifiers and more early-round reaction grace. [CONFIRMED + November 25 patch][nov25] |
| **November 26** | Returned the cat, expanded its animations from **one to three**, and added Kazakh. Any gameplay effect from interacting with the cat remains unverified. [CONFIRMED + November 26 patch][cat] |
| **November 27** | Fixed a freeze that could occur in the settings menu. [CONFIRMED + November 27 hotfix][hotfix] |
| Roadmap | ArtDock listed more modes, locations, characters, antagonists, skins, emotes, cards, modifiers, events, and ghost activities as Early Access plans. The November 25 post specifically mentions future Jaw and Box cards. [CONFIRMED + ArtDock roadmap][roadmap] [CONFIRMED + November 25 patch][nov25] |

## 7. Networking and cheating protections

- **Online play and roles.** Steam lists online PvP and online co-op. ArtDock distinguishes **host** and **client** in its demo bug-report instructions. The demo guide says guests select **Ready** and the host selects **Start** once everyone is ready. [CONFIRMED + Steam store][store] [CONFIRMED + ArtDock developer reply][host-reply] [CONFIRMED + Demo lobby guide][demo-rules]
- **Private lobby codes and voice.** A fan guide reports a **six-character uppercase alphanumeric room code** displayed at the upper right, public matchmaking, and spatial voice chat. I found no build-specific primary source verifying the exact code format or voice range. [UNVERIFIED] [Fan lobby guide][lobby]
- **Network authority and anti-cheat.** I found no published architecture covering host authority, dedicated servers or relays, host migration, reconnects, or state validation. The Steam listing and API disclosed no named anti-cheat in the records I checked. The actual protections remain unknown. [UNVERIFIED] [Steam store][store] [Steam API][api]

[store]: https://store.steampowered.com/app/4661070/
[api]: https://store.steampowered.com/api/appdetails?appids=4661070&l=english
[playtest-store]: https://store.steampowered.com/app/4787260/
[playtest-db]: https://steamdb.info/app/4787260/
[playtest-api]: https://store.steampowered.com/api/appdetails?appids=4787260&l=english
[demo-db]: https://steamdb.info/app/5224010/
[oct-demo]: https://steamcommunity.com/games/4661070/announcements/detail/686393161428238550
[demo-rules]: https://indietome.com/games/hands-over/guide/
[demo-cards]: https://indietome.com/games/hands-over/cards/
[launch-cards]: https://steamcommunity.com/sharedfiles/filedetails/?id=3840583674
[english-cards]: https://kosgames.com/hands-over-all-card-effects-guide-58050/
[strategy]: https://steamcommunity.com/sharedfiles/filedetails/?id=3840864783
[reveal]: https://open.video/@ign/v/hands-over-official-announcement-trailer
[automaton]: https://automaton-media.com/articles/newsjp/20260525-444952/
[gamebrief]: https://www.gamebrief.net/blog/hands-over-demo-next-fest-2026
[nov25]: https://steamcommunity.com/games/4661070/announcements/detail/703286102818029624
[cat]: https://steamcommunity.com/games/4661070/announcements/detail/703286102818030735
[hotfix]: https://steamcommunity.com/games/4661070/announcements/detail/703286102818031277
[roadmap]: https://store.steampowered.com/news/app/4661070/view/695403626868244547?l=ukrainian
[trials]: https://hands-over.wiki/tabletop-trials/
[lobby]: https://hands-over.wiki/coop-lobby/
[host-reply]: https://steamcommunity.com/profiles/76561198085051901/recommended/5224010/

## Searched for but could not verify

- [UNVERIFIED] The `4787260` API payload and a separate public rules page for the closed playtest.
- [UNVERIFIED] Round limits, numeric turn timers and timeout behavior, ties, and starting hands or lives in Jaw and Box.
- [UNVERIFIED] Exact Jaw button and starting mine counts, round-by-round mine scaling, and the SIMON-style sequence rules.
- [UNVERIFIED] Cards dealt per round, hand limit, copies per card, rarity tiers and draw weights, the current complete card pool, and the exact Trap base chance.
- [UNVERIFIED] Current-build Glove click counts, pressure and trigger formulas, complete failure rules, and actions that let ghosts alter the outcome.
- [UNVERIFIED] A full map, character, modifier, and Event roster, plus the official lobby-code specification, network authority model, and anti-cheat implementation.
- [UNVERIFIED] Additional gameplay rules from public Discord, X, itch.io, Reddit, or YouTube gameplay descriptions. ArtDock’s Discord invite and subreddit were accessible. The public trailer descriptions corroborated device inspiration, but the indexed gameplay listings supplied no frame-level verification of exact counts. [ArtDock Discord](https://discord.com/invite/artdock) · [ArtDock subreddit](https://www.reddit.com/r/artdock/) · [Steam community gameplay videos](https://steamcommunity.com/app/4661070/videos/)