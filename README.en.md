# TITAN ARENA

[Русская версия](README.md)

We were testing our own AI harness and a local language model on a home computer. The result was an experimental 3D arena shooter inspired by classic Quake and Unreal Tournament gameplay.

The first English-language task was to create a futuristic 3D arena in Godot, without combat mechanics. The second asked the model to turn that scene into a playable single-player shooter. Further development took place through short interactive messages in Russian. The human operator played the game, tested it and reported issues; the local model made the technical and artistic decisions.

The model created scenes, geometry, materials, textures, lighting, sounds and game mechanics, ran the engine, inspected screenshots, and corrected defects. Later it used a browser to look for visual references. No manual gameplay-code fixes were made while preparing this publication.

## Experiment environment

| Component | Configuration |
|---|---|
| Model | Qwen4-35B-A3B-UD-IQ3_XXS |
| Inference engine | Strata |
| Backend | AMD HIP / ROCm |
| API | Local OpenAI-compatible |
| Context | 131,072 tokens |
| Reasoning effort | High |
| CPU | AMD Ryzen 7 5700X |
| GPU | AMD Radeon RX 7800 XT, 16 GB VRAM |
| RAM | 64 GB |
| OS | Ubuntu 24.04 LTS |
| Game engine | Godot 4.7.2 |
| Game code | GDScript, native Godot scenes and shaders |
| Project renderer | GL Compatibility |
| Tools | Bash, Vision, Google Chrome, Chrome DevTools MCP, Git |

The model worked in a separate isolated environment with native context-window rotation without compaction, action logging and interactive operator steering. A separate graphical display was also used during development. The published game does not require the model, Strata, the browser or the AI harness to run.

## Recorded results — December 13, 2026

| Metric | Value |
|---|---:|
| Journal event span | 4 h 27 min 39 s |
| Completed model calls | 405 |
| Total input tokens | 27,486,352 |
| Cached input tokens | 27,077,524 |
| Input cache hit rate | 98.51% |
| Output tokens | 443,266 |
| Reasoning tokens (separate journal field) | 279,726 |
| Sum of model-call latencies | 1 h 47 min 7 s |
| Tool calls | 398 |
| Bash | 345 |
| Vision | 53 |
| Chrome MCP invocations within Bash | 14 |
| Context-window rotations | 6 |
| Operator messages in journal | 17 |
| Local development Git commits | 13 |

The event span includes tool activity and operator pauses. Input tokens are cumulative across calls, not the size of a single context window. Reasoning tokens are not added to output tokens to avoid double counting. Chrome MCP invocations include discovery and unsuccessful attempts and are already counted within Bash calls. These metrics come from the development journal, not a separate benchmark.

## Game features

A futuristic arena, platforms, bridges and teleportation portals; first-person movement and jumping; energy weapons and enemies; five enemy waves; health, armor, ammunition and respawning; HUD, menus, settings and procedural sound effects.

## Run

Open `project.godot` in Godot 4.7.2, let the editor import the assets, and press F5. Alternatively, if your installed engine is available as `godot`, run from the repository root:

```sh
godot --editor --path . --import
godot --path .
```

No external plugins or libraries are specified for running the game. The Godot executable is not bundled.

| Control | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Left mouse button | Blaster |
| Right mouse button | Beam weapon |
| Esc | Menu/pause, exit from main menu |

## Publication notes

This is an experiment, not a commercial game or a claim that every game mechanic is bug-free. The operator accepted the harness experiment; the final revision has not been independently replayed after its last fix. The model's diagnostic and test functions remain in the code.

This is a snapshot of the game directory from local commit `3a3a340da6355de77bfe977ea29475ac760e882d`. Publication preparation excluded only the standalone debug scene `scenes/debug_cam.tscn` and generated `live_dump.txt`, and added documentation and `.gitignore`. Game scripts, runtime scenes and assets remain unchanged. Local development history, private logs and system settings are not included. The original workspace's asset generators are outside this snapshot; the development journal records procedural creation of textures and sounds during the experiment.

No separate project license has been selected. Publicly visible source does not itself grant a license to use or redistribute it.

We were just testing a harness and a local model, and ended up with this game. :)
