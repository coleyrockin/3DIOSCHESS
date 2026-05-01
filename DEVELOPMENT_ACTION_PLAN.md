# Chess3D Development Action Plan

## Product Goal
Build a chess game that feels visually premium, immediately readable for kids and adults, and exciting enough to make people want to play together in the same room.

The product should support two distinct experiences:

1. `Classic Mode`
High-quality, beautiful, polished 3D chess with clean rules and approachable presentation.

2. `Crazy Mode`
A larger, more theatrical chess variant with an expanded board and multiple allied teams positioned around the player, designed to feel surprising, social, and replayable.

---

## North Star
- Make the game feel like a premium toy and a living tabletop spectacle.
- Preserve core chess clarity even when visual effects are intense.
- Make local multiplayer the hero use case for families and friends.
- Keep classic chess trustworthy.
- Make crazy mode feel intentionally designed, not random chaos.

---

## Experience Pillars

### 1. Visual Wow
- Rich materials, dramatic lighting, strong silhouettes, satisfying camera movement.
- Boards and pieces should feel collectible and tactile.
- Effects should reward moves, captures, checks, checkmates, and special mode events.

### 2. Readability First
- A child should always know whose turn it is, what piece is selected, and where it can move.
- Effects must never hide legal information.
- The game must remain usable on iPhone and iPad.

### 3. Shared Play
- Design for two people standing or sitting together.
- Add presentation, sound, and celebration moments that make spectators want to join.
- Support fast “start a match” flows.

### 4. Distinct Modes
- `Classic Mode` should feel elegant and skillful.
- `Crazy Mode` should feel larger, louder, and strategically weird while still teachable.

---

## Mode Definitions

### Classic Mode
Scope:
- Standard 8x8 chess.
- Existing rules engine remains authoritative.
- Premium presentation, better onboarding, stronger emotional feedback.

Success criteria:
- New user can start a local game in under 10 seconds.
- Turn state, check state, and game-over state are unmistakable.
- The board presentation feels “expensive” even when idle.

### Crazy Mode
Working concept:
- Expanded board, likely `10x10` or `12x12`.
- Multiple teams positioned on different sides of the board.
- The player is not only facing one opponent straight ahead; action exists on multiple fronts around the board.

Initial design intent:
- Teams can be `2v2` or `free-for-all`.
- Each team owns a side or quadrant.
- The board should support attacks arriving from multiple directions.
- Camera and UI must help players understand threats from every side.

Important constraint:
- Do not hardcode final crazy-mode rules too early. Build the engine so board size, player count, turn order, starting layouts, and win conditions are configurable.

---

## Recommended Phase Plan

## Phase 1: Product Foundation
Goal:
Clarify the architecture so classic and crazy modes can coexist cleanly.

Actions:
- Introduce a formal mode model instead of treating all local games as standard chess.
- Separate `presentation mode` from `ruleset`.
- Audit assumptions across engine, UI, save/load, AI, and rendering that currently assume:
  - exactly 2 players
  - 8x8 board
  - white/black only
  - a single opponent direction
- Create a product glossary:
  - `game mode`
  - `ruleset`
  - `board theme`
  - `camera profile`
  - `player seat`
  - `team`

Deliverables:
- A mode architecture note.
- A list of hardcoded 8x8 / 2-player assumptions in the codebase.

---

## Phase 2: Make Classic Mode Excellent
Goal:
Ship a polished classic mode before expanding into variant complexity.

Visual tasks:
- Upgrade board materials, reflections, bloom, shadows, and ambient motion.
- Add stronger piece landing animation and better capture impact.
- Add celebratory checkmate sequence with higher production quality.
- Add background environments beyond the current neon look:
  - tournament hall
  - sci-fi arena
  - cozy family room

UX tasks:
- Improve home flow with clear mode cards.
- Add “Pass the Device” and “Play Together” language for local games.
- Add a lightweight tutorial overlay for first-time players.
- Add visible move history and last-move emphasis.

