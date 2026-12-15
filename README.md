# Buzzline

An original one-tap arcade flyer for iPhone. Guide a bumblebee through gaps in crystal
columns over a sunset sky. Native Swift + SpriteKit, 64-bit (arm64), iOS 15+.

## Run it
1. Open `Buzzline.xcodeproj` in Xcode (15 or newer).
2. Select the **Buzzline** target → Signing & Capabilities → choose your Team
   (and change the bundle id `com.example.buzzline` if needed).
3. Pick your iPhone or a simulator and press Run.

## Play
Tap to flap. Pass a column = 1 point. Medals: bronze 10, silver 20, gold 30, platinum 40.
Best score is saved on device.

## Code map
- `GameScene.swift` – game loop, physics, scoring, menus
- `Art.swift` – all graphics, drawn in code at native Retina scale (no image assets)
- `SoundBank.swift` – all sound effects, synthesized at launch (no audio assets)
- `Nodes.swift` – scrolling strips, column pairs + collision, outlined text
- Tuning constants (gravity, flap, speed, gap) are at the top of `GameScene`.

## Getting an .ipa without a Mac
**GitHub Actions (free):** every push to `main` builds `Buzzline-unsigned.ipa`.
Open the repo's **Actions** tab → latest "Build IPA" run → download the artifact.

**Codemagic:** connect this repo in Codemagic and run the `unsigned-ipa` workflow
(`codemagic.yaml`). The `signed-ipa` workflow is for TestFlight/App Store and needs a
paid Apple Developer account connected in Codemagic.

**Installing on your iPhone:** an unsigned IPA must be signed before iOS will run it.
Use Sideloadly or AltStore on a Windows/Linux PC with your free Apple ID
(free-account apps expire after 7 days and need re-signing).
