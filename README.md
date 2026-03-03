# Godot Save & Load System

A Godot 4.6 project demonstrating three different approaches to saving and loading game data:

- **JSON** — Human-readable `.json` files
- **FileAccess** — Binary `.dat` files using `store_var` / `get_var`
- **Resource** — Godot `.tres` files using `ResourceSaver` / `ResourceLoader`

Switch between methods by changing the `method` export on the `SaveManager` autoload.

Built as a companion to [the video](https://youtu.be/LpG_UynZqxE). Feel free to use this as a starting point for your own projects.
