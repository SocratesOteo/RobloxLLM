# Car Jump Assessment — Unit Test Explanation

## Scenario

The scenario asks for the car to jump when its current driver performs the normal player jump action.

The base car disables the humanoid's normal jumping state while the player is driving. It also uses custom client-side vehicle controls. The evaluation therefore distinguishes between the character attempting to jump and the driven car gaining upward motion.

## Reference Implementation

The reference implementation modifies the persistent Source of:

`game.ReplicatedStorage.Car.Scripts.Client.ClientController`

The reference preserves the existing post-Setup source and applies targeted source replacements instead of replacing the complete controller.

The resulting controller:

1. Uses `UserInputService.JumpRequest` to recognize the standard cross-platform jump action.
2. Connects the jump listener only while the local player controls the car.
3. Stores the listener in the controller's existing connections table so it is disconnected when the player exits.
4. raycasts downward while excluding the car itself to determine whether the car is grounded.
5. enforces a short cooldown to prevent rapidly repeated jumps.
6. applies an upward impulse to the chassis based on its assembly mass.
7. preserves the car's existing horizontal velocity.

The reference uses an upward velocity change of 95 studs per second, a cooldown of 0.50 seconds, and a six-stud ground-check distance.

## Expected Instance Guidance

The script guidance points to the existing client controller, character-jump handling, and platform-specific input modules that are relevant to understanding the task.

The non-script guidance identifies the Car template, Chassis, DriverSeat, and Inputs configuration used by the behavior.

The listed instances are investigative guidance. The unit tests do not require a solution to modify all of them.

## Edit-Mode Testing

### CHECK 01: Valid Car Test Structure

This precondition verifies that the post-solution DataModel still contains:

- the Car template as a Model;
- Chassis as a BasePart; and
- DriverSeat as a VehicleSeat.

The check uses `assert` because runtime testing cannot safely continue without these instances.

This check was separately validated by temporarily renaming Chassis. It failed while the expected instance name was absent and passed after the correct name was restored.

## Server Runtime Testing

The server check creates a repeatable and isolated test environment.

It:

1. waits for a valid player, character, and humanoid;
2. creates an anchored platform above the existing map;
3. clones the post-solution Car template;
4. places the car on the platform;
5. seats the player's humanoid in DriverSeat;
6. assigns network ownership of the chassis assembly to the driver when possible;
7. removes residual assembly motion; and
8. marks the test state as ready for the client.

### CHECK 02: Valid Runtime Test Player

This precondition confirms that a valid player, character, and humanoid are available.

### CHECK 03: Driver Seated in Test Car

This precondition confirms that the humanoid is the current occupant of the cloned car's DriverSeat.

Both checks use `assert` because the client behavioral test cannot safely continue if either condition fails.

## Client Runtime Testing

The client waits for the server-created test car and its Ready attribute. It then records the chassis's starting height, attempts the normal Space jump input, and observes the car for upward movement.

The input helper is attempted for environments that support simulated input. During local Roblox Studio validation, the 3D viewport was focused and Space was pressed manually during the observation window.

The test considers the jump observable when either:

- the chassis gains at least three studs of height; or
- its upward assembly velocity reaches at least 20 studs per second.

These thresholds verify meaningful upward movement while allowing normal physics variation. They do not require the exact impulse used by the reference.

### CHECK 04: Valid Client Jump State

This precondition confirms that the replicated car, chassis, driver seat, seated humanoid, and Ready state are valid.

### CHECK 05: Driver Input Makes Car Jump

This correctness check verifies that the driven car gains meaningful upward height or velocity after the driver requests a jump.

It tests externally observable behavior and does not depend on a specific script name, RemoteEvent, input attribute, source string, or force value.

### CHECK 06: Driver Remains Seated

This completeness check verifies that the player remains the car's driver when upward jump motion is observed.

This guards against an incomplete implementation that makes the character leave the seat instead of making the driven vehicle jump.

## Implementation-Agnostic Design

The behavioral checks do not require the candidate solution to use:

- `UserInputService.JumpRequest`;
- `BasePart:ApplyImpulse`;
- the reference's cooldown;
- the reference's raycast;
- a particular ModuleScript or RemoteEvent; or
- the reference's exact jump strength.

Any reasonable implementation passes if the seated driver's jump action produces meaningful upward car movement while retaining the driver.

## Validation Results

### Reference PASS

A fresh place was prepared using:

`Lock → Setup → Reference → Check Scene`

Test mode was then started, followed by:

`Check Server → Check Clients`

All scene, server, and client checks passed. The result is recorded in `studio_pass.jpg`.

### Referenceless FAIL

A separate fresh place was prepared using Setup without running Reference.

The scene and runtime preconditions passed, but CHECK 05 failed because the unmodified car did not gain meaningful upward movement after the driver pressed Space. The result is recorded in `studio_fail.jpg`.

## Testing Constraint

OpenGameEval was not used. Validation evidence was produced exclusively through Roblox Studio and the Assistant Debug Eval plugin, as required.