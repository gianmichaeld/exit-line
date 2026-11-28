-- Shared by the render script (projection) and the game script (tap picking).
return {
	DIST = 12.0,            -- camera distance from the origin, looking down -Z
	FOV = math.rad(40),     -- vertical field of view
	NEAR = 0.1,
	FAR = 100.0,
	CLEAR = vmath.vector4(0.11, 0.13, 0.18, 1.0),
}
