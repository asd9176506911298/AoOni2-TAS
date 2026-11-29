MOVIE_CONFIG = { fps = 60, fast = true, restart = false }

local function wait(frames)
    for i = 1, frames do movie.frame_advance() end
end

local function press(k, frames)
    key.hold(k)
    wait(frames)
    key.release(k)
    wait(2)
end

press("D", 1);  wait(30)
press("S", 1);  wait(30)
press("A", 1);  wait(60)
press("W", 1);  wait(30)