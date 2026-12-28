# Samrajya Siege — Godot 4 Android Starter Guide

A **runnable 2.5D isometric Castle Siege starter project** built for **Godot 4** (free MIT, lightweight, Android-ready), inspired by Microsoft's discontinued *Age of Empires: Castle Siege*.

Zero external PNG files are needed to run — every isometric tile, castle Keep, dome, tower, war elephant, Ratha chariot, rocket cart, hero aura, and glowing blue drag-to-rally arrow renders procedurally in code so you can play immediately!

---

## Included Playable Empires (14 Flagships!)
**Bharat (Mahabharata to 1900s):**
1. **Gupta Empire** — *The Golden Bird (Sone Ki Chidiya)* (`Swarna Rajwada`, Gupta Lancers, Golden General + *Swarna Aegis*, **+20% Gold & Food**)
2. **Maratha Empire** — *Guardians of Sahyadri* (`Sahyadri Gad`, Mavala Raiders, Sahyadri Chief + *Ganimi Kava*, **+15% Raid Loot**)
3. **Kuru / Indraprastha** — *Mahabharata Epic Era* (`Mayasabha Palace`, Ratha Chariots, Ratha Champion + *Arrow Storm*, **+15% Ranged Attack**)
4. **Maurya Empire** — *Unifiers of Jambudvipa* (`Pataliputra Citadel`, Gaja War Elephants, Imperial Marshal + *Royal Warcry*, **+15% Wall & Keep HP**)
5. **Chola Empire** — *Masters of the Eastern Seas* (`Brihadeeswara Fort`, Velai Guard, Chola Admiral + *Tidal Charge*, **+15% Stone & Wood**)
6. **Rajput Kingdoms** — *Lions of Mewar & Marwar* (`Chittorgarh Keep`, Khanda Knights, Mewar Champion + *Valor Strike*, **+15% Melee Armor**)
7. **Vijayanagara Empire** — *City of Victory (Hampi)* (`Hampi Citadel`, Twin-Blade Guard, Tuluva Commander + *Fortress Breaker*, **+15% Siege Damage**)
8. **Ahom Kingdom** — *Unconquered East* (`Rangpur Fortress`, Ahom Skirmisher, Barphukan General + *Ambush Strike*, **+15% Movement Speed**)
9. **Kingdom of Mysore** — *Pioneers of Iron Rockets* (`Srirangapatna Fort`, Mysore Rocketeer, Rocket Marshal + *Rocket Barrage*, **+20% Artillery Splash**)
10. **Sikh Empire** — *Khalsa Sovereign* (`Lahore Citadel`, Nihang Lancer, Khalsa Marshal + *Artillery Salvo*, **+15% Cavalry & Hero HP**)

**Worldwide Empires:**
11. **Byzantine Empire** — *Heirs of Constantinople* (`Imperial Acropolis`, Cataphracts, Strategos + *Greek Fire Blast*, **+15% Tower Damage**)
12. **Roman Empire** — *SPQR Imperial Legions* (`Imperial Castrum`, Legionnaires, Centurion Legate + *Testudo Rally*, **+15% Infantry HP**)
13. **Japanese Shogunate** — *Land of the Rising Sun* (`Himeji Pagoda`, Samurai, Shogun Daimyo + *Iaijutsu Strike*, **+15% Melee Attack Speed**)
14. **Persian Empire** — *Citadel of Kings* (`Persepolis Keep`, Immortal Guard, Satrap Commander + *Solar Salvo*, **+15% Gold Production**)

Includes **9 handcrafted AI fortresses** to siege in `data/campaigns.json`.

---

## Install APK Directly on Your Android Phone (via GitHub Actions — No PC Needed!)
This repo includes `.github/workflows/android-apk.yml`, which automatically builds `samrajya-siege-debug.apk` in the cloud using Godot 4.3:
1. Open the repo on your Android phone → **Actions** tab → latest **Build Android Debug APK** run.
2. Once green, scroll to **Artifacts** → tap **`samrajya-siege-debug-apk`** to download the `.zip`.
3. Extract **`samrajya-siege-debug.apk`** → tap it → allow *"Install unknown apps"* → play!

