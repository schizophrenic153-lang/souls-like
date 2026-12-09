# Dark Souls-like - Low-End PC Target

**Target Hardware:** i5-3450 / GT 710 2GB / 4-8GB RAM / OpenGL 3.3  
**Goal:** 720p @ 30fps on integrated graphics (Intel UHD 620 / AMD Vega 8)

---

## 🚀 Quick Start (Cloud Development)

### 1. Create GitHub Repository
```bash
# On your local PC (one-time)
cd C:\Users\Gurpreet\Game
git init
git add .
git commit -m "Initial scaffold"
gh repo create souls-like --public --source=. --push
```

### 2. Open in GitHub Codespaces
1. Go to your repo on GitHub
2. Click **Code → Codespaces → Create codespace on main**
3. Wait ~2 minutes for Godot to install
4. Open `scenes/main/main.tscn` → Press **F6** to run

### 3. Test Locally (Your GT 710 PC)
**Option A: GitHub Actions (Recommended)**
1. Push any change to `main`
2. Go to **Actions** tab → Wait for "Export Windows" to complete
3. Click **Artifacts → windows-build** → Download ZIP
4. Extract and run `game.exe` on your PC

**Option B: GitHub Releases**
1. Tag a release: `git tag v0.1.0 && git push origin v0.1.0`
2. Go to **Releases** → Download `game.exe`

---

## 🎮 Controls (Greybox Prototype)

| Action | Key |
|--------|-----|
| Move | WASD |
| Sprint | Hold Shift |
| Light Attack | Left Click |
| Heavy Attack | Right Click |
| Dodge / Jump | Space |
| Block | Q |
| Interact | E |
| Lock-on | Tab |
| Cycle Target | Q/E (while locked) |
| Pause | Escape |

---

## 🏗️ Project Structure

```
├── .devcontainer/          # Codespace config (Godot 4.3 install)
├── .github/workflows/      # Auto-export on push
├── scripts/
│   ├── autoload/           # Global singletons
│   │   ├── combat.gd       # Combat state machine
│   │   ├── stats.gd        # Health/Stamina/Focus
│   │   ├── save_system.gd  # Binary save/load
│   │   ├── camera_manager.gd # Lock-on camera
│   │   ├── input_manager.gd  # Input buffering
│   │   └── audio_manager.gd  # SFX pooling
│   ├── enemy.gd            # Basic enemy AI
│   └── enemy_spawner.gd    # Test spawner
├── scenes/
│   ├── main/main.tscn      # Entry scene
│   ├── player/player.tscn  # Player with stats, camera, hitbox
│   └── enemy/enemy.tscn    # Enemy with hitbox
├── project.godot           # GT 710 optimized settings
├── export_presets.cfg      # 512px texture limit (keep local!)
└── .gitignore
```

---

## ⚙️ GT 710 Optimizations (Already Configured)

| Setting | Value | Location |
|---------|-------|----------|
| Rendering Method | Mobile | `project.godot` |
| Shadows | Disabled | `project.godot` |
| Max Lights | 8 | `project.godot` |
| Texture Max Size | 512px | `export_presets.cfg` |
| Physics FPS | 30 | `project.godot` |
| Anisotropic Filtering | Off | `project.godot` |

---

## 🧪 Testing Checklist

Before pushing, verify in Codespaces:
- [ ] Scene runs without errors (F6)
- [ ] Player moves, attacks, dodges, blocks
- [ ] Lock-on works (Tab to target enemy)
- [ ] Enemy patrols, chases, attacks
- [ ] Stamina drains/regenerates
- [ ] Health decreases on hit

---

## 📦 Next Steps

1. **Push to GitHub** → Codespaces opens automatically
2. **Test in browser** → F6 to run
3. **Push changes** → GitHub Actions builds Windows EXE
4. **Download artifact** → Play on your GT 710

---

## 🛠️ Asset Pipeline (For Later)

```bash
# Blender → Godot (GT 710 friendly)
# 1. Model ≤ 1.5k tris
# 2. Export GLTF (no tangents, no morph targets)
# 3. Import in Godot: 
#    - Mipmaps: Off
#    - Filter: Nearest (pixel art) or Linear (3D)
#    - Compress: VRAM (ETC2/ASTC)
# 4. Use 512x512 texture atlases
```

---

## 💡 Tips for Low-End Development

- **Codespaces:** 60 hrs/mo free — close tab when not coding
- **GitHub Actions:** 2000 min/mo — builds take ~3 min
- **Local testing:** Download artifact, don't stream
- **Godot editor:** Won't run on GT 710 — that's why we use cloud
- **Export preset:** Keep `export_presets.cfg` local (not committed)

---

## 🐛 Troubleshooting

| Issue | Fix |
|-------|-----|
| Codespace fails to start | Check Actions tab for setup.sh errors |
| Export fails | Verify `export_presets.cfg` exists locally |
| Game crashes on GT 710 | Check `project.godot` has `rendering_method="mobile"` |
| No lock-on | Ensure enemies in "enemies" group, player in "player" group |
| Stamina not draining | Check Stats node attached to Player |"# test" 
