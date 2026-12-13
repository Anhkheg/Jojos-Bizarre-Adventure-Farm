# One Studio, one place

The dashboard sends each prompt to Claude, ChatGPT, or Gemini, or to all three in that order. Each one builds the whole request: world, UI, and scripts. Grok only reads their thinking and flags anything suspicious. Grok does not build the prompt.

Where the work goes:

- Scripts are files under `src/` (`src/server`, `src/client`, `src/shared`). Rojo copies them into Studio. Write scripts in those files, never only inside Studio.
- World and UI go straight into the open place with the Studio tools. Then call save_place.

Shared rules:

- There is one Roblox Studio. Call list_roblox_studios and pass that studio_id on every tool call.
- The place file is the `.rbxl` or `.rbxlx` in this folder. Open that file if Studio has no place.
- When you are agent 2 or 3 on a request, look at what is already in the place and in `src/` first. Finish what is missing and fix what is wrong. Do not duplicate work.
- The place stays a local file. MCP Permissions cannot be saved until it has a Roblox game id. Do not ask to open the place from the Roblox website.
- Do not upload meshes, images, decals, or assets, and do not call open_cloud_invoke or insert_asset. Build that object from parts, built-in materials, or UI objects and continue.
- Do not parent a Script, LocalScript, or ModuleScript into the place. Rojo copies scripts from `src/`.
- Rojo serves `src/` only, on the port named in the prompt. Do not start another Rojo server.
- Before building or writing Luau, call list_roblox_skills and load the skills that fit, and call get_best_practices before using Roblox APIs.
- Do not create commits, branches, or worktrees. The dashboard commits and pushes.

`ROLE: troubleshoot` is Grok's job. Follow the task file it names, fix the problem, write what you did into the problem report, and do not commit.
