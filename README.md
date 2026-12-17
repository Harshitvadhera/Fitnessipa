# Aesthetic Mode ON v3 — iOS IPA with MoveKit 3D Exercise Database & Offline Tutorials

Native SwiftUI + `WKWebView` iOS/iPadOS fitness tracker for **My Bollywood Body – Aesthetic Mode ON (Days 1–8)** integrated with the **MoveKit 3D Exercise Database (697 exercises, CC BY 4.0)**.

## What's New in v3
- **Per-Exercise MoveKit 3D Video Tutorials:** Every exercise in Days 1–8 automatically matches its corresponding MoveKit 3D looping MP4 demonstration (tap **`▶ 3D Demo`** on any exercise card, or swap to any other MoveKit exercise).
- **Full 697-Exercise Searchable Library (`Library` Tab):** Instant search across all 697 canonical names + 2,124 gym aliases, with filters for Primary Muscle (16), Equipment (29), Movement Pattern (14), Difficulty, and Offline-Cached Only.
- **True Offline 3D Video & Poster Caching (`MoveKitOfflineManager.swift`):**
  - Pre-bundles all 697 exercises' searchable metadata (`Web/movekit-exercises.json`) at build time.
  - Native Swift HTTP 206 Byte-Range offline server (`movekit://app/...`) caches MP4 videos & WebP posters inside `Documents/movekit_media/` (survives 7-day sideload refreshes).
  - One-tap offline download packs inside the app: **Days 1–8 Pack**, **All 697 Posters**, or **All 697 3D MP4 Videos**, plus **Auto-Cache on View** and per-exercise **Save Offline**.
- **Add Any Library Exercise to Your Workout:** Tap **"+ Add to Day X"** on any MoveKit exercise to log extra sets alongside your routine.
- **MET-Based Calorie Estimate + Multi-Set Logging + Physique Ratios + Analytics + Native Backup/Restore + All-8-Days PDF Print.**

## Attribution
Exercise metadata powered by [MoveKit Exercise Database](https://github.com/movekit-dev/exercise-database) (CC BY 4.0). Watermarked 480p 3D evaluation previews are for personal/dev/evaluation use.

## Build `AestheticModeON.ipa`
**Local macOS (Xcode required):**
```bash
chmod +x build_ipa.sh
./build_ipa.sh
```
**Cloud (GitHub Actions — free on Public repo):**
Push all files (including `.github/workflows/build-ipa.yml`) to GitHub → open **Actions** → download **AestheticModeON-IPA** artifact → unzip to get `AestheticModeON.ipa`.
