# Aesthetic Mode ON v2 — iOS Sideloadable IPA Project

Native SwiftUI + WKWebView iOS/iPadOS fitness & physique tracker for **My Bollywood Body – Aesthetic Mode ON (Days 1–8)** — 100% offline.

## What's New in v2
- **Bundled 3D Anatomical Exercise Charts (`Web/day1.jpg`–`day8.jpg`):** Expandable per-day chart with tap-to-zoom fullscreen lightbox.
- **Set-by-Set Multi-Log per Exercise:** Pre-populated sets matching exact prescriptions (including pyramid sets), per-set weight/reps/RPE/checkmarks, `+ Add Set`, `Fill Last`, live **Volume**, **Progressive Overload delta**, **Est. 1RM**, and **PR badges**.
- **Comprehensive Body, Aesthetic & Daily Recovery Metrics:** Bodyweight, Body Fat %, Waist, Chest, Shoulders, Arms, Thighs, Calves + auto-calculated **Lean Body Mass**, **Fat Mass**, **V-Taper Index (Shoulder/Waist)**, **Chest-to-Waist Ratio**, switchable SVG trend charts, and **Daily Shredding Habits** (Protein, Calories, Water, Steps, Sleep, Cardio).
- **Strength Analytics & PR Wall:** Per-exercise 1RM / Weight / Volume progression chart + automatic all-time PR leaderboard.
- **Native iOS Fixes:** Full `WKUIDelegate` + in-app confirmation modals (Backup Restore & Reset work reliably on iOS), UTF-8 Base64 native state injection, and **All-8-Days (1 Page/Day with 3D Charts) PDF Print** export.

## Build `AestheticModeON.ipa`
**Local macOS (Xcode required):**
```bash
chmod +x build_ipa.sh
./build_ipa.sh
```

**Cloud (GitHub Actions — free on Public repo):**
Push all files (including `.github/workflows/build-ipa.yml`) to GitHub → open **Actions** → download **AestheticModeON-IPA** artifact → unzip to get `AestheticModeON.ipa`.
