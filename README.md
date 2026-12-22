# Git - Roblox Studio

Git - Roblox Studio is an experiment for keeping Luau scripts in Git while editing in Roblox Studio. The goal is simple: let Studio send scripts to your computer, store them in a project folder, and eventually use those files with Git without forcing you to move the whole workflow into another editor.

This is a prototype, not a complete plugin or publishing-ready tool. It currently demonstrates a local HTTP bridge and saving scripts as `.luau` files.

## Why use it?

Most Roblox projects in Git are difficult to maintain with Studio's normal workflow. A local export bridge can make that process feel more natural:

- keep scripts outside Studio where Git can track them
- preserve the location of a script with a header in the exported file
- use the editor and tools already built into Roblox Studio
- back up working scripts during a session instead of losing them to Studio-only storage
- give future Git features, such as committing or pushing, a local file to work with

The project is especially useful as a starting point for a Studio plugin or team-specific development tool.

## How it works

The current workflow is:

1. A Studio plugin or other HTTP client sends a JSON request to `localhost:3000/request`.
2. The Express server receives the requested action and game name.
3. The server creates a folder under `projects/<game_name>/`.
4. The native executable writes the source to `<filename>.luau`.
5. The first line of the exported file records the original Roblox location:

```luau
--#ServerScriptService.Archives.EurichTest
```

The existing `w` action accepts these fields:

| Field | Type | Purpose |
| --- | --- | --- |
| `source` | string | Luau source code |
| `action` | string | Operation to perform (`w` for write) |
| `filedir` | string | Roblox instance path |
| `filename` | string | Exported file name |
| `game_name` | string | Project folder name |

Example request:

```json
{
  "source": "print(\"Hello from Studio\")",
  "action": "w",
  "filedir": "ServerScriptService.Archives.Example",
  "filename": "Example",
  "game_name": "MyPlace"
}
```

## Project structure

```text
bridge/
  index.js                 Local Express HTTP server

native/
  src/action.c             Writes the exported Luau file
  src/mkdir.c              Windows directory helper
  build/action.exe         Compiled native action

projects/
  <place id>/              Exported project files

ServerScriptService.Archives.EurichTest
                           Example exported script
exec.sh                    Placeholder shell script
```

Files can be redirected with `bridge/devdock.config.json`:

```json
{
  "projectsRoot": "C:/path/to/your/projects"
}
```

If that file does not exist or does not contain `projectsRoot`, exports default to the repository's `projects` folder.

## Running the bridge

This implementation is intended for Windows because the bridge executes a Windows `.exe` and uses Windows C APIs.

Requirements:

- Windows
- Node.js
- Express installed for the bridge
- The native executable available at `native/build/action.exe`

From the repository root, start the server with:

```bash
node bridge/index.js
```

The server listens on `http://localhost:3000`. Only requests from the local machine should be able to reach it.

## Current status

The working parts of the prototype are intentionally small:

- receives JSON over HTTP
- creates a project folder
- writes a `.luau` file
- adds the Roblox instance path as a comment at the top

Git commands are not implemented yet. The `add` action is only a placeholder, and the bridge currently has no authentication or file-access restrictions. Run it only on a trusted computer and do not expose port `3000` to a public network.

## Planned work

- add Git init, commit, status, diff, and push actions
- add a Roblox Studio plugin
- improve project and file naming
- add file conflict and overwrite protection
- support a cleaner cross-platform setup
- add configuration and setup instructions
- document the Studio script synchronization flow

## Alternatives

[Rojo](https://rojo.space/) is a mature option for syncing Roblox projects with external files and tools. It may be a better choice if you need a complete, maintained workflow today. This repository explores a simpler Studio-first approach.
