# personal-assistant

Goobs Hand Selected AI Slop

A personal collection of reusable AI assistant building blocks.

## Layout

| Path | Contents |
| --- | --- |
| `skills/` | Agent Skills. One folder per skill, each with a `SKILL.md` (frontmatter `name` + `description`). |
| `agents/` | Subagent definitions (Markdown with frontmatter), e.g. for `.claude/agents/`. |
| `instructions/` | Reusable instruction snippets, e.g. `CLAUDE.md` / `AGENTS.md` fragments and prompts. |

## Skills

- [`mojang-minecraft-api`](skills/mojang-minecraft-api/SKILL.md): working with Mojang's Minecraft Java Edition APIs.
- [`merged`](skills/merged/SKILL.md): say "merged" to switch to main, pull, close the PR's issues, and delete its branch and worktree (local + GitHub).

## Agents

- [`caveman`](agents/caveman.agent.md): terse, low-token agent ("Caveman Mode").

## Instructions

- [`caveman`](instructions/caveman.instructions.md): terse, low-token responses.
- [`html-css-color-guide`](instructions/html-css-color-guide.instructions.md): accessible color rules for HTML/CSS/JS (60-30-10, backgrounds, text, gradients).
- [`go`](instructions/go.instructions.md): idiomatic Go practices (scoped to `.go`, `go.mod`, `go.sum`).

## Install (Claude Code and/or GitHub Copilot)

Files are authored once, in Copilot's format, and symlinked into each tool's user directory, so edits here apply everywhere.

```sh
./install.sh              # both tools
./install.sh --claude     # Claude Code only
./install.sh --copilot    # Copilot only
./install.sh --dry-run    # preview
```

| Type | Claude Code | Copilot |
| --- | --- | --- |
| Skills | `~/.claude/skills/<name>/` | `~/.copilot/skills/<name>/` |
| Agents | `~/.claude/agents/<name>.md` | `~/.copilot/agents/<name>.agent.md` and VS Code `User/prompts/` |
| Instructions | `~/.claude/rules/<name>.md` | VS Code `User/prompts/<name>.instructions.md` |

### Windows

Turn on Developer Mode (`start ms-settings:developers`) so symlinks can be created, then run `./install.sh` from Git Bash. VS Code files go to `%APPDATA%\Code\User\prompts\`.

### Turn off Caveman Mode

For one Claude Code session, leave the links in place and exclude the rule:

```sh
claude --settings '{"claudeMdExcludes":["**/.claude/rules/caveman.md"]}'
```

`install.sh` links everything, including the `caveman` instructions, which apply to every session. To turn them off (the opt-in `caveman` agent stays available):

```sh
rm ~/.claude/rules/caveman.md
rm ~/Library/Application\ Support/Code/User/prompts/caveman.instructions.md   # macOS
rm "$APPDATA/Code/User/prompts/caveman.instructions.md"                      # Windows (Git Bash)
```

This removes only the symlinks. Re-running `./install.sh` restores them.

## Authoring rules

- Skills: standard Agent Skills format; works in both tools unchanged.
- Agents: `*.agent.md` with `name` (lowercase-hyphen, required by Claude Code) and `description`. Avoid tool-specific frontmatter such as `tools` unless both tools accept it.
- Instructions: `*.instructions.md` with `applyTo` for Copilot. Claude Code ignores `applyTo`; add a matching `paths:` list to scope the rule, otherwise it always loads.