Audio tasks:
- Replace system sounds with custom move, capture, check, and victory audio.
- Add ambient soundtrack layers that remain calm in classic mode.

Technical tasks:
- Decouple scene effects from `GameStore`.
- Define a rendering state model that can respond to game events.
- Add snapshot-friendly preview/test fixtures for multiple game states.

Success criteria:
- Classic mode feels complete enough to show publicly.

---

## Phase 3: Crazy Mode Design Prototype
Goal:
Validate that crazy mode is fun before full production buildout.

Questions to answer first:
- Is crazy mode `2v2`, `1v1v1v1`, or both?
- Is victory based on king elimination, team elimination, or score?
- Does each side have a full army or a reduced army?
- Is turn order alternating by team or by seat?
- Are players allowed to move through allied zones?
- How are check and checkmate defined with more than two factions?

Recommended first prototype:
- Board size: `10x10`
- Player count: `4 seats`
- Team format: `2v2`
- Turn order: clockwise
- Win condition: eliminate both enemy kings or force total surrender

Reason:
- Easier to explain than a free-for-all.
- More social and family-friendly.
- Allows “teams on every side of you” without pure chaos.

Prototype deliverables:
- A one-page crazy-mode rule spec.
- Starting board diagrams.
- A turn-order and victory-condition model.

---

## Phase 4: Engine Generalization
Goal:
Refactor the rules engine so it can support expanded boards and multi-team play.

Required engine changes:
- Generalize board dimensions.
- Remove assumptions that ranks/files are always `0...7`.
- Replace `PieceColor.white/black`-only thinking with a more general player/team identity model.
- Generalize move generation to support arbitrary board bounds.
- Generalize king safety and threat detection for more than one hostile faction.
- Rework game termination logic so it can evaluate team-based outcomes.

Suggested architectural direction:
- Keep standard chess engine intact as a stable ruleset.
- Add a new variant engine layer for configurable board/rules definitions.
- Avoid rewriting the classic engine into an over-abstracted mess.

Recommended data model additions:
- `PlayerID`
- `TeamID`
- `SeatPosition`
- `BoardDimensions`
- `RulesetDefinition`
- `TurnOrder`
- `VictoryCondition`

Risk:
- This is the biggest technical step in the project. Do it behind feature flags and preserve classic-mode stability.

---

## Phase 5: Crazy Mode Rendering and UX
Goal:
Make crazy mode readable and spectacular.

Board presentation:
- Use a larger board with visible directional landmarks per side.
- Color-code seating edges and team territories.
- Add subtle compass or quadrant markers.

Camera:
- Add a dedicated crazy-mode camera profile.
- Support rotating focus toward the active player seat.
- Add fast reorientation controls so users can understand threats from all sides.

UI:
- Display active team, active seat, next turn, and allied/enemy status clearly.
- Add board-edge banners or avatars for each side.
- Add stronger danger visualization for attacks arriving from off-angle positions.

Effects:
- Team-colored move trails.
- Distinct capture bursts by faction.
- Larger victory and combo effects than classic mode.

Readability safeguards:
- Allow users to reduce effects intensity.
- Maintain strong legal-move highlights.
- Add a tactical overlay mode if the board becomes visually dense.

---

## Phase 6: Social Features
Goal:
Reinforce the “kids and adults playing together” promise.

Features:
- Team-name presets and color themes.
- Local session setup flow:
  - `Classic 1v1`
  - `Crazy 2v2`
  - `Crazy Free-for-All`
- Match intro sequence with player positions.
- End-of-game celebration cards and rematch flow.

Optional later features:
- Couch co-op achievements
- Replay theater
- Family-friendly announcer voice pack
- Rule explainer cards for crazy mode

---

## Phase 7: AI and Online Strategy
Goal:
Avoid blocking the main product on AI/online complexity.

