# Snake in Progress OpenEdge ABL

The classic Snake game, written in Progress OpenEdge ABL. It runs in the
Windows GUI client and uses only classic ABL widgets: no .NET, no OCX
controls, no add-ons. The whole game is one file, [`snake.p`](snake.p).

## Requirements

- Progress OpenEdge with the Windows GUI client (`prowin`). Tested on 12.8.
- No database needed.

## Run it

From a command prompt in this folder:

```
prowin -p snake.p
```

Or open `snake.p` in the Procedure Editor or AppBuilder and run it (F2).
When the game ends, your editor session stays open.

## How to play

| Key        | Action          |
|------------|-----------------|
| Arrow keys | Steer           |
| P          | Pause / resume  |
| ESC        | Quit            |

- Eat the red food to grow. Each bite scores a point.
- The snake speeds up a little with every bite.
- You can't turn straight back onto yourself.
- Hitting a wall or your own body ends the game, then you can play again.
- The score is shown in the window title.

## How it works

- **The board** is one window with one frame: 30 x 20 cells of 16 pixels.
- **Every snake segment is a `RECTANGLE` widget.** A move redraws nothing:
  the tail rectangle jumps to the new head cell, so each tick changes only
  one or two widgets.
- **The game loop.** Classic ABL has no timer, so the loop waits with
  `WAIT-FOR "U1" OF hGameWindow PAUSE <seconds left until the next tick>`
  and keeps time with `ETIME`. `PAUSE` accepts fractions of a second in the
  GUI client.
- **Controls** are `ON CURSOR-UP ANYWHERE` triggers (and the like). A key
  press applies `U1` to the window, which ends the wait early, so steering
  responds at once.
- **Collisions** are checked against one flag per board cell, so testing for
  a wall or the snake's own body is a single lookup.
- **The snake** is stored in a ring buffer of cell positions and widget
  handles. Its length is limited only by the board size.

## Tweaking

The settings are preprocessor names at the top of `snake.p`:

| Name          | Default | Meaning                                      |
|---------------|---------|----------------------------------------------|
| `COLS`, `ROWS`| 30, 20  | Board size in cells                          |
| `CELL`        | 16      | Cell size in pixels                          |
| `BOARD-W`, `BOARD-H` | 480, 320 | Window size: `COLS * CELL` by `ROWS * CELL` |
| `MAX-LENGTH`  | 600     | `COLS * ROWS`                                |
| `START-SPEED` | 150     | Milliseconds per move at the start           |
| `MIN-SPEED`   | 60      | Fastest the snake gets                       |
| `COLOR-*`     | 0, 2, 10, 12 | Entries of the session colour table      |

If you change the board size, update `BOARD-W`, `BOARD-H` and `MAX-LENGTH`
to match.

## Built with

Progress OpenEdge 12.8 ABL, with Claude Code as an AI pair programmer.