---

## Step 1: Open & Play on Your Computer (2 Minutes)
1. Download **Godot 4 (Standard Edition, NOT .NET)** from [godotengine.org](https://godotengine.org/download/) (~100 MB, no installer needed).
2. Extract and run Godot 4.
3. Click **Import** → browse to this folder (`samrajya_siege`) → select **`project.godot`** → click **Import & Edit**.
4. Press **F5** (or the **▶ Play** button in the top-right corner).

### Controls
- **Castle Base:**
  - Drag empty ground to pan; Mouse Wheel (or 2-finger pinch on Android) to zoom.
  - Tap a building button on the bottom bar, then tap any green isometric tile to build.
  - Tap an existing building to **Upgrade**, **Remove** (50% refund), or view its attack range ring!
- **Raid Battle (Signature *Castle Siege* Feel):**
  - Tap any squad/Hero button at the bottom, then tap inside the **green outer border** to deploy.
  - **Press and drag from any deployed troop/group** across the map to draw a **glowing blue Rally Arrow** and steer them mid-battle!
  - Tap **HERO ABILITY** once your Hero is deployed to unleash their signature power.

---

## Step 2: Export an Android `.apk` (Beginner Checklist)
1. Install **OpenJDK 17** and **Android Studio** (or Android command-line tools) once so you have the Android SDK (`platform-tools`, `build-tools`, `platforms`).
2. In Godot 4:
   - Go to **Editor → Manage Export Templates → Download and Install**.
   - Go to **Editor → Editor Settings → Export → Android**: set **Java SDK Path** and **Android SDK Path**.
3. Go to **Project → Export → Add... → Android**:
   - Set **Package / Unique Name**: `com.yourname.samrajyasiege`
   - Under **Architectures**, check **`arm64-v8a`** (required for modern Android phones & Google Play).
   - Keep **Screen → Orientation** as **Landscape**.
4. Connect your Android phone with **USB Debugging** enabled, or click **Export Project...** to save a playable `samrajya_siege.apk` and copy it to your phone!

---

## Step 3: How to Add More Empires & Kingdoms
Open `data/empires.json`, `data/units.json`, and `data/campaigns.json`. Copy any existing block and customize its name, era, colors, unique unit, and hero — **no engine code changes needed!** Great next additions:
- **Vijayanagara Empire**, **Ahom Kingdom**, **Kingdom of Mysore** (Mysorean Rocketeers!), **Sikh Empire**
- **Roman Empire**, **Imperial China**, **Japanese Shogunate**, **Persian Empire**, **Britons / Teutonic Order**

---

## Step 4: Replacing Procedural Shapes with High-Res Painted Art
When you're ready to upgrade from procedural isometric graphics to full *Castle Siege*-style painted sprites:
- Create PNG sprites in a `2:1` isometric angle and drop them into `res://assets/sprites/`.
- In `scripts/entities/IsoBuilding.gd` and `scripts/entities/IsoUnit.gd`, swap the `_draw()` block for a `Sprite2D` child node keyed by `empire_id + "_" + building_id` (falling back to procedural `_draw()` for any asset not drawn yet!).

---

## Project File Map
- `project.godot` — Landscape Android configuration + autoload singletons
- `scenes/Main.tscn` — Root scene
- `data/empires.json` — 7 playable empires & color palettes
- `data/buildings.json` — Keep, Walls, Archer/Cannon/Agni Fire Towers, Economy buildings
- `data/units.json` — Core troops, Gaja Elephant, Rocket Cart, unique units & Heroes
- `data/campaigns.json` — 5 handcrafted AI castles to siege
- `scripts/autoload/` — `IsoMath.gd`, `GameData.gd`, `GameState.gd` (with JSON save + offline income)
- `scripts/camera/TouchCamera.gd` — Pinch zoom, drag pan, screen shake
- `scripts/entities/` — `IsoBuilding.gd`, `IsoUnit.gd`, `Projectile.gd`
- `scripts/world/` — `BaseWorld.gd`, `RaidWorld.gd`, `Main.gd`
- `scripts/ui/HUD.gd` — Responsive Landscape Android HUD
