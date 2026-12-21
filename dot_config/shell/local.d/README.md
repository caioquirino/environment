# Machine-local shell scripts

Every `*.sh` file in this folder is sourced at the end of `~/.bashrc` and
`~/.zshrc` (POSIX syntax, so it works in both shells).

Only this README is tracked by chezmoi. Everything else you put here stays on
this machine and is never copied into the repo or overwritten by
`chezmoi apply`. Use it for things that belong to one machine only: tool
installers that append to your rc files (OpenKnowledge, pnpm, sdkman, ...),
local PATH tweaks, per-machine aliases or secrets.

Files are sourced in alphabetical order. Prefix with `10-`, `20-`, ... to
control it. Keep them quick: they run on every shell start.
