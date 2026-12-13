-- Server entry point. Max players (6) is set in Game Settings > Places.
local WorldBuilder = require(script.WorldBuilder)
local PlotService = require(script.PlotService)

local plots = WorldBuilder.build()
PlotService.start(plots)
