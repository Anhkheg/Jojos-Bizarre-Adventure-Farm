# Dashboard template

Copy this folder, name the copy after the game, and drop that game's place file into the copy. `Dashboard.bat` opens a dark workspace where Claude, ChatGPT, or Gemini build in the one Roblox Studio window. Grok only reads their thinking and flags anything suspicious.

You choose which model builds: **Claude**, **ChatGPT**, **Gemini**, or **All that are on**. Whichever you pick does the whole request: world and UI through Studio, scripts in `src/`. Rojo copies those scripts into Studio. When more than one is on, the best fit for the prompt goes first unless the prompt names who should start, and each one finishes or fixes what the one before it left.

## Start

1. Copy this whole folder. Leave this template folder as it is so you can copy it again.
2. Drop one `.rbxl` or `.rbxlx` file into the copy.
3. Double-click `Dashboard.bat` in the copy. It opens in its own window, outside Cursor. Leave the black console window open while you use the dashboard.
4. Every launch checks this PC for Claude, ChatGPT, Gemini, and Grok as soon as `Dashboard.bat` starts, before any prompt.
   - If a program is missing, the card says so and how to install it.
   - If it is installed and already signed in, the card says signed in and shows your plan.
   - If it is installed and signed out, a sign-in window opens. Finish the browser page. If that window asks for a code, paste it there and press Enter.
   - Gemini runs through Google's Antigravity CLI, because the old Gemini CLI and the Gemini desktop app no longer work with personal Google accounts. In PowerShell, run `irm https://antigravity.google/cli/install.ps1 | iex`, then press **Check again** and sign in with your Google account. The Roblox Studio connection for it is in `.agents/mcp_config.json`.
5. In Studio, open Assistant, then **... > Manage MCP Servers**, and turn on **Enable Studio as MCP server**. Leave the place opened from the file on disk. The MCP Permissions toggles stay locked on a file that has never been saved to Roblox, and the dashboard does not need them for building. Parts, UI, and `save_place` work on that local file. Scripts go through Rojo, because Studio will not let an agent parent a script into a local file.
6. Paste the game's GitHub clone link into the GitHub field on the left, then save it. You can also put that link on its own line in `github.txt`.

```text
https://github.com/your-name/your-game.git
```

Git needs a name and email before it can push. If they are missing, enter them in the left panel. The dashboard asks before it saves them.

## Rojo

Rojo starts as soon as the dashboard opens, so the plugin can connect before your first prompt. Only one Rojo server runs at a time: opening this dashboard stops a Rojo server that another folder left running.

**Stop Rojo** on the left shuts the server down so it is not running in the background, and **Start Rojo** turns it back on. A stopped server also starts again by itself when you send a prompt. Closing the dashboard closes its Rojo server too.

The light next to the Rojo port turns green when the Rojo plugin in Studio is connected, and stays grey when it is not. In the plugin, connect to `localhost` and the port shown on the left. Each copied folder gets its own port.

## A prompt

Pick **All that are on**, **Claude**, **ChatGPT**, or **Gemini**. Two of those three have to be installed and signed in. If one is missing, or you do not want to use it, continue with the other two or install that one and sign in. Turn an agent off on the left when it is installed but you do not want it in the run. The other two desktop apps still have to stay installed and signed in.

Under each model is a dropdown of the models your plan includes. The dashboard reads your plan from the program you signed in with, and the dropdown remembers your choice.

Write what you want and press Enter or Run. The prompt box clears as soon as it is sent, the same as a chat box. Shift+Enter adds a new line.

Attach up to 10 screenshots with **Attach**, or click the dashboard and press Ctrl+V. You can also right-click the prompt box and choose Paste. The models open every image and use it as the reference. Each one has to be under 6 MB.

With 7 or more screenshots, a second model reads them first. It does not edit the place. It writes a design brief, with the most care on the later images and the small details, and the model you picked to build gets that brief along with the images. The reader is another signed-in model: Opus when Claude is free to look, Neon when Gemini has it, or Sol when ChatGPT is the one looking and Astra is the one building. If only one model is signed in, that model reads and then builds.

The bar under the title is the prompt. It moves from preparing Studio through each model, the commit, and the push, and it stays full when the prompt is finished.

