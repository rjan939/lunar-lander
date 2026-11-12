#include <stdio.h>

/*
 * Lunar Lander: small physics and fuel reference
 *
 * Fixed-point scale: 100
 *   100 stored units = 1.00 display unit
 *
 * Downward is positive.
 * Each loop iteration represents one fixed physics update.
 */

int main(void)
{
    const int gravity = 10;             // +0.10 per update
    const int thrust_acceleration = 20; // -0.20 per update
    const int fuel_per_update = 5;

    int position = 1000; // 10.00 display units
    int velocity = 0;    // 0.00 display units per update
    int fuel = 100;

    /*
     * Change this to 0 to test gravity alone.
     * Set it to 1 to test gravity with thrust.
     */
    int thrust_requested = 1;

    printf("Update | Position | Velocity | Fuel\n");
    printf("   0   | %8d | %8d | %4d\n",
           position, velocity, fuel);

    for (int update = 1; update <= 3; update++) {
        int acceleration = gravity;

        /*
         * Apply thrust only if enough fuel remains
         * for this update.
         */
        if (thrust_requested && fuel >= fuel_per_update) {
            acceleration -= thrust_acceleration;
            fuel -= fuel_per_update;
        }

        velocity += acceleration;
        position += velocity;

        printf("   %d   | %8d | %8d | %4d\n",
               update, position, velocity, fuel);
    }

    return 0;
}