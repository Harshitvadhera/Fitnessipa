# Aesthetic Mode ON — iOS Sideloadable IPA Project

Native SwiftUI + WKWebView iOS/iPadOS app wrapping the complete offline **My Bollywood Body – Aesthetic Mode ON (Days 1–8)** tracker with:

- **Persistent Native Memory:** Auto-saves logs, checked exercises, last weights, and body metrics to `Documents/aesthetic_mode_on_state.json` + `UserDefaults` so your data survives 7-day sideload refreshes.
- **iOS Files App Access:** `UIFileSharingEnabled` is enabled — your state file is visible under **Files → On My iPhone/iPad → Aesthetic Mode**.
- **Native Share Sheet Backup & Restore:** Export `.json` backups or `.csv` logs via the iOS Share Sheet, restore from `.json` or pasted JSON code, and export clean PDFs via native iOS Print.
- **100% Offline:** Zero external scripts or internet dependency required.

---

## Option A — Build the `.ipa` Locally on macOS (Fastest, ~30 seconds)

Requires Xcode installed from the Mac App Store.

```bash
chmod +x build_ipa.sh
./build_ipa.sh
```

This outputs **`AestheticModeON.ipa`** in the project folder.

---

## Option B — Build the `.ipa` in the Cloud (GitHub Actions, Free)

1. Create a new GitHub repository and upload all files from this folder (including the hidden `.github/workflows/build-ipa.yml`).
2. Open the **Actions** tab in GitHub → wait ~2 minutes for **Build Unsigned iOS IPA** to finish.
3. Download the **`AestheticModeON-IPA`** artifact and unzip it to get **`AestheticModeON.ipa`**.

---

## Sideloading `AestheticModeON.ipa`

- **Sideloadly (macOS/Windows):** Drag `AestheticModeON.ipa` into Sideloadly, connect your iPhone/iPad, enter your Apple ID, and click **Start**.
- **AltStore / SideStore:** Save `AestheticModeON.ipa` to your iPhone/iPad **Files** app → open AltStore/SideStore → **My Apps** → **`+`** → select `AestheticModeON.ipa`.
- **TrollStore:** Share `AestheticModeON.ipa` directly to TrollStore for permanent installation.
