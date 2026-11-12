# Lunar Lander - First Working Slice
#
# RARS Bitmap Display:
#   Unit width:     8
#   Unit height:    8
#   Display width:  512
#   Display height: 256
#   Base address:   0x10010000 (static data)
#
# Controls:
#   A = move left
#   D = move right
#   W = move up
#   S = move down
#   Q = quit
#
# This version moves the lander directly.
# Gravity, thrust, fuel, and landing detection come later.


.data
.align 2

# Reserve space for 64 x 32 display units.
# Each display unit uses one 4-byte word:
# 64 * 32 * 4 = 8192 bytes.
framebuffer: .space 8192


.text
.globl main

main:
    # ------------------------------------------------
    # INITIAL STATE
    # ------------------------------------------------

    la s0, framebuffer          # Framebuffer base address
    li s1, 30                   # Lander x coordinate
    li s2, 5                    # Lander y coordinate

    li s3, 64                   # Display width in units

    li s4, 0x00FFFFFF           # White: lander color
    li s5, 0x0000FF00           # Green: landing pad color

    li s6, 0xFFFF0000           # Keyboard receiver control
    li s7, 0xFFFF0004           # Keyboard receiver data


    # ------------------------------------------------
    # DRAW LANDING PAD
    #
    # Pad occupies x = 20 through 43 on row y = 30.
    # ------------------------------------------------

    li t0, 20                   # Current pad x coordinate
    li t1, 30                   # Pad y coordinate

draw_pad_loop:
    # Calculate:
    # framebuffer + 4 * (y * width + x)

    mul t2, t1, s3              # y * width
    add t2, t2, t0              # y * width + x
    slli t2, t2, 2              # Convert index to byte offset
    add t3, s0, t2              # Address of display unit

    sw s5, 0(t3)                # Draw one green unit

    addi t0, t0, 1              # Move to next x coordinate
    li t4, 44
    blt t0, t4, draw_pad_loop


    # ------------------------------------------------
    # DRAW INITIAL LANDER
    # ------------------------------------------------

    mv a0, s1                   # x
    mv a1, s2                   # y
    mv a2, s4                   # color
    jal ra, draw_lander


    # ------------------------------------------------
    # MAIN INPUT LOOP
    # ------------------------------------------------

# ------------------------------------------------
    # GAME LOOP
    #
    # 1. Read a key if one is available.
    # 2. Update vertical velocity and position.
    # 3. Erase the old lander.
    # 4. Draw the lander at its new position.
    # 5. Pause, then repeat.
    # ------------------------------------------------

game_loop:
    # Save the old drawing coordinates so we can erase
    # the lander after updating its position.
    mv s11, s1                  # Old x
    mv s2, s2                   # s2 still holds old drawn y


    # ------------------------------------------------
    # CHECK FOR KEYBOARD INPUT
    #
    # If no key is ready, continue to physics rather
    # than waiting. This allows gravity to act even
    # when the player does not press anything.
    # ------------------------------------------------

    lw t0, 0(s6)                # Read keyboard control
    andi t0, t0, 1              # Is a key ready?
    beqz t0, update_physics

    lw t1, 0(s7)                # Read key

    li t2, 'q'
    beq t1, t2, exit_program

    li t2, 'a'
    beq t1, t2, move_left

    li t2, 'd'
    beq t1, t2, move_right

    li t2, 'w'
    beq t1, t2, thrust_on

    li t2, 's'
    beq t1, t2, thrust_off

    j update_physics


move_left:
    # The lander is three units wide.
    beqz s1, update_physics
    addi s1, s1, -1
    j update_physics


move_right:
    li t0, 61
    bge s1, t0, update_physics
    addi s1, s1, 1
    j update_physics


thrust_on:
    li s10, 1
    j update_physics


thrust_off:
    li s10, 0
    j update_physics


    # ------------------------------------------------
    # VERTICAL PHYSICS
    #
    # Same fixed-point constants as the C reference:
    #
    # gravity = +10
    # thrust  = -20 when enabled
    #
    # velocity += acceleration
    # position += velocity
    # ------------------------------------------------

update_physics:
    li t0, 10                   # Start with gravity

    beqz s10, apply_acceleration
    addi t0, t0, -20            # Add upward thrust

apply_acceleration:
    add s9, s9, t0              # velocity += acceleration
    add s8, s8, s9              # position += velocity


    # ------------------------------------------------
    # SCREEN BOUNDARIES
    #
    # The lander is one logical unit tall. The pad is
    # on row 30, so its top row stops at y = 29.
    # ------------------------------------------------

    # Prevent the lander from moving above the screen.
    bgez s8, check_ground
    li s8, 0
    li s9, 0

check_ground:
    li t0, 2900                 # y = 29.00
    blt s8, t0, draw_updated_state

    li s8, 2900                 # Clamp position to ground
    li s9, 0                    # Stop vertical motion


    # ------------------------------------------------
    # ERASE OLD POSITION AND DRAW NEW POSITION
    # ------------------------------------------------

draw_updated_state:
    # Erase using the previous x and y coordinates.
    mv a0, s11
    mv a1, s2
    li a2, 0                    # Black
    jal ra, draw_lander

    # Convert scaled position to an integer drawing row.
    li t0, 100
    div s2, s8, t0

    # Draw using the updated x and y coordinates.
    mv a0, s1
    mv a1, s2
    mv a2, s4                   # White
    jal ra, draw_lander


    # ------------------------------------------------
    # PACE THE LOOP
    # ------------------------------------------------

    li a0, 100                  # Request a 100 ms pause
    li a7, 32                   # RARS sleep service
    ecall

    j game_loop

    # ------------------------------------------------
    # ERASE LANDER
    #
    # Draw the same 3-unit shape in black.
    #
    # This routine calls draw_lander, so it saves ra.
    # ------------------------------------------------

erase_lander:
    addi sp, sp, -16
    sw ra, 12(sp)

    mv a0, s1                   # x
    mv a1, s2                   # y
    li a2, 0                    # black
    jal ra, draw_lander

    lw ra, 12(sp)
    addi sp, sp, 16
    ret


    # ------------------------------------------------
    # DRAW LANDER
    #
    # Inputs:
    #   a0 = top-left x coordinate
    #   a1 = top-left y coordinate
    #   a2 = color
    #
    # Shape: three horizontal display units.
    # ------------------------------------------------

draw_lander:
    # Calculate address of the leftmost lander unit.
    mul t0, a1, s3              # y * width
    add t0, t0, a0              # y * width + x
    slli t0, t0, 2              # index * 4 bytes
    add t1, s0, t0              # framebuffer + offset

    sw a2, 0(t1)                # Left unit
    sw a2, 4(t1)                # Middle unit
    sw a2, 8(t1)                # Right unit

    ret


exit_program:
    li a7, 10
    ecall