Recommendation:
- Keep AI and online focused on classic mode first.
- Do not attempt serious crazy-mode AI until the rules are stable.
- Do not attempt online crazy mode until local crazy mode is proven readable and fun.

Why:
- Multi-team variant AI is significantly more complex.
- Online multiplayer multiplies UX and synchronization challenges.

---

## Immediate Backlog For Future Agents

### High Priority
- Add a formal `Mode Selection` entry point in the app UI.
- Define a `GameMode` / `Ruleset` / `PresentationProfile` separation.
- Audit and document engine assumptions tied to 8x8 and white-vs-black only.
- Improve classic-mode onboarding and menu presentation.
- Replace placeholder/system audio with custom sound hooks.

### Medium Priority
- Create crazy-mode design spec with board size, team layout, and turn order.
- Prototype generalized board coordinates.
- Introduce a rendering configuration object for mode-based effects.
- Add board themes and environment presets.

### Later
- Crazy-mode AI research.
- Online crazy-mode feasibility study.
- Replay system.
- Cosmetic unlocks or collectible board themes.

---

## Concrete Refactor Targets In Current Codebase

### App Layer
- `Chess3D/App/GameStore.swift`
  - Separate gameplay state from visual-event state.
  - Add explicit support for mode metadata and future variant configuration.

- `Chess3D/App/RootView.swift`
  - Replace current menu structure with mode-first presentation.

- `Chess3D/App/OfflineMenuView.swift`
  - Add clear mode cards for `Classic` and `Crazy`.

### Engine Layer
- `Chess3D/Engine/Board.swift`
  - Generalize dimensions.

- `Chess3D/Engine/GameState.swift`
  - Add variant-safe structures for team/player identity.

- `Chess3D/Engine/MoveGenerator.swift`
- `Chess3D/Engine/LegalMoveFilter.swift`
- `Chess3D/Engine/CheckDetector.swift`
- `Chess3D/Engine/Rules.swift`
  - Remove 2-player and 8x8 assumptions incrementally.

### Rendering Layer
- `Chess3D/Rendering/ChessScene.swift`
  - Add presentation profiles:
    - `classic`
    - `crazy`
  - Centralize effects intensity, camera behavior, and event reactions.

- `Chess3D/Rendering/BoardNodeFactory.swift`
  - Support different board sizes and board-edge theming.

- `Chess3D/Rendering/SelectionHighlighter.swift`
  - Support multi-faction colors and more readable danger states.

---

## Guardrails For Future Agents
- Do not destabilize classic chess while building crazy mode.
- Keep rule logic separate from scene effects.
- Prefer additive abstractions over broad rewrites.
- Preserve save/load compatibility where possible, or version save data explicitly.
- Any crazy-mode rule change should be written down before code is expanded.
- Readability beats spectacle when the two conflict.

---

## Definition of Amazing
The game is “amazing” when:
- A first-time player says the board looks incredible before making a move.
- A kid can understand how to start and play without adult-level UI literacy.
- Local classic chess feels premium and trustworthy.
- Crazy mode feels memorable, social, and unlike ordinary digital chess.
- The app creates “one more game” energy instead of feeling like a tech demo.

---

## Detailed Roadmap: v0.1 to v0.5

This section is a production roadmap specifically for presentation quality, unlockable content, and sensory polish.

The intent is to help future agents answer:
- What should ship first?
- What visual systems should be foundational versus cosmetic?
- How do we add spectacle without making the game feel messy?
- How should unlockables fit into the player experience?

---

## v0.1 Foundation Build
Theme:
Make the current game feel coherent, premium, and intentional before adding lots of content.

Primary goal:
Upgrade the baseline presentation so the game stops feeling like a prototype with effects and starts feeling like a designed product.

### Visual Upgrades
- Establish one clear visual art direction for the default experience.
- Define the default look as:
  - futuristic tabletop
  - premium neon-lit chess arena
  - highly readable, dark-background presentation
