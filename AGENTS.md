# 한몫상점 — execution rules

- This independent project is a portrait mobile shop roguelike inspired by the choice structure of BUY SELL. Original names, illustrations, audio and data are used.
- Product baseline: `docs/MASTER_PLAN_KO.md`. Authorized PATCH 06 A–F scope: `docs/PATCH06_SYNERGY_SCROLL_PLAN_KO.md`. Preserve 36 goods, 14 supports, offers/RNG, prices except the two explicitly approved new item connections. Save schema 5: existing runs use item rules v1; new runs use v2 (crossbow arrow-effect amplifier, gem-perfect pearl staff growth). Support rules stay independently versioned. Keep hosting URL, short dialogue and original art. Touch scrolling, readable build relationships and trading decisions are the core experience. PATCH 05 commit-once presentation remains read-only and supports skip/fast/reduced motion.
- Authorized PATCH 07: `docs/PATCH07_CUSTOMER_DIALOGUE_PLAN_KO.md`. Show authored customer requests before selection, exact quotes only for a selected sale offer, and committed reactions through the BUY phase. Preserve item/synergy explanations and every economic/RNG/save rule. Catalog details and rarity sorting must not expose customer-specific quotes. Dialogue is deterministic presentation, not new demand mechanics.
- Godot **4.7.2**, GDScript, Compatibility, single-thread Web. Engine and export templates must match. Canvas baseline 540×960; verify 320×568, 360×800, 412×915 and 768×900.
- `ㅍㅊㄱㅎㅅ` means plan only. `ㅌㅍㄱㄱ` means implement the approved integrated patch, run meaningful required checks, resolve failures, open PR, confirm CI, merge main, deploy and verify actual public version and startup/save. Do not report a partial scaffold or commit as complete.
- No automated full playthroughs, multi-seed win-rate studies or long balancing simulations. Use fixed-state price/ownership/save/boundary checks and static screens. A brief one- or two-transaction Web smoke is allowed. The user evaluates fun and difficulty.
- Run `bash scripts/build_web.sh`. It imports resources, runs fixed-state and static layout checks, checks startup, exports Web and validates Pages package limits.
- Never weaken failing checks to ship. Changing a check is valid only when the check itself is demonstrably incorrect and the intended behavior stays covered.
- Pure `ShopPrices` is the only source of preview and settlement prices. UI must not independently mutate money, stacks, offers, or RNG.
- Keep game state, effects, offers, presentation and persistence separate. No external server/login/payment in PATCH 01.
- Persistent goods survive sales. Explicit consumables remove one copy. Shared item-type stacks clear only when the last copy leaves. Guard all stateful decisions by `action_seq`.
- Store current offers and RNG state. Canonicalize candidate ordering and decode all integer numeric fields on restore; reloading must not alter future draws.
- Full-capacity replacement is atomic; cancel has no effect. The last permanent good cannot be discarded. Inventory copies max 3, base capacity 18.
- Keep source art files and asset provenance. Generated atlas cells use AtlasTexture regions; do not replace polished assets with emoji placeholders.
- Never modify unrelated repositories. Never commit credentials or build outputs. Report build/deploy blockers precisely if unresolved.
