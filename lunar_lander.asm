# Lunar Lander - Week 3 Checkpoint
#
# RARS Bitmap Display settings:
#   Unit width:      8
#   Unit height:     8
#   Display width:   512
#   Display height:  256
#   Base address:    0x10010000 (static data)
#
# Logical display grid: 64 columns x 32 rows
#
# Controls:
#   A = move left
#   D = move right
#   W = turn thrust on
#   S = turn thrust off
#   R = restart after landing or crashing
#   Q = quit
#
# Game states:
#   0 = playing
#   1 = landed
#   2 = crashed


.data
.align 2

# 64 * 32 display units * 4 bytes per unit = 8192 bytes
framebuffer: .space 8192

fuel:       .word 100
game_state: .word 0


.text
.globl main

main:
    # ------------------------------------------------
    # CONSTANT ADDRESSES AND DISPLAY SETTINGS
    # ------------------------------------------------

    la s0, framebuffer          # Framebuffer base address
    li s3, 64                   # Display width in logical units

    li s4, 0x00FFFFFF           # White: active lander
    li s5, 0x0000FF00           # Green: landing pad

    li s6, 0xFFFF0000           # Keyboard receiver control
    li s7, 0xFFFF0004           # Keyboard receiver data


# ----------------------------------------------------
# INITIALIZE OR RESTART THE GAME
# ----------------------------------------------------

initialize_game:
    # Clear all 64 x 32 display units to black.
    mv t0, s0
    li t1, 2048                 # Number of display units

clear_screen_loop:
    sw zero, 0(t0)
    addi t0, t0, 4
    addi t1, t1, -1
    bnez t1, clear_screen_loop

    # Lander starting position.
    li s1, 30                   # Horizontal position
    li s2, 5                    # Whole-number drawing row

    # Vertical position and velocity use a scale of 100.
    li s8, 500                  # Vertical position = 5.00
    li s9, 0                    # Vertical velocity = 0.00
    li s10, 0                   # Thrust off

    # Reset fuel.
    la t0, fuel
    li t1, 100
    sw t1, 0(t0)

    # Reset game state to playing.
    la t0, game_state
    sw zero, 0(t0)


    # ------------------------------------------------
    # DRAW LANDING PAD
    #
    # The pad occupies columns 20 through 43 on row 30.
    # ------------------------------------------------

    li t0, 20                   # Current pad column
    li t1, 30                   # Pad row

draw_pad_loop:
    # Address = framebuffer + 4 * (row * width + column)
    mul t2, t1, s3
    add t2, t2, t0
    slli t2, t2, 2
    add t3, s0, t2

    sw s5, 0(t3)                # Draw green unit

    addi t0, t0, 1
    li t4, 44
    blt t0, t4, draw_pad_loop


    # ------------------------------------------------
    # DRAW INITIAL LANDER
    # ------------------------------------------------

    mv a0, s1                   # x
    mv a1, s2                   # y
    mv a2, s4                   # white
    jal ra, draw_lander

    # Draw the initial full fuel bar.
    jal ra, draw_fuel_bar


# ----------------------------------------------------
# MAIN GAME LOOP
# ----------------------------------------------------

game_loop:
    # Save the old x coordinate.
    # s2 still contains the old drawing row.
    mv s11, s1

    # Check whether a key is available.
    lw t0, 0(s6)
    andi t0, t0, 1
    beqz t0, check_game_state

    lw t1, 0(s7)                # Read key

    li t2, 'q'
    beq t1, t2, exit_program

    # R restarts after a landing or crash.
    li t2, 'r'
    beq t1, t2, restart_requested

    # Other controls are accepted only during play.
    la t0, game_state
    lw t0, 0(t0)
    bnez t0, check_game_state

    li t2, 'a'
    beq t1, t2, move_left

    li t2, 'd'
    beq t1, t2, move_right

    li t2, 'w'
    beq t1, t2, thrust_on

    li t2, 's'
    beq t1, t2, thrust_off

    j check_game_state


restart_requested:
    la t0, game_state
    lw t0, 0(t0)

    # Ignore R while the game is still active.
    beqz t0, check_game_state
    j initialize_game


move_left:
    beqz s1, check_game_state
    addi s1, s1, -1
    j check_game_state


move_right:
    # Lander is 3 units wide: x may be 0 through 61.
    li t0, 61
    bge s1, t0, check_game_state
    addi s1, s1, 1
    j check_game_state


thrust_on:
    li s10, 1
    j check_game_state


thrust_off:
    li s10, 0


check_game_state:
    la t0, game_state
    lw t0, 0(t0)

    # Once landed or crashed, stop updating physics.
    bnez t0, wait_for_next_loop


# ----------------------------------------------------
# VERTICAL PHYSICS AND FUEL
#
# Position and velocity use a scale of 100.
# Gravity = +10 per update.
# Thrust acceleration = -20 per update.
# ----------------------------------------------------

update_physics:
    li t0, 10                   # Start with gravity

    # No fuel is consumed when thrust is off.
    beqz s10, apply_acceleration

    la t1, fuel
    lw t2, 0(t1)

    # Each thrust update requires 5 fuel units.
    li t3, 5
    blt t2, t3, out_of_fuel

    # Apply thrust and consume fuel.
    addi t0, t0, -20
    addi t2, t2, -5
    sw t2, 0(t1)

    # The last 5 units still provide one thrust update.
    # Turn thrust off for subsequent updates.
    bnez t2, apply_acceleration
    li s10, 0
    j apply_acceleration


