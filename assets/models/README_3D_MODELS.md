# Drop-In 3D Models Guide (`res://assets/models/`)

Samrajya Siege 3D automatically checks this folder for `.glb` or `.gltf` files.
If a file matches one of the keys below, the game loads **your rigged 3D model** (and plays `"idle"`, `"walk"`, or `"attack"` animations if an `AnimationPlayer` is present!) with **zero code changes**.

## Building Model Filenames
- `keep_gupta.glb`, `keep_maratha.glb`, `keep_rajput.glb`, `keep_japanese.glb`, or generic `keep.glb`
- `archer_tower.glb`
- `cannon_tower.glb`
- `fire_tower.glb`
- `gold_mint.glb`
- `farm.glb`, `lumber_mill.glb`, `quarry.glb`

## Unit & Hero Model Filenames
- `swordsman.glb`
- `archer.glb`
- `war_elephant.glb`
- `ratha_chariot.glb`
- `rocket_cart.glb`
- `gupta_lancer.glb`, `mavala.glb`, `khanda_warrior.glb`, `samurai.glb`, `legionnaire.glb`, `cataphract.glb`
- `hero_gupta.glb`, `hero_maratha.glb`, `hero_indraprastha.glb`, `hero_rajput.glb`, etc.

## Best Free Sources (Commercial-Safe CC0 / Mixamo)
- **Mixamo** (`mixamo.com`) — free rigged medieval knights, archers, & motion-captured walk/run/attack/death animations (export FBX → convert to `.glb` in Blender)
- **Quaternius** (`quaternius.com`) — free stylized 3D medieval buildings, castles, knights, horses, trees (CC0)
- **Kenney** (`kenney.nl`) — free 3D Castle Kit & Nature Kit (CC0, already `.glb`!)
- **Sketchfab** — filter **Downloadable + CC0 / CC-BY** for Indian forts, elephants, chariots, temples, and cannons