- Unify color logic across UI, board, highlights, particles, and victory states.
- Replace “individual cool effects” with a deliberate visual hierarchy:
  - board readability first
  - piece readability second
  - move effects third
  - celebration effects fourth

Specific tasks:
- Create a central visual style configuration object.
- Normalize glow intensities across board edges, highlights, move trails, and particles.
- Reduce any effects that flatten piece silhouettes or obscure legal moves.
- Improve contrast between board squares and piece bases.
- Add subtle board-edge illumination that helps orientation without dominating the frame.

### Graphics Upgrades
- Audit SceneKit lighting values for consistency.
- Tune camera, bloom, shadow softness, and ambient light together instead of independently.
- Improve physically based materials for:
  - light squares
  - dark squares
  - board frame
  - white pieces
  - black pieces
- Increase tactile quality:
  - better roughness balance
  - cleaner reflections
  - more believable metallic and stone surfaces

Rendering targets:
- Stable 60 FPS on modern iPhone/iPad for default mode.
- Graceful degradation path for older devices.
- A “quality level” system should be planned now, even if not fully exposed yet.

### Sound Effects
- Remove dependence on generic system sounds as the long-term solution.
- Define a full audio event list:
  - tap piece
  - deselect
  - invalid move
  - regular move
  - capture
  - check
  - checkmate
  - resign
  - menu confirm
  - unlock earned
- Set audio direction:
  - clean
  - punchy
  - futuristic
  - satisfying but not noisy

Initial audio implementation plan:
- Add an audio manager abstraction.
- Replace direct sound triggers from app logic with named sound events.
- Keep haptics as a separate layer from sound playback.

### Visual Effects Upgrades
- Refactor effect triggers into named event categories:
  - selection
  - move
  - capture
  - check
  - victory
- Standardize particle settings so effects feel like one family.
- Add a clear “light”, “medium”, and “heavy” effects classification for future quality settings.

### Unlockables
At v0.1, do not build a full economy or progression system.

Instead:
- Design the unlockable architecture.
- Decide how boards and piece sets will be represented in data.
- Create content categories:
  - board themes
  - piece themes
  - move trail themes
  - victory effects
  - sound packs

Deliverables for v0.1:
- A visual style guide note.
- An audio event map.
- A presentation config model.
- One polished default board and one polished default piece set.

Definition of success:
- The default build already feels attractive enough that unlockables are a bonus, not a crutch.

---

## v0.2 Premium Presentation Pass
Theme:
Turn the base game into a premium sensory experience with cleaner animation and stronger mood.

Primary goal:
Make every interaction feel better: selecting, moving, capturing, checking, winning.

### Visual Upgrades
- Improve UI presentation in menus and in-game HUD.
- Replace purely functional button stacks with mode cards and stronger visual grouping.
- Add intentional typography hierarchy for:
  - app title
  - mode selection
  - status panel
  - victory states
- Improve menu backgrounds so they feel connected to the 3D scene world.

Scene polish:
- Add more sophisticated idle atmosphere:
  - dust motes
  - faint volumetric glow simulation
  - slow environmental shimmer
- Add subtle parallax or camera breathing to menu surfaces and board framing.

### Graphics Upgrades
- Introduce environment presets:
  - neon arena
  - grand tournament hall
  - warm family game night room
- Ensure each environment has:
  - distinct color temperature
  - distinct board material response
  - distinct mood lighting

Board polish tasks:
- Add engraved border details or illuminated side trims.
- Add slightly more dimensional square surfaces.
- Add visual landmarks on board edges for better orientation.

Piece polish tasks:
- Improve materials and edge readability for each piece type.
- Make silhouettes especially strong for:
  - knight
  - bishop
  - queen
- Ensure pieces remain readable from a distance and at off-angles.

### Sound Effects
- Add custom move and capture sounds with layered design:
  - physical impact
  - subtle magical/futuristic shimmer
- Add separate sound identity for:
  - quiet move
  - heavy move
  - capture
  - danger state
  - celebration

