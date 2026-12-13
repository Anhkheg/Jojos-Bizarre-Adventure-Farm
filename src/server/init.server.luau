-- PlotService limits this local place to six occupied plots.
local WorldBuilder = require(script.WorldBuilder)
local PlotService = require(script.PlotService)

local plots = WorldBuilder.build()
PlotService.start(plots)