out_of_fuel:
    li s10, 0                   # Disable thrust
    # Gravity remains active.


apply_acceleration:
    add s9, s9, t0              # velocity += acceleration
    add s8, s8, s9              # position += velocity


# ----------------------------------------------------
# SCREEN CEILING
# ----------------------------------------------------

check_ceiling:
    bgez s8, check_ground

    li s8, 0                    # Clamp position at top
    li s9, 0                    # Stop upward velocity


# ----------------------------------------------------
# GROUND CONTACT
#
# Pad is on row 30.
# Lander is one unit tall, so contact occurs when its
# top row reaches y = 29.00.
# ----------------------------------------------------

check_ground:
    li t0, 2900                 # 29.00 scaled by 100
    blt s8, t0, draw_updated_state

    li s8, 2900                 # Place lander at contact

    # Evaluate the landing BEFORE resetting velocity.
    # Pad spans x = 20 through x = 43.
    # Lander spans x = s1 through x = s1 + 2.
    #
    # Therefore, the complete lander fits on the pad
    # when 20 <= s1 <= 41.

    li t0, 20
    blt s1, t0, set_crashed

    li t0, 41
    blt t0, s1, set_crashed

    # Safe vertical landing speed is at most 60,
    # which represents 0.60 units per update.
    #
    # A negative velocity is upward and is not treated
    # as a safe downward landing in this contact check.
    bltz s9, set_crashed

    li t0, 60
    blt t0, s9, set_crashed

    j set_landed


set_landed:
    la t0, game_state
    li t1, 1
    sw t1, 0(t0)

    li s9, 0                    # Stop vertical motion
    li s10, 0                   # Turn thrust off
    j draw_updated_state


set_crashed:
    la t0, game_state
    li t1, 2
    sw t1, 0(t0)

    li s9, 0                    # Stop vertical motion
    li s10, 0                   # Turn thrust off


# ----------------------------------------------------
# ERASE OLD LANDER AND DRAW UPDATED STATE
# ----------------------------------------------------

draw_updated_state:
    # Erase the lander at its previous location.
    mv a0, s11
    mv a1, s2
    li a2, 0                    # Black
    jal ra, draw_lander

    # Convert scaled position to a whole-number row.
    li t0, 100
    div s2, s8, t0

    # Choose color based on game state.
    la t0, game_state
    lw t0, 0(t0)

    li t1, 1
    beq t0, t1, choose_landed_color

    li t1, 2
    beq t0, t1, choose_crashed_color

    mv a2, s4                   # Playing: white
    j draw_current_lander


choose_landed_color:
    li a2, 0x0000FF00           # Landed: green
    j draw_current_lander


choose_crashed_color:
    li a2, 0x00FF0000           # Crashed: red


draw_current_lander:
    mv a0, s1
    mv a1, s2
    jal ra, draw_lander

    # Draw the initial full fuel bar.
    jal ra, draw_fuel_bar


# ----------------------------------------------------
# PACE THE LOOP
# ----------------------------------------------------

wait_for_next_loop:
    li a0, 100                  # Request 100 ms pause
    li a7, 32                   # RARS sleep service
    ecall

    j game_loop


# ----------------------------------------------------
# DRAW LANDER
#
# Inputs:
#   a0 = leftmost x coordinate
#   a1 = y coordinate
#   a2 = color
#
# The lander is three horizontal logical units.
# ----------------------------------------------------

draw_lander:
    # Address = framebuffer + 4 * (y * width + x)
    mul t0, a1, s3
    add t0, t0, a0
    slli t0, t0, 2
    add t1, s0, t0

    sw a2, 0(t1)
    sw a2, 4(t1)
    sw a2, 8(t1)

    ret

# ----------------------------------------------------
# DRAW FUEL BAR
#
# The bar occupies columns 2 through 21 on row 1.
#
# Each square represents 5 fuel units:
#   100 fuel -> 20 green squares
#    50 fuel -> 10 green squares
#     0 fuel ->  0 green squares
#
# Unfilled squares are dark gray.
#
# Clobbers: t0 through t6
# ----------------------------------------------------

draw_fuel_bar:
    # Read current fuel.
    la t0, fuel
    lw t1, 0(t0)

    # Number of filled squares = fuel / 5.
    li t2, 5
    div t3, t1, t2              # t3 = filled-square count

    # Calculate the address of (x = 2, y = 1):
    #
    # index = 1 * 64 + 2 = 66
    # byte offset = 66 * 4 = 264

    li t4, 264
    add t4, s0, t4              # Address of first bar square

    li t5, 0                    # Current bar-square index

fuel_bar_loop:
    # Choose green if index < filled-square count.
    blt t5, t3, fuel_square_filled

    # Empty part of the bar is dark gray.
    li t6, 0x00303030
    j write_fuel_square

fuel_square_filled:
    li t6, 0x0000FF00           # Green

write_fuel_square:
    sw t6, 0(t4)

    addi t4, t4, 4              # Move to next display unit
    addi t5, t5, 1

    li t6, 20
    blt t5, t6, fuel_bar_loop

    ret


exit_program:
    li a7, 10
    ecall