Ambient sound plan:
- Add low-volume environmental beds by board environment.
- Keep music minimal and loop-safe.
- Avoid fatigue during long matches.

### Visual Effects Upgrades
- Rework move trails to fit piece identity or board theme.
- Add stronger landing animation for heavy pieces:
  - rook
  - queen
  - king
- Add a more distinct “check” event:
  - threat pulse
  - king aura
  - temporary environment tint shift
- Improve checkmate sequence so it feels earned, not just flashy.

### Unlockables
Introduce the first player-facing unlockable structure.

Recommended v0.2 unlockable categories:
- 3 board themes
- 3 piece sets
- 2 move trail styles
- 2 victory effect styles

Suggested launch unlockables:
- `Classic Marble`
- `Neon Arena`
- `Royal Gold`
- `Arcade Sparks`
- `Crystal Pieces`
- `Obsidian Pieces`

Unlock model recommendation:
- Start with simple progression unlocks based on games played, wins, and milestones.
- Avoid monetization planning this early.

Example unlock milestones:
- play 3 games
- finish 10 games
- win 5 local games
- deliver 10 checkmates total
- play both classic and crazy mode

Deliverables for v0.2:
- Unlockable content data model.
- Cosmetic inventory screen concept.
- At least 3 environment-ready board themes.
- At least 2 polished alternative piece sets.

Definition of success:
- Players should want to switch cosmetics because they look exciting, not because the default is weak.

---

## v0.3 Unlockables and Identity Systems
Theme:
Turn cosmetics into a real part of the game’s identity and retention loop.

Primary goal:
Build a collectible-feeling layer around boards, pieces, and audiovisual customization.

### Visual Upgrades
- Create a clear “collection” presentation language.
- Make cosmetic selection feel prestigious and toy-like.
- Add large previews for boards and pieces.
- Add turntable or showcase presentation for piece sets.

Inventory UX goals:
- Every board should have a hero render.
- Every piece set should be previewable in motion.
- Locked items should still be visible enough to motivate progression.

### Graphics Upgrades
- Introduce theme-specific material packs.
- Cosmetic themes should not just recolor the same assets.
- Each board/piece family should have at least one unique identity trait:
  - reflective marble
  - carved wood
  - holographic glass
  - rune-lit stone
  - arcade plastic
  - metallic sci-fi alloy

Asset roadmap:
- Create a content matrix:
  - theme name
  - board frame material
  - square material pair
  - piece material set
  - trail style
  - victory palette
  - menu accent palette

### Sound Effects
- Add optional sound packs tied to themes.
- Example packs:
  - `Classic Hall`
  - `Future Arena`
  - `Toybox`
  - `Mythic`
- Allow theme-linked defaults while still supporting manual overrides later.

Audio content goals:
- board-select stings
- unlock fanfare
- theme-specific victory sounds
- softer piece handling sounds for cozy themes
- sharper synthetic sounds for sci-fi themes

### Visual Effects Upgrades
- Make effect themes modular.
- Move trails, capture bursts, and victory sequences should be swappable by cosmetic theme.
- Add effect personality buckets:
  - elegant
  - energetic
  - mystical
  - playful

Important rule:
- Effects should inherit a theme palette, but game readability colors must remain reliable.
- Legal moves, selected piece states, and danger states should not become ambiguous because of cosmetics.

### Unlockables
Build a proper cosmetic progression structure.

Recommended systems:
- player profile inventory
- equipped board theme
- equipped piece theme
- equipped effects theme
- equipped sound pack

Progression sources:
- total games played
- win streak milestones
- captures milestones
- checkmate milestones
- crazy-mode team milestones
- themed challenge objectives

Suggested challenge examples:
- Win a game without using undo.
- Finish 5 local games in classic mode.
- Deliver checkmate with a knight.
- Capture 25 pieces total.
- Play 3 crazy mode matches with teams.

