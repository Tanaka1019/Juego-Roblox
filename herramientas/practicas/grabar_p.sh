cd /c/Users/ivanl/AppData/Local/Temp/claude/s/172913326686/scratchpad/mcp
timeout 150 node mcp.js start_stop_play '{"is_start":true}' && sleep 6 && timeout 100 node mcp.js execute_luau @../practicas/play.json
timeout 100 node mcp.js video_capture '{"is_start":true,"datamodel_type":"Client"}' >/dev/null; sleep ${1:-9}
timeout 200 node mcp.js video_capture '{"is_start":false,"datamodel_type":"Client"}' > video.json; timeout 60 node mcp.js start_stop_play '{"is_start":false}'
