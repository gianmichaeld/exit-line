-- Shared by the render script (projection) and the game script (tap picking).
local M = {
	DIST = 12.0,            -- camera distance from the origin, looking down -Z
	FOV = math.rad(40),     -- vertical field of view
	NEAR = 0.1,
	FAR = 100.0,
	CLEAR = vmath.vector4(0.11, 0.13, 0.18, 1.0),
	-- The HUD's score and bulb ring fill the top of the screen (hud.gui_script: score 210 units
	-- down + the bulb diamond's 90-unit half height = 300). The cube is centred in the space below that.
	GUI_W = 720, GUI_H = 1280, -- game.project display size, the GUI reference
	HUD_TOP = 300,
}

-- Screen pixels at the top taken by the score (the GUI scales to fit its reference size).
function M.hud_top_px(w, h)
	return M.HUD_TOP * math.min(w / M.GUI_W, h / M.GUI_H)
end

-- Lens shift, in normalized device units, that moves the view's centre down from the middle of
-- the screen to the middle of the play area below the score. The cube looks the same, just lower.
function M.view_shift(w, h)
	return M.hud_top_px(w, h) / h
end

return M