Deliverables for v0.3:
- Cosmetic save model.
- Cosmetic selection UI.
- Content unlock rules table.
- At least 6 board themes and 6 piece sets planned, with 3-4 implemented.

Definition of success:
- The game now has a collectible identity, not just a settings menu.

---

## v0.4 Spectacle and World-Building
Theme:
Make the game feel like a living world with major presentation variety and higher emotional peaks.

Primary goal:
Push visual drama, world cohesion, and mode identity while preserving performance and readability.

### Visual Upgrades
- Expand the app from “a board with effects” into “a stage for themed chess experiences.”
- Add distinct world framing around matches:
  - pre-match intro
  - environment reveal
  - victory outro
- Create stronger thematic storytelling for each board family.

Examples:
- `Royal Observatory`
  - brass, marble, starlight accents
- `Arcade Reactor`
  - saturated lights, digital pulses, playful energy
- `Ancient Temple`
  - stone, ember glow, mystical dust
- `Family Night`
  - warm wood, lamp light, soft felt table atmosphere

### Graphics Upgrades
- Add richer background scene composition around the board, not just flat atmosphere.
- Potential additions:
  - distant architecture silhouettes
  - floating particles specific to the environment
  - reflective floor plane
  - subtle animated props
- Add board-specific camera presets.
- Add per-environment tuning for bloom and contrast.

Advanced rendering goals:
- better anti-aliasing strategy
- improved shader/material consistency
- fallback rendering modes for heavy scenes

### Sound Effects
- Introduce dynamic audio layering:
  - neutral ambient layer during quiet play
  - tension layer during check
  - victory swell on checkmate
- Add environment-linked ambience:
  - soft hall reverb
  - humming reactor
  - candle/fire ambience
  - family room softness

Audio quality goals:
- Better mixing discipline.
- Avoid loudness spikes.
- Make longer sessions feel comfortable.

### Visual Effects Upgrades
- Add higher-tier cinematic effects for rare moments:
  - dramatic checkmate finish
  - unlock reveal burst
  - crazy mode team victory celebration
- Add piece-class-based motion nuance:
  - knights leap with character
  - bishops glide elegantly
  - rooks feel heavy and forceful
  - queens feel fast and commanding

Introduce settings for:
- full effects
- balanced effects
- minimal effects

### Unlockables
Expand cosmetics into themed collections.

Recommended collection structure:
- `Starter`
- `Tournament`
- `Sci-Fi`
- `Arcade`
- `Fantasy`
- `Cozy Family`

Each collection should ideally include:
- one board
- one piece set
- one sound pack
- one victory style
- one move trail style

Potential unlock sources:
- achievement completion
- mode mastery
- streak-based prestige unlocks
- seasonal or event-ready hooks for future expansion

Deliverables for v0.4:
- Collection system spec.
- At least 4 complete theme families with coherent visuals/audio/effects.
- Performance validation matrix by device tier.

Definition of success:
- Different cosmetic choices feel like different “worlds,” not just skins.

---

## v0.5 Signature Release Candidate
Theme:
Deliver the first version that feels marketable, memorable, and feature-complete in presentation.

Primary goal:
Reach a quality bar where the game can be shown in trailers, app previews, and playtests without apologizing for presentation gaps.

### Visual Upgrades
- Finalize the visual language for both classic and crazy mode.
- Make the app start, menu, match, unlock, and victory flows feel cohesive.
- Add signature moments worth showing in promotional footage:
  - board reveal shot
  - check alert
  - piece capture burst
  - team victory celebration
  - unlock reward showcase

Polish tasks:
- eliminate inconsistent spacing and typography
- eliminate mismatched glow values
- eliminate placeholder-looking overlays
- ensure every cosmetic theme has a premium hero presentation

### Graphics Upgrades
- Final tuning pass on:
  - HDR/bloom balance
  - camera motion discipline
  - highlight clarity
  - board readability under all supported themes
- Complete graphics settings exposure if needed:
  - performance
  - balanced
  - cinematic

