# 한몫상점 — execution rules

- This independent project is a portrait mobile shop roguelike inspired by the choice structure of BUY SELL. Original names, illustrations, audio and data are used.
- Product baseline: `docs/MASTER_PLAN_KO.md`. Authorized PATCH 05 A–F scope: `docs/PATCH05_PRESENTATION_PLAN_KO.md`. Preserve 36 goods, 14 supports, prices, RNG and PATCH 03/04 rules. Commit and save once, then show item/receipt/customer transitions before rendering the next phase. Presentation must never mutate gameplay, pay again, or reroll. Keep schema 4 and existing preferences; optional reduced motion is presentation-only. Existing saves keep support rules v1 and the exact original six-support draw; new games use v2. Keep the hosting URL. Keep dialogue short; trading and inventory synergies are the core experience.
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
