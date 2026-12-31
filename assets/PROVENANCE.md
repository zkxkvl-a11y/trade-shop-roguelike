# Asset provenance

- `art/items.png`: original generated 6×6 atlas, 36 fantasy shop items; generated for this project on 2026-12-22. 1254×1254, 209×209 cells. All 36 entries map to `data/items.json` icon indices in reading order.
- `art/customers.png`: original generated 4×2 atlas, eight adult customer portraits. 1774×887, 443.5×443.5 logical cells. Reading order maps to `data/customers.json`.
- `art/shop.png`: original generated cozy shop illustration, 1051×1497; scaled with cover fitting, not cropped into a new file.
- Original PNG files are retained as generated. Atlas regions are configured in Godot; no external game sprites, names, dialogue or audio were extracted.
- `audio/tap.wav`, `coin.wav`, `day.wav`: original synthesized short tones generated for this game (sine wave combinations with a decaying envelope), 22.05kHz mono PCM.
- `fonts/NotoSansKR.ttf`: Noto Sans KR, Google Fonts, SIL Open Font License 1.1; full license in `fonts/OFL.txt`. Downloaded at build time from pinned google/fonts commit `b38c5c93af322c45f633e17ac440ec1e6c94d489`, verified by SHA-256. Not checked into this repository.

- PATCH 05 `audio/stamp.wav`, `package.wav`, `bell.wav`, `combo.wav`, `big.wav`, `final.wav`: original synthesized 22.05kHz mono PCM UI tones. Reproducible source: `scripts/generate_presentation_audio.py`; no samples from other games. Existing sounds retained.
- PATCH 05 closed/open package, coin bundle and trade seal: original Godot vector drawings in `scripts/presentation/transaction_stage.gd`, composited with the unchanged source atlases. No raster assets were edited.

- PATCH 11 `art/trade_growth.png`: original three-item horizontal atlas generated for this project on 2026-12-31, 2172×724 RGBA, 724×724 cells. Regulars sword, salvage crossbow and merchant ledger map to indices 36–38. The original atlas was supplied only as an artwork style reference. The generated PNG is retained unchanged; Godot AtlasTexture selects the three cells. No new music or audio.
