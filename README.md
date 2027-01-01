# Playground

A gamemode for Graybox, and the best one to begin with. Collect the coins, throw balls, blow up barrels, and build with crates. It is meant to be read and changed, too: copy
it, and make your own out of it.

## Playing it

**Start New Game** in the menu has a button that installs it, and so does `install dawsonfrakes/playground` in the console. What it needs comes along: its map, the
[garden](https://github.com/dawsonfrakes/garden), and the crates and barrels, [props](https://github.com/dawsonfrakes/props) and
[explosives](https://github.com/dawsonfrakes/explosives).

Without the garden it runs on any other map. Only whoever starts the game needs these files. Those who join get everything from there.

| | |
|---|---|
| left button | throws a ball |
| right button, held | carries a crate or a barrel. The wheel brings it nearer, the left button throws it |
| E | builds |
| F1 | the editor, with the game running beside it |

## With git

In `%LOCALAPPDATA%\Gbox`, or in `~/.local/share/Gbox` on Linux:

    git clone https://github.com/dawsonfrakes/playground gamemodes/playground
    git clone https://github.com/dawsonfrakes/garden maps/garden
    git clone https://github.com/dawsonfrakes/props mounts/dawsonfrakes/props
    git clone https://github.com/dawsonfrakes/explosives mounts/dawsonfrakes/explosives

`gbox.txt` says what this is and what it needs. License: [MIT](LICENSE).
