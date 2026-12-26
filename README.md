# League Rocket

A small, original arcade car-soccer game built with Godot 4. Drive the imported Fennec, jump, and boost to score against an orange AI opponent.

## Run

Open this folder in Godot 4 and press **F5** to run the project. You can also open `scenes/main.tscn` and press **F6**. The loading artwork appears during startup, followed by the 3D stadium menu. Use **Open Garage** to switch cars and choose a paint color.

## Controls

- **W** — accelerate
- **S** — brake / reverse
- **A / D** — steer
- **Space** — jump; press again in the air to dodge/flip
- **Shift** — boost

Matches last three minutes, with a short kickoff countdown after each goal. Hit glowing amber pads or collect one of the six large boost orbs to refill boost; boost does not recharge automatically. Ball impacts push the ball without physically knocking the car backward, and ground/wall pinches add a stronger directional launch. Blue attacks the orange goal, while the bot attacks the blue goal. The car can steer in the air, and a second jump triggers a directional dodge. The arena features team-colored turf, a transparent hex force-field dome, grandstands, floodlights, blimps, and animated goal effects.
