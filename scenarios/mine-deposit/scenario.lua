-- Scenario: a coal mine on a small mapped deposit must stop producing when the deposit is dry.
--
-- The runner (run.sh) prepends a generated table of coal deposits that are close to player 0's start position:
--     local COAL_DEPOSITS = { {x = ..., y = ..., amount = ...}, ... }
--
-- What is measured: the coal stock of the observed player, sampled every LOG_EVERY game frames. Coal consumers
-- (ironsmelter, mint, armory) and the second coal source (charburner) are disabled, so the stock only grows and the
-- growth has to stop once the deposit is exhausted. How much coal a deposit yields per produced ware is exactly what
-- the mine resource behavior addon changes, so the four presets of run.sh differ in when the growth stops.

function getRequiredLuaVersion()
    return 1
end

local AI = 0            -- player that gets the mine (must be an AI: only AIs accept construction orders)
local ORDER_GF = 2000   -- when the mine is ordered
local LOG_EVERY = 2000
local SUPPLY_EVERY = 10000

local player, target

local function log(msg)
    rttr:Log("SCENARIO " .. msg)
end

-- Nearest by the same rough grid distance as tools/swd_info.py (Chebyshev, no wrap-around).
local function nearestDeposit(hq)
    local best, bestDist = nil, math.huge
    for _, deposit in ipairs(COAL_DEPOSITS) do
        local dist = math.max(math.abs(deposit.x - hq.x), math.abs(deposit.y - hq.y))
        if dist < bestDist then
            best, bestDist = deposit, dist
        end
    end
    return best, bestDist
end

local function setup(p)
    -- Keep the coal stock meaningful: no coal consumers and no second coal source.
    p:DisableBuilding(BLD_IRONSMELTER)
    p:DisableBuilding(BLD_MINT)
    p:DisableBuilding(BLD_ARMORY)
    p:DisableBuilding(BLD_CHARBURNER)
    -- The mine itself needs food, the road to it needs carriers and boards.
    p:AddWares({[GD_FISH] = 4000, [GD_BOARDS] = 400, [GD_STONES] = 300})
    p:AddPeople({[JOB_HELPER] = 60, [JOB_MINER] = 12})
end

function onGameFrame(gf)
    if not player then
        player = rttr:GetPlayer(AI)
        local hx, hy = player:GetHQPos()
        setup(player)
        local deposit, dist = nearestDeposit({x = hx, y = hy})
        if deposit then
            target = deposit
            log(string.format("setup hq=%d,%d target=%d,%d depositAmount=%d distance=%d", hx, hy, deposit.x,
                              deposit.y, deposit.amount, dist))
        else
            log(string.format("setup hq=%d,%d no coal deposit in range", hx, hy))
        end
    end
    if target and gf >= ORDER_GF then
        player:AIConstructionOrder(target.x, target.y, BLD_COALMINE)
        log(string.format("gf=%d ordered coal mine at %d,%d", gf, target.x, target.y))
        target = nil
    end
    if gf % SUPPLY_EVERY == 0 then
        player:AddWares({[GD_FISH] = 500})
    end
    if gf % LOG_EVERY == 0 then
        log(string.format("gf=%d coal=%d coalMines=%d ironMines=%d goldMines=%d", gf, player:GetNumWares(GD_COAL),
                          player:GetNumBuildings(BLD_COALMINE), player:GetNumBuildings(BLD_IRONMINE),
                          player:GetNumBuildings(BLD_GOLDMINE)))
    end
end
