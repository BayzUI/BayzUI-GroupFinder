# BayzUI - Group Finder

채팅에 올라온 파티 모집 글을 던전별로 모아 보여 주고, 모집 글을 쉽게 써서 보낼 수 있게 돕는 애드온입니다.
Collects group posts from chat by dungeon and helps you write and send your own.

- 명령어 / Commands: `/bzgf`, `/파티찾기`, `/bayzuigroupfinder` (`/bzgf 설정` · `/bzgf config`, `/bzgf 모집` · `/bzgf post`)

## 한국어

![모집 글 쓰기](https://raw.githubusercontent.com/BayzUI/BayzUI-GroupFinder/main/docs/images/ui_ko.png)

![설정창](https://raw.githubusercontent.com/BayzUI/BayzUI-GroupFinder/main/docs/images/settings_ko.png)

> 실제 게임 화면입니다(WoW Forever, 한국어 클라이언트). 캐릭터 · 다른 플레이어 이름과 채팅 내용은 가렸습니다.

### 파티 찾기
- 채팅 채널(공개·파티찾기·거래 등), 일반 대화·외치기, 길드 대화(선택)에서 파티 모집 글을 자동으로 모읍니다.
- 서버 파티찾기 채널에는 접속할 때마다 한 번 자동으로 들어갑니다. 공개·거래 같은 기본 채널의 번호는 밀어내지 않습니다(공개 채널이 없을 때도 1번은 비워 둡니다). 직접 나가면 다음 접속까지 다시 들어가지 않으며, 창 오른쪽 위의 "파티찾기 채널 입장" 버튼으로 언제든 다시 들어갈 수 있습니다.
- 설정에 적어 둔 채널에도 보이지 않게 들어가 글을 모읍니다(채팅창에는 표시되지 않음).
- 던전별로 나눠 보여 주고, 지금 레벨에 맞는 던전은 레벨 범위를 민트색으로 표시합니다. `내 레벨 추천`에서 한 번에 볼 수 있습니다.
- 목록은 구분·던전·포지션·인원·레벨·시간 칸으로 나뉘고, 글마다 구인/구직/버스, 필요한 역할(탱·힐·딜), 인원, 레벨, 올린 시간이 표시됩니다.
- 같은 사람이 다시 올리면 새 글로 바뀌고, 정해진 시간(기본 10분, 3~30분)이 지나면 사라집니다.
- 글을 클릭하면 귓속말, 구직 글에는 초대 버튼이 있습니다. Alt+클릭으로 그 사람 글을 숨깁니다(설정에서 되돌리기).
- 검색과 필터: 구인·구직, 버스 숨기기, 내 레벨만.
- `딜 구함` 칩: 왼쪽 클릭으로 켜고 끄고, 오른쪽 클릭으로 내 역할을 탱 → 힐 → 딜로 바꿉니다. 켜면 내 역할을 구하는 모집 글만 보입니다(역할이 적히지 않은 글은 그대로).

### 모집 글 쓰기
- 모집 방식, 던전, 역할, 인원, 메모를 고르면 글을 만들어 줍니다. 보내기 전에 직접 고칠 수 있습니다.
- 보낼 곳(채널·일반 대화·외치기·길드)을 여러 곳 골라 버튼 한 번으로 모두에게 보냅니다. 도배 방지를 위해 30초에 한 번까지 보낼 수 있습니다.
- **링크 넣기**: 이 창이 열려 있으면 퀘스트 로그·추적기의 퀘스트나 아이템을 Shift+클릭해 메모나 보낼 글의 커서 자리에 링크를 넣습니다(채팅 입력창과 같은 방식). '퀘스트 링크' 버튼으로 퀘스트 목록에서 골라 넣을 수도 있습니다.
- **반복 알림**: 모집 글을 보낸 뒤 정한 간격이 지나면 '다시 올리기' 버튼과 짧은 소리로 알려 줍니다. 채팅 글은 게임 규칙상 직접 눌러야 보낼 수 있어 자동으로 올리지는 않습니다(단축키 지원). 파티가 차거나 10번 올리면 멈춥니다.

### 알림
- 목록에서 던전을 오른쪽 클릭하면(별 표시) 그 던전의 새 글이 올라올 때 알려 줍니다.
- 설정에서 내 레벨 던전의 새 구인 글 알림과 알림 소리를 켤 수 있습니다.
- 전투 중에 온 알림은 전투가 끝난 뒤 채팅에 표시합니다(아직 남아 있는 글만, 최근 3개까지).

### 못 본 귓속말
- 받은 귓속말을 보낸 사람·받은 시각·내용 전체와 함께 이 PC에 보관합니다. `/reload`나 재접속 뒤에도 남습니다.
- 안 읽은 귓속말이 있으면 화면 왼쪽 아래에 `귓속말 (숫자)` 배지가 뜹니다. 누르면 목록이 열리고, 귓속말을 누르면 답장할 수 있습니다. `/bzgf whisper` 또는 `/파티찾기 귓속말`로도 엽니다.
- 최대 200개를 30일 동안 보관합니다. `모두 지우기`로 지우고, 설정에서 보관을 끌 수 있습니다.

### 인사·감사
- **파티에 들어가면 자기소개 하기**(기본 켬): 다른 사람의 파티에 들어가면 파티 채팅에 레벨·특성·직업을 소개합니다. 예: `안녕하세요! 16렙 야성 드루이드입니다.` (특성 이름은 BayzUI - Tooltip이 설치되어 있을 때 붙고, 없으면 직업만 소개합니다)
- **새 파티원에게 환영 인사 하기**(기본 켬): 내 파티에 새 사람이 들어오면(내가 초대해 파티가 만들어질 때 포함) 이름과 성을 불러 인사합니다. 예: `바람결 은빛숲님 어서 오세요, 반갑습니다!` 여러 명이 함께 들어오면 `바람결 은빛숲님, 별빛노래 달무리님 어서 오세요, 반갑습니다!`처럼 한 번에 보냅니다.
- 파티에서만 보내고 공격대에서는 보내지 않습니다. 전투 중이라 채팅을 보낼 수 없으면 잠시 기다렸다가 보냅니다.
- 접속하거나 `/reload`한 뒤에는 이미 있던 파티원에게 다시 인사하지 않습니다.
- **파티 밖 사람이 버프를 주면 /감사 하기**(새로 설치하면 기본 끔): 파티·공격대가 아닌 플레이어가 버프를 걸어 주면 그 사람에게 감사 감정표현을 합니다. 같은 사람에게는 5분에 한 번, 전투 중과 던전 안에서는 하지 않습니다. 버프를 건 사람을 게임이 알려 줄 때(대상·마우스를 올린 사람·보이는 이름표)는 그 사람을 부르고, 모를 때는 대상이 없을 때만 이름 없이 감사합니다.
- 설정창의 **인사·감사** 구역에서 각각 끌 수 있습니다.

<!-- bayzui-pad-share -->
### 게임패드
- 게임패드 UI를 켜면 BayzUI 창을 패드로 다룰 수 있습니다. 방향키로 이동, A(✕)로 누르기, X(□)로 오른쪽 클릭, LB/RB로 스크롤, B(○)로 닫기입니다. 창 아래에 연결된 패드 모양으로 키 안내가 나옵니다.
- 블리자드 창이 열려 있지 않을 때 **보기(Back) / Create 버튼**을 누르면 화면의 BayzUI 프레임(유틸리티 바, 퀘스트 목록 등)으로 이동합니다. 다시 누르거나 B를 누르면 돌아갑니다.
- 다른 버튼을 쓰려면 설정 > 단축키 > 애드온 > BayzUI > "게임패드: BayzUI 창으로 이동/돌아가기"에 지정합니다(BayzUI-MapFinder가 설치돼 있을 때).

### 기록 공유
- 모든 BayzUI 애드온이 함께 쓰는 기록 공유가 **기본으로 켜져 있습니다**. 직접 확인한 퀘스트 NPC, 희귀 몬스터 목격, 아이템 드롭, 채집 위치를 다른 BayzUI 사용자와 나눕니다.
- `/bzshare` 또는 `/공유`: `on` / `off` 켜기·끄기, `channel on` / `channel off` 서버 채널 사용, `status` 현재 상태와 기록 수.
- 같은 기록을 되풀이해 보내지 않고, 상대에게 없는 기록만 주고받습니다. `/bzshare` 창의 사람 탭에서 상대가 쓰는 공유 버전과 BayzUI 애드온 버전을 볼 수 있습니다.

## English

![Writing a post](https://raw.githubusercontent.com/BayzUI/BayzUI-GroupFinder/main/docs/images/ui_en.png)

![Settings window](https://raw.githubusercontent.com/BayzUI/BayzUI-GroupFinder/main/docs/images/settings_en.png)

> In-game screenshots with the addon set to English. The game client is Korean, so game text such as zone, item and spell names stays Korean. Character and player names and chat text are blurred.

### Find Group
- Collects group posts from chat channels (General, LFG, Trade, ...), Say/Yell and, optionally, guild chat.
- Joins the server's LFG channel once per login without pushing General, Trade and other channels off their numbers (number 1 stays free for General even when General is not in). If you leave it, it stays left until your next login; the "Join LFG channel" button at the top right of the window joins it again at any time.
- Also joins the channels you list in the settings in the background (hidden from your chat windows).
- Sorted by dungeon; level ranges that suit you are highlighted in mint, and `For My Level` shows them all at once.
- The list has type, dungeon, role, size, level and time columns: each post shows LFM/LFG/boost, roles needed, group size, level and age.
- A player's newer post replaces the older one; posts expire after 10 minutes (3–30, adjustable).
- Click a post to whisper; LFG posts have an Invite button. Alt+Click hides that player (undo in the settings).
- Search and filters: LFM/LFG, hide boosts, my level only.
- `Need DPS` chip: left-click turns it on/off, right-click cycles your role Tank → Heal → DPS. When on, only groups that need your role are shown (posts that name no role still show).

### Write Post
- Pick the post type, dungeon, roles, group size and a note to build the message; edit it freely before sending.
- Pick one or more places to send to (channels, Say, Yell, Guild) and post to all of them with one click (at most once every 30 seconds).
- **Links**: while this window is open, Shift+click a quest (quest log, tracker) or an item to put its link at the cursor of the note or message, just like the chat box. The 'Quest link' button also picks one from your quest log.
- **Repost reminder**: after you post, a 'Post again' button and a short sound remind you when the chosen interval has passed. Game rules need a click or key press to send chat, so it never posts by itself (a key binding is available). It stops when the group is full or after 10 posts.

### Alerts
- Right-click a dungeon in the list (star) to be alerted about its new posts.
- Optionally get alerts, with sound, for new LFM posts for your level.
- Alerts that arrive in combat are printed after the fight (only posts that are still listed, the latest 3 at most).

### Missed whispers
- Keeps the whispers you receive on this PC with sender, time and full text. They stay after `/reload` and logging out.
- Unread whispers show a `Whispers (n)` badge at the bottom left. Click it for the list, and click a whisper to reply. `/bzgf whisper` opens it too.
- Keeps up to 200 whispers for 30 days. `Delete all` clears them, and saving can be turned off in the settings.

### Greetings & thanks
- **Introduce myself when I join a party** (on by default): when you join someone's party, your level, talent tree and class go to party chat, e.g. `Hello! Level 16 Feral Combat Druid here.` (the talent tree is added when BayzUI - Tooltip is installed; otherwise just the class).
- **Welcome new party members** (on by default): when someone joins your party (including when your invite starts a new party), greets them by full name, e.g. `Welcome, Windrift Ashvale! Nice to meet you!`. Several people joining together get one line: `Welcome, Windrift Ashvale, Starsong Moonhollow! Nice to meet you!`.
- Parties only, never in a raid. If chat is locked in combat, the line waits a little.
- After logging in or `/reload`, members already in your party are not greeted again.
- **/thank players outside my group who buff me** (off by default on new installs): when a player who is not in your party or raid buffs you, you /thank them. Once per player every 5 minutes, never in combat or in dungeons. When the game tells who cast it (your target, the player under the mouse, a shown name plate), they are named; otherwise the thanks goes out without a name, and only while nothing is targeted.
- Each can be turned off in the **Greetings & thanks** section of the settings.

### Gamepad
- With the gamepad UI on, BayzUI windows work with a gamepad: D-pad to move, A (✕) to press, X (□) for right-click, LB/RB to scroll, B (○) to close. A key guide in your pad's button style shows under the window.
- With no game window open, press **View (Back) / Create** to move to the BayzUI frames on screen (Utility Bar, quest list and more). Press it again or B to go back.
- To use another button, set Key Bindings > AddOns > BayzUI > "Gamepad: move to / leave the BayzUI frames" (with BayzUI-MapFinder installed).

### Record sharing
- Record sharing, used by all BayzUI addons, is **on by default**. Quest NPCs, rare monster sightings, item drops and gathering spots you have seen yourself are shared with other BayzUI users.
- `/bzshare`: `on` / `off` to turn it on or off, `channel on` / `channel off` for the server channel, `status` for the current state and record counts.
- Records are not sent again and again: players exchange only what the other side does not have yet. The Players tab of the `/bzshare` window shows each player's sharing version and BayzUI addon versions.

---

## Support / 후원

If you find this addon useful, you can support its development.

애드온이 도움이 되셨다면 개발 후원으로 응원해 주세요.

[Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

<a href="https://buymeacoffee.com/qqhrqqhr2"><img src="docs/images/bmc_qr.png" alt="Buy Me a Coffee 후원 QR 코드" width="220" /></a>

---

## License / 라이선스

- **Code:** GNU General Public License v3.0 (`LICENSE`).
- **코드:** GNU General Public License v3.0 (`LICENSE`).
- **Notice:** World of Warcraft content and materials are trademarks and copyrights of Blizzard Entertainment. This addon is not affiliated with Blizzard Entertainment.
- **고지:** World of Warcraft의 콘텐츠와 자료는 Blizzard Entertainment의 상표 및 저작물이며, 이 애드온은 Blizzard Entertainment와 무관합니다.

---

## Part of the BayzUI Suite (19 Modular Addons)

All **BayzUI** addons share a unified look, combat-safe architecture, gamepad navigation, and optional cross-addon integrations:

| Addon | Focus | Slash |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) | Categorized bags & empty bag groups, alt bank viewer, AH price history, gold ledger & quick junk bar for WoW Forever. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | Find BiS & instant gear upgrades for DPS/Tank/Heal with drop sources, crafting, quests, wishlist & 3-color bag arrows. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | Compact party & raid grid for one-click class buffs and instant poison/disease/curse/magic dispels, combat-safe. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | Shared offline database for the BayzUI suite: items, Forever drops, raids, dungeons, quests, recipes & NPC spots. | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) | Smart one-button druid shapeshift automatically choosing aquatic, travel, cat, bear or indoor form with zero taint. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D dungeon & raid routes with live in-dungeon position tracking, shortest-path nav, loot & LFG search. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lightweight Lua error, taint & blocked-action catcher with clean stack traces and one-click copy for WoW Forever. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | One-key fishing with automatic lure & rod swap, catch journal, session stats and guild-shared fish pool map markers. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) | Clean dedicated flight master map displaying taxi points, travel times and flight costs without world map icon clutter. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | Customize fonts and scaling independently for game UI, chat frames, floating combat numbers and nameplates (CJK ready). | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | Drag, Ctrl+Wheel resize and permanently save positions for default WoW UI frames with combat-safe layout restoration. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) **(this addon)** | Auto-sorted LFG dungeon chat board, easy recruitment poster and watch/ignore player notes. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | Offline world map database for NPCs, mobs, quests, hunter pets, herb/ore heatmaps, road routing & 3D waypoint arrow. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | Browse learned & unlearned profession recipes in one tabbed window, track alt crafters and inspect reagent usage tooltips. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | All-in-one Forever quest tracker, map pins, auto accept/turn-in, Tier 0.5/1 & Undermine tracker, PvP Hub & XP summary. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | Modern unified tooltips with live auction prices, 7-day trends, gear score, unit inspect, guild info & alt bag counts. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) | Real-time 9-language chat translator (EN/KO/ZH/JA/RU/DE/FR/ES) with WoW terms, gamer slang dictionary & spam filter. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | Sleek player, target, focus, pet, party & raid unit frames with threat glow, castbars, heal prediction & raid readiness. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | Auto-grouped utility action bar for potions, food, hearthstone, class buffs, professions & cooldowns with clean styling. | `/bzub, /bzbar` |
