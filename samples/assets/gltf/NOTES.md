- open 'em in blender, these are just a quickstart so you don't gotta.

# `room_artsy.glb`

- does not take up the whole screen
- would require setting up a camera (probably) - something like (0, 0, -2)
- would be good for testing global illumination
- no textures
- simple material - good idea to change at runtime, lots of models!
- x = 20, z = 20, y = 15; goes from y = 0 .. 15, centered around xz

# `room_cubes.glb`

- lots of individual cube models, just kinda floating everywhere
- different rotations, etc - good for testing transforms
- sub-divided
- no textures
- camera at (0, 0, 0) places you smack-dab in the middle, so you can either:
  - "zoom out"
  - rotation in-place
- x = 6, z = 6, y = 8; goes from y = 0 .. 8, centered around xz

# `room_cube.glb`

- 128 triangles
- sub-divided
- no textures
- x = 1, z = 1, y = 1; centered on origin

# `room_pax.glb`

- has texture on the walls & some cubes
- fully enclosed room
- reflections (when they exist) - the floor is a 100% mirror!
- might need a camera at (0, 2, 0) lest you're stuck in the floor
- just kinda derpy!
- x = 20, z = 20, y = 11; goes from y = 0 .. 11, centered around xz