QA focus:
- readability under bright/dark board themes
- effect legibility during check and checkmate
- board orientation clarity in crazy mode
- no major frame drops during celebrations

### Sound Effects
- Finalize the core sound library.
- Finalize at least 2-3 polished sound packs.
- Ensure the audio system supports:
  - SFX volume
  - ambience/music volume
  - mute-safe play behavior
  - theme-linked defaults

Audio polish targets:
- every move feels satisfying
- captures feel rewarding
- victory feels special
- menus sound intentional

### Visual Effects Upgrades
- Finalize event-driven effects architecture.
- Ensure cosmetic theming and quality settings interact cleanly.
- Tune all major moments:
  - select
  - move
  - capture
  - check
  - checkmate
  - unlock
  - crazy mode team event

Performance guardrails:
- no unbounded particle spam
- no overlapping victory systems fighting each other
- fallback-safe settings for lower-end devices

### Unlockables
Complete the first meaningful cosmetic content offering.

Suggested v0.5 target inventory:
- 6-8 board themes
- 6-8 piece themes
- 4 move trail themes
- 4 victory effect themes
- 3 sound packs
- 3-4 coherent collections

Player-facing systems to consider complete by v0.5:
- cosmetic inventory
- equip flow
- unlock notifications
- milestone-based progression
- persistence for equipped content

Optional prestige systems if time allows:
- profile badges
- board mastery ribbons
- theme completion rewards

Deliverables for v0.5:
- release candidate presentation pass
- content inventory for launch
- unlock/progression tuning pass
- app-store-ready capture checklist

Definition of success:
- The game has a recognizable visual identity.
- Cosmetics feel desirable and collectible.
- The audiovisual quality supports the “stunning graphics” promise.
- The app feels like a product, not an experiment.

---

## Cross-Version Systems That Should Be Designed Early

These systems affect every roadmap phase and should be designed with long-term flexibility.

### 1. Presentation Configuration System
Should control:
- board theme
- piece theme
- effect theme
- sound pack
- environment preset
- quality level

### 2. Cosmetic Content Model
Each cosmetic entry should ideally define:
- id
- display name
- category
- unlock condition
- rarity or tier
- associated colors
- asset references
- optional sound/effect bindings

### 3. Quality and Accessibility Settings
Needed settings:
- reduced effects
- camera motion intensity
- haptics on/off
- sound volumes
- color intensity tuning if necessary

### 4. Performance Budgeting
Every new theme/effect should be judged against:
- draw-call cost
- particle cost
- light count
- shader/material complexity
- older-device fallback path

### 5. Readability Rules
Never compromise:
- active turn clarity
- selected piece clarity
- legal move visibility
- danger/check clarity
- board orientation

---

## Suggested Unlockable Theme Catalog

These are content ideas for future implementation.

### Board Themes
- `Neon Arena`
- `Royal Marble`
- `Obsidian Gold`
- `Cozy Walnut`
- `Arcade Reactor`
- `Moonlit Temple`
- `Crystal Grid`
- `Sky Fortress`

### Piece Themes
- `Classic Tournament`
- `Crystal Glass`
- `Obsidian Crown`
- `Toy Knights`
- `Hologram Set`
- `Ancient Relics`
- `Brass Automata`
- `Starlight Icons`

### Effect Themes
- `Clean Competitive`
- `Arcade Sparks`
- `Royal Fire`
- `Mystic Dust`
- `Prism Burst`

### Sound Packs
- `Tournament Hall`
- `Future Arena`
- `Cozy Tabletop`
- `Arcade Energy`
- `Mythic Echo`

---

## Advice For Future Agents Working On Presentation
- Do not add more effects until current effects are categorized and controlled.
- Do not build unlockable UI before the cosmetic data model exists.
- Do not create many recolors and call them themes; themes need material, sound, and effect identity.
- Always compare cosmetic variants against default readability.
- When in doubt, improve silhouette, contrast, and timing before adding spectacle.
