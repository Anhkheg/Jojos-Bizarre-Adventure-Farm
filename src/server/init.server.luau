-- PlotService limits this local place to six occupied plots.
local WorldBuilder = require(script.WorldBuilder)
local PlotService = require(script.PlotService)
local DecorSwap = require(script.DecorSwap)

local plots = WorldBuilder.build()
-- Swap the baked pink blossom trees for colosseum braziers and shield trophies.
DecorSwap.run()
PlotService.start(plots)
