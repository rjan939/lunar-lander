# Lunar Lander — Week 2 Design Document

**Course:** CPE 2300  
**Team members:** Ryan Jan and Matthew Toro  
**Environment:** RARS

## Project Overview

We will build a Lunar Lander game in RISC-V assembly. The player will control a spacecraft as it descends toward a landing pad.

The game will simulate gravity, thrust, horizontal movement, and limited fuel. It will determine whether the lander touches down safely or crashes, display the result, and allow the player to restart.

## Inputs and Outputs

### Inputs

The player will use keyboard commands to:

- Control vertical thrust.
- Control horizontal movement.
- Restart the game after a landing or crash.

The exact keys and their behavior will be chosen after testing the RARS keyboard tool.

### Outputs

The RARS Bitmap Display will show:

- The lander.
- The landing pad.
- Game indicators, such as remaining fuel.
- A visible indication of whether the lander landed safely or crashed.

## Game State

| Variable | Purpose |
| --- | --- |
| `x` | Horizontal position of the lander |
| `y` | Vertical position of the lander |
| `vx` | Horizontal velocity of the lander |
| `vy` | Vertical velocity of the lander |
| `fuel` | Remaining fuel |
| `thrust` | Current vertical thrust setting |
| `game_status` | Whether the game is playing, landed, or crashed |

## Coordinate System

The display's top-left corner will represent `(0, 0)`.

- The `x` coordinate increases to the right.
- The `y` coordinate increases downward.
- Positive vertical velocity means the lander is moving downward.
- Vertical thrust acts upward.

The lander's position will initially represent its top-left corner. Its bottom edge will be used when checking for ground contact.

## Game Loop

The planned game loop is:

```text
Initialize game state

While the game is active:
    Read player input
    Determine available thrust based on fuel
    Update velocity and position
    Update fuel
    Check for ground contact
    Draw the updated game state
    Pace the loop

Display the landing or crash result
Wait for the player to restart
```

The exact order of fuel consumption and physics updates will be finalized and tested during development.

## Physics Model

Gravity increases downward velocity, while vertical thrust acts upward. For a fixed update interval, the initial vertical motion model is:

```text
vertical acceleration = gravity - thrust acceleration

new vertical velocity =
    old vertical velocity + vertical acceleration × time step

new vertical position =
    old vertical position + new vertical velocity × time step
```

Horizontal motion will be updated using horizontal velocity and the player's controls.

We plan to use **scaled integers** to represent fractional positions and velocities. The scale, update interval, fuel consumption rate, and other numerical constants will be selected and tested during development.

## Landing and Crash Conditions

When the lander reaches the ground, the game will check:

1. Whether the lander is within the landing pad's boundaries.
2. Whether its vertical speed is within the safe limit.
3. Whether its horizontal speed is within the safe limit.

If the landing conditions are met, the game will display a successful landing. Otherwise, it will display a crash.

The exact pad boundaries and safe-speed limits have not yet been selected.

## Planned Functions

| Function | Purpose |
| --- | --- |
| `initialize_game` | Set the starting game state. |
| `read_input` | Read and interpret player commands. |
| `update_physics` | Update the lander's velocity and position. |
| `update_fuel` | Consume fuel and prevent thrust when fuel is exhausted. |
| `check_landing` | Detect ground contact and determine whether the lander landed or crashed. |
| `draw_game` | Draw the lander, landing pad, and game indicators. |
| `restart_game` | Restore the starting game state. |

These function names and responsibilities may change during implementation.

## Register Allocation and Memory Map

The following are initial plans. The tables will be updated to match the working program.

| Resource | Planned Use |
| --- | --- |
| Argument and temporary registers | Pass values to routines and perform calculations. |
| Saved registers | Hold values that must remain available across function calls, following the calling convention. |
| Stack | Save return addresses and registers where needed by functions. |
| Game-state memory | Store position, velocity, fuel, thrust, and game status. |
| Bitmap Display region | Store the colors used to draw the game. |
| Keyboard device registers | Read player input. |

The exact registers, memory addresses, display dimensions, and stack usage will be documented after the first working slice is implemented in RARS.

## Advanced Concepts

The project is planned to use at least three advanced concepts:

1. **Functions:** Separate routines for input, physics, drawing, landing detection, and restart.
2. **Stack:** Preserve return addresses and saved registers in functions where needed.
3. **Memory-mapped I/O:** Interact with the display and keyboard tools.
4. **Fixed-point arithmetic:** Use scaled integers to represent fractional motion.

## Week 2 Working Slice

The first implementation target is to:

1. Display a simple lander and landing pad in RARS.
2. Detect keyboard input.
3. Use a keyboard command to make the lander visibly respond.
4. Develop and hand-check pseudocode or a C reference for motion and fuel.

## Work Division

- **Ryan Jan:** Initially focus on lander motion, physics, and fuel.
- **Matthew Toro:** Initially focus on the RARS display and keyboard input.
- **Both members:** Collaborate on integration, landing detection, testing, and debugging.

This division is tentative and may change as development progresses.

## Testing

Initial tests will verify that:

- The lander and landing pad appear at their intended positions.
- Keyboard input produces the expected visible response.
- Motion calculations match hand-calculated values.
- Fuel decreases according to the selected rule and does not fall below zero.
- The game distinguishes safe landings from crashes.
- Restart restores the initial game state.

Exact starting conditions, actions, and expected results will be documented in the test plan.

## Current Status

This document describes the proposed design. The working slice and tests have not yet been completed.

## Current Register Allocation

| Register | Current purpose |
| --- | --- |
| `s0` | Framebuffer base address |
| `s1` | Lander's horizontal position |
| `s2` | Lander's whole-number drawing row |
| `s3` | Display width: 64 logical units |
| `s4` | Lander color |
| `s5` | Landing-pad color |
| `s6` | Keyboard receiver control address |
| `s7` | Keyboard receiver data address |
| `s8` | Vertical position, scaled by 100 |
| `s9` | Vertical velocity, scaled by 100 |
| `s10` | Thrust setting: 0 = off, 1 = on |
| `s11` | Previous horizontal position, used when erasing |
| `t0`–`t4` | Temporary calculations and comparisons |
| `a0`–`a2` | Arguments for drawing and RARS services |
| `ra` | Function return address |
| `sp` | Stack pointer |

## Current Memory Map

| Address or region | Purpose |
| --- | --- |
| `0x10010000` onward | Framebuffer, assuming `framebuffer` is placed at the configured static-data base |
| 8,192 bytes from framebuffer base | Space for 64 × 32 logical display units, at 4 bytes per unit |
| `0xFFFF0000` | Keyboard receiver control register |
| `0xFFFF0004` | Keyboard receiver data register |
| Stack | Saves return addresses for routines that need them |

## Physics Reference and Initial Tests

The C reference uses a scale of 100 for vertical position and velocity. With initial position 1000, velocity 0, and gravity 10 per update:

- With thrust off, the expected state after three updates is position 1060, velocity 30, and unchanged fuel of 100.
- With thrust on, using thrust acceleration 20 and fuel consumption 5 per update, the expected state after three updates is position 940, velocity -30, and fuel 85.

The current RARS working slice displays a lander and pad, responds to horizontal input, and uses gravity and toggleable vertical thrust. Fuel consumption is currently modeled in the C reference but is not yet implemented in the RARS program.