# RaidNotes

A World of Warcraft addon that shows your notes for each raid boss as you clear the raid. It runs inside the WoW client on Lua 5.1, so only the Lua standard library and the WoW API are available. `README.md` describes it from a player's side.

## One codebase for every client

One branch, `develop`, builds the addon for every supported game client: Era, TBC, Wrath, Cata, Mists and Forever. `src/RaidNotes.toc` lists their interface versions on a single `## Interface:` line.

Clients differ in which WoW APIs they have. All of those differences live in `src/Compat.lua`:

- Add new client-specific behavior to `Compat`, then call `Compat.X` from the rest of the code. Don't call a client-specific API directly from anywhere else.
- Check whether the API exists, not which client is running. The one exception is `Compat.GetRaidSet`: which raids exist depends on the game's content, so it reads the interface version.
- Forever returns "secret values" for facts about enemies, such as `UnitGUID("target")`. Comparing or parsing one is an error, so check `issecretvalue` first. `ENCOUNTER_START` and `ENCOUNTER_END` are not secret.
- Files share state through the addon's private namespace (`local _, ns = ...`). Don't add globals.

## Layout

- `src/`: the addon. Files load in the order the `.toc` lists them.
  - `Raids.lua` lists the raids and bosses of each client. Notes are saved under a boss's encounter ID, so changing the ID loses players' notes.
  - `Notes.lua` reads and writes notes and boss order.
  - `Tracker.lua` decides which boss's notes to show. It sees the game only through the `world` table it is given.
  - `TestMode.lua` runs the same tracker against a pretend raid. Keep raid logic in the tracker, so test mode shows what a real raid does.
  - `UI/` holds the windows. `Theme.lua` has the colors and shared widgets.
  - `Main.lua` registers the addon, its saved variables, the events and the `/raidnotes` command, and connects the rest.
  - `Vendor/` holds LibDataBroker and LibDBIcon.
- Ace3 isn't in the repo. The packager downloads the libraries `Embeds.xml` loads into `Libs/` at build time (`externals` in `.pkgmeta`). To use another Ace3 library, add it to both.
- `spec/`: busted tests. `spec/helpers/wow.lua` is a fake WoW client, and `spec/helpers/widgets.lua` has its frames.
- `build.cmd`: Windows-only script that builds with the packager (see Builds).

## Tests and lint

Run both before calling a change done. A pre-commit hook in `.githooks/` runs them on every commit; turn it on once per clone with `git config core.hooksPath .githooks`. CI runs them again on every push and pull request (`.github/workflows/test.yml`).

Development happens on Windows. WSL is only for lint and tests, and every worktree shares one Lua 5.1 toolchain there. One-time setup, inside WSL:

```sh
pip install hererocks   # or use a virtualenv
hererocks ~/rn-lua/lua -l5.1 -rlatest --no-readline
~/rn-lua/lua/bin/luarocks install busted
~/rn-lua/lua/bin/luarocks install luacheck
```

Then run both the way the hook does, from Git Bash or WSL:

```sh
sh .githooks/pre-commit
```

How the tests work:

- `wow.load(client)` gives each test a fresh copy of the addon running against a fake client.
- Tests drive the addon the way a player does, with slash commands, clicks and game events, then check what is on screen.
- When the addon starts using a new WoW API:
  - Add a fake for it in `spec/helpers/wow.lua`, only on the clients that have it. Widget methods go in `spec/helpers/widgets.lua`.
  - Add its name to `read_globals` in `.luacheckrc`.
- Every bug fix comes with a test that fails before the fix.

The fakes only model what the addon uses. Passing tests don't prove the addon works in a real client, so check UI changes in game.

## Builds

`build.cmd` needs Git for Windows installed in its default folder.

- `build.cmd` builds into `.release\RaidNotes`.
- `build.cmd publish` also installs it into Forever, and `build.cmd beta` into the Classic beta. Both replace the installed copy.
- `build.cmd release` also leaves the zip in `.release\`.

The packager builds only files git tracks, so `git add` new files first.

## Releases

Releases are built by the [BigWigs packager](https://github.com/BigWigsMods/packager) when a tag is pushed. `.github/workflows/release.yml` runs it, and it uploads to CurseForge and GitHub Releases.

- `.pkgmeta` moves `src/` to the top of the zip, downloads Ace3 into `Libs/`, and leaves out dev-only files. Add new dev-only files to its `ignore` list.
- The tag becomes the version: `## Version: @project-version@` in the `.toc` is replaced at build time, so don't edit it by hand. Use plain tags like `5.1.0`, not `v5.1.0`, because the tag is used as-is.
- The game versions shown on CurseForge come from the `## Interface:` line.
- `CHANGELOG.md` is the changelog players see. Add a line to it in any PR that changes something players notice, and follow `.claude/skills/changelog/SKILL.md`.
- Uploading needs a `CF_API_TOKEN` repository secret.

## Conventions

- Commit messages follow Conventional Commits (`feat:`, `fix:`, `refactor:`, `test:`, …).
- Pull requests target `develop`.
- Match the surrounding style: 4-space indents, PascalCase for local functions and methods, short comments only where the reason isn't obvious.