Each signed-in agent shows the subscription windows its desktop app reports, such as the 5-hour window and the weekly window, as percent left. The card itself is the live thinking, then the answer.

When a model changes the place or `src/`, the dashboard commits that work on a branch named `agent/claude/...`, `agent/gpt/...`, or `agent/gemini/...`, merges it into `main`, and pushes `main` and that branch to the link you saved.

## When something fails

Every failure is written to a text file in `problems/`, so you can read what happened later. **Open problems folder** on the left opens it.

After each builder finishes, Grok reads that builder's thinking, answer, and program output. It flags a closed Studio connection, a claim that the place changed when it did not, or any other result that does not match what the builder said. Grok does not build the prompt, edit the place, or take over the run. **Check thinking** reviews the last builders again and leaves the prompt in the box for Run.

## Where each change lives

- `src/server`, `src/client`, and `src/shared` are the scripts. Rojo copies them into the open place.
- The `.rbxl` or `.rbxlx` you dropped in is the place. The models parent world and UI objects into that open place, then save the file.
- World and UI are not in the Rojo project, so a script sync does not delete them.

Keep a single Studio window on this place. Close any extra Studio windows before you send a prompt.

## MCP permissions on a local file

Roblox stores those permissions on your account for a game, not inside the `.rbxl`. A file that has never been saved to Roblox has no game id, so Studio disables the toggles. That is expected. Keep opening the file from disk.

Use **File > Save to Roblox** once only when a model needs something the local file cannot do: uploading a mesh or image, DataStores, or `HttpService`. That creates a private game and writes its id into the file. Save the file locally after that, set the permission, and keep opening the same file from disk. You do not switch to opening the place from the Roblox website.

Until then, the models are told not to upload. If one tries anyway and Roblox blocks it, the dashboard sends that model back once and tells it to build the object from parts, materials, or UI. Grok is not asked to fight that permission.

## On another PC

Copying this folder onto a different PC is the normal way to share it.

- Keep one `.rbxl` or `.rbxlx` in the folder. Two place files stop the run, because the dashboard will not guess which game you mean.
- In Studio, turn on **Enable Studio as MCP server** before the first prompt. The folder carries that connection for Claude (`.mcp.json`), ChatGPT (`.codex/config.toml`), Gemini (`.agents/mcp_config.json`), and Grok (`.cursor/mcp.json`). Each one runs `%LOCALAPPDATA%\Roblox\mcp.bat` from the Roblox folder, so the link does not depend on this game's path. Before Claude starts, the dashboard also runs `claude mcp add --transport stdio Roblox_Studio -- cmd.exe /c "cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat"` and approves that server, so Claude does not sit on "pending approval" while Studio is already connected.
- The first time a program asks whether to trust this folder, accept that trust prompt, then run the prompt again.
- GitHub rejects a file over 100 MB. If the place file is that large and Git LFS is installed, the dashboard stores it with Git LFS. The other PC needs Git LFS too (`git lfs install`). If Git LFS is not installed, the run stops and says so.
- Close Studio before a pull or a commit that changes the place file. Studio locks the file.
- A folder copied between Windows accounts can make Git say the folder is unsafe. The dashboard's own Git commands allow this folder, without changing Git's settings.
- `Dashboard.bat` ignores the Microsoft Store "python" shortcut and uses a real Python install.

## Two people

Create the GitHub repository empty, then paste its clone link into the dashboard. The first prompt creates `main` and the agent branch.

The next person clones that repository once. After that, they press **Pull from GitHub** on the left before they start.

- If the folder has small leftover changes, such as Studio saving the place again or a few edited lines, the dashboard sets them aside with `git stash` and pulls `main`.
- If the changes look like real work, such as new scripts, many edited lines, a big change to the place file, or commits that never reached GitHub, the dashboard lists them and asks. **Keep them, push, then pull** commits them, merges `main`, and pushes. **Delete them and pull** sets them aside and pulls.
- Close Studio before pulling when the place file changes, or Studio saves over the pulled place.

Set-aside changes stay in `git stash`, and set-aside commits stay on a `backup/before-pull-...` branch, in case something was needed after all.

Script edits in `src` show up when Rojo is connected. World and UI changes are in the place file, so they appear when that file is opened.

Every later prompt downloads `main` before a model starts. If two people change the place at the same time, the second push stops. Git does not mix the two place files together.
