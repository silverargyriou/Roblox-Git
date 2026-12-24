const express = require("express")
const fs = require("fs")
const fsp = require("fs/promises");
const path = require("path")
const { execFile } = require('child_process');
const { promisify } = require('util');

const execFileAsync = promisify(execFile);
const app = express()
const PORT = 3000
const MAX_REQUESTS = 100

app.use(express.json({ limit: "50mb" }));

// Getting the Projects Folder
const configPath = path.join(__dirname, "devdock.config.json");
const fallbackRoot = path.join(__dirname, "..", "projects");

let projectsRoot = fallbackRoot;
if (fs.existsSync(configPath)) {
  const cfg = JSON.parse(fs.readFileSync(configPath, "utf8"));
  if (cfg.projectsRoot) projectsRoot = cfg.projectsRoot;
}

console.log(projectsRoot)

const actionExe = path.resolve(__dirname, "../native/build/action.exe");
console.log(actionExe)

app.get("/health", async (req, res) => {
  res.send(
    {
      ok: true
    }
  )
})

// Request
app.post("/request", async (req, res) => {
  let { source, action, filedir, filename, game_name } = req.body ?? {}

  if (typeof action !== "string" || typeof game_name !== "string" || typeof filename !== "string") {
    return res.status(400).json({ ok: false, error: "Invalid action or game_name" });
  }

  if (typeof filename === "string" & filename !== null) {
    const dir = filedir.split(".");
    let a = dir.pop() ?? null;
    filedir = dir.join(".");
  }

  if (filename === null && typeof filedir === "string" && filedir.length > 0) {
    const dir = filedir.split(".");
    filename = dir.pop() ?? null;
    filedir = dir.join(".");
  }

  // write action
  if (action === "w") {
    if (typeof source !== "string") {
      return res.status(400).json({ ok: false, error: "Invalid source" });
    }

    const folder_path = path.join(projectsRoot, game_name)
    await fsp.mkdir(folder_path, { recursive: true })

    // connecting with C
    try {
      const { stdout, stderr } = await execFileAsync(
        actionExe,
        [path.join(folder_path, filename + ".luau"), action, filedir, source],
        { windowsHide: true }
      );
      return res.json({ ok: true, stdout: stdout.trim(), stderr: stderr.trim() });
    } catch (err) {
      console.log(err.stderr)
      console.log(err.message)
      return res.status(500).json({
        ok: false,
        error: err.stderr || err.message,
      });
    }
  } else if (action === "add") {
    // TODO
  }
});

// Creating the server
const server = app.listen(PORT, "::", MAX_REQUESTS, (error) => {
  if (error) {
    console.error("Failed to start the server.")
  }
  console.log(`Listeing to port ${PORT}`)
})

// Checking if server is already on
server.on("error", (error) => {
  if (error.code === "EADDRINUSE") {
    console.error(`Port ${PORT} is already in use.`);
  } else {
    console.error("Failed to start the server:", error.message);
  }
  process.exit(1);
});
