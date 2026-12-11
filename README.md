# Pocket Railways

Run a local railway along Japan’s fictional Aoba Coast and into Kohaku Valley. Both lines share a treasury and keep their own timetables. Watch passengers board, put fares and rent into station districts, and claim dispatch rewards as the network grows.

## Play

[Play in your browser or download the desktop game](https://tastyheadphones.github.io/Pocket-Railways/). The browser edition saves on the current browser and device. Use the desktop edition for the dockable, always-on-top window.

Open the macOS app in `builds/macOS` if you have a local build. To run from source, open `project.godot` in Godot 4.8 and press **F6** from the main scene or **F5** from any scene.

- Select a station marker to invest in its district. Fleet upgrades improve capacity and signalling. The fare selector trades ridership against earnings per ticket.
- In **Expansion**, spend ¥2,200 to reach Mizuki Hill. The ¥3,200 Kohaku Valley charter then opens service between Lantern Works and Kohaku Tea Fields. Use the route button above the map to switch lines. Extending the valley line to Hoshimi Onsen costs ¥4,800.
- Kohaku starts with the 16-seat Reed Railcar. In **Fleet**, ¥2,600 buys the 34-seat Panorama Limited, which earns ¥5 more per ticket and takes 20% longer between stations. You can switch back to the railcar. Train changes take effect at a station.
- **Desktop mode** docks the diorama at the screen edge. **Manage railway** or **F10** returns to the full management window. Settings control the monitor, window width, edge, pinning, and scenery click-through.
- The railway saves locally every 15 seconds, after purchases, and when you close the window. Service can earn fares and rent for up to eight hours away.

## Build and test

Use the Godot 4.8 release and its matching export templates. On the configured Mac, the verified editor binary is at `.godot/local-tools/godot-4.8/native/Godot.app/Contents/MacOS/Godot`. Use that binary if `godot --version` reports an older installation. Run these commands from the repository root.

```sh
godot --headless --editor --import
godot --headless --script res://tests/run.gd
mkdir -p builds/macOS builds/Windows builds/Linux
godot --headless --export-release macOS 'builds/macOS/Pocket Railways.app'
godot --headless --export-release Windows 'builds/Windows/Pocket Railways.exe'
godot --headless --export-release Linux builds/Linux/pocket-railways.x86_64
```

Keep the Windows and Linux executables beside their respective `.pck` files. The macOS preset uses ad-hoc signing for local play. GitHub Actions runs the tests, launches the Linux export, and packages the three desktop archives and a single-threaded Web build. Successful builds on `main` publish the game and downloads together on GitHub Pages. [Build and deployment workflow](.github/workflows/game.yml)

## Editor integration

The local Codex project configuration connects to the Godot AI 4.5.3 signed release through its authenticated stdio bridge. If Godot reopens without the add-on active, enable **Godot AI** in **Project → Project Settings → Plugins**. Use the **Godot AI** dock to check the editor connection. If the MCP tool list has not updated, reload Codex and reopen this project. Use the native Game window instead of game embedding when testing desktop behavior. [Godot AI release and setup](https://github.com/hi-godot/godot-ai/releases/tag/v4.5.3)

The Godot AI plugin and the local MCP configuration are developer-only. Export from a clean checkout or temporarily disable the plugin and remove its `_mcp_game_helper` autoload before using the presets.

The scenery, train artwork, and audio are generated in GDScript. Manrope and the Noto CJK subsets ship under the [SIL Open Font License](assets/fonts/Noto-CJK-OFL.txt).
