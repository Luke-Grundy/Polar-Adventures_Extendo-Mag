# Local Qwen agent: setup + prompt

Model: **Qwen3-VL 4B Instruct** on the AYN Odin 2 Mini Pro (ARM64 Linux) or a PC.
Its work queue: GitHub issues labelled **`good-for-local-ai`** (#79 to #153, 75 issues).
Each issue names one file (sometimes two), the steps, the exact exported-variable signatures, Godot 4 rules, a context budget under 4,000 tokens, and a checkbox list of what "done" means.

## 1. Make a GitHub token (on any browser, 2 minutes)

github.com > Settings > Developer settings > Personal access tokens > **Fine-grained tokens** > Generate new token.
- Repository access: **Only select repositories** > `Polar-Adventures_Extendo-Mag`
- Permissions: **Contents: Read and write**, **Pull requests: Read and write**, **Issues: Read and write** (Metadata read is added automatically). Nothing else.
- Expiry: 30 days. Copy the token.

This token can only touch this one repo, and it can't merge without your review rule doing its job.

## 2. Install the tools on the handheld (ARM64 Linux)

Use your distro's package manager. Debian/Ubuntu based:
```
sudo apt update && sudo apt install -y git gh cmake build-essential curl unzip nodejs npm
# Arch based: sudo pacman -S git github-cli cmake base-devel curl unzip nodejs npm
```
(Node must be 20 or newer: `node -v`. If older, install it from nodejs.org's arm64 tarball.)

**llama.cpp** (runs the model, gives an OpenAI-style API on port 8080):
```
git clone https://github.com/ggml-org/llama.cpp && cd llama.cpp
cmake -B build                 # add -DGGML_VULKAN=ON if your distro has working Adreno Vulkan drivers
cmake --build build -j 8 --target llama-server
./build/bin/llama-server -hf Qwen/Qwen3-VL-4B-Instruct-GGUF:Q4_K_M --jinja -c 32768 --port 8080
```
If that name isn't found, use `-hf bartowski/Qwen_Qwen3-VL-4B-Instruct-GGUF:Q4_K_M`.
`-hf` downloads the model and its vision file (about 3.3 GB) the first time. Leave this running in its own terminal.
Q4_K_M fits easily in the Odin's RAM. If it's slow, try `-c 16384`.

**Godot 4.8 headless** (for the required checks):
```
curl -LO https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.arm64.zip
unzip Godot_v4.8-stable_linux.arm64.zip && sudo mv Godot_v4.8-stable_linux.arm64 /usr/local/bin/godot
```

**GitHub login + repo:**
```
echo "PASTE_TOKEN_HERE" | gh auth login --with-token
gh auth setup-git
git clone https://github.com/Luke-Grundy/Polar-Adventures_Extendo-Mag ~/polar && cd ~/polar
git config user.name "Luke's local Qwen" && git config user.email "<your GitHub noreply email>"
godot --headless --path . --import
```

**Agent harness (Qwen Code CLI):** the model needs a program that lets it run shell commands and edit files.
```
sudo npm install -g @qwen-code/qwen-code
export OPENAI_BASE_URL=http://localhost:8080/v1 OPENAI_API_KEY=local OPENAI_MODEL=qwen3-vl-4b
cd ~/polar && qwen
```
Pick "OpenAI-compatible" if it asks how to log in. Then paste the prompt below.

On a PC it's the same, with the x86_64 Godot build, or LM Studio/Ollama instead of llama.cpp (point `OPENAI_BASE_URL` at it).

## 3. The prompt to paste into Qwen

```
You are a careful junior developer working on Luke's Godot 4.8 game in this folder
(repo Luke-Grundy/Polar-Adventures_Extendo-Mag). You may use the shell, git and gh.
Work ONLY in this repository. Never touch any other repo.

Your loop, one issue at a time:
1. Pick work:
   gh issue list --label good-for-local-ai --state open --search "no:assignee" --limit 5
   Choose the lowest number. Read it fully: gh issue view <N>
   Claim it: gh issue edit <N> --add-assignee @me
   and comment: gh issue comment <N> --body "Local Qwen agent: starting."
2. The issue has everything you need: files, signatures, Godot rules and a context budget.
   Follow its "Context budget" section. Read only the files it names, in small pieces
   (sed -n '1,120p' <file>). For project rules: sed -n '/## Conventions/,/## Gotchas/p' docs/CONTEXT.md
3. Branch from the base branch:
   git fetch origin claude/godot-base
   git checkout -B qwen/issue-<N> origin/claude/godot-base
4. Make ONLY the change the issue asks for, ONLY in the files it names.
   Rules: no new randomness (randi/randf/shuffle); keep Godot names and values unchanged unless
   the issue says to change them; never invent facts, numbers or file paths: check with ls/grep;
   if a fact is unsure, leave it out.
5. Check:
   git diff --stat          (only the named files may appear)
   godot --headless --path . -s tests/run_checks.gd
   The last line must be "All checks passed." If it fails, fix your change, or if you can't,
   run: git checkout -- . ; then comment on the issue what failed and go to step 1.
6. Ship:
   git add <the named files> && git commit -m "<issue title> (#<N>)"
   git push -u origin qwen/issue-<N>
   gh pr create --base claude/godot-base --head qwen/issue-<N> --title "<issue title>" \
     --body "Closes #<N>. Made by Luke's local Qwen agent. <one line on what changed>. run_checks: All checks passed."
7. NEVER merge, approve, close issues, force-push, delete branches, or edit .github/,
   project.godot or tests/run_checks.gd. A reviewer merges.
8. Go back to step 1. Stop after 5 PRs, or when no unassigned issues are left, and print a list
   of the PR links you made.

If an issue is unclear or needs a choice from Luke, comment the question on the issue,
remove your assignment (gh issue edit <N> --remove-assignee @me) and pick the next one.
```

## Notes
- Best first issues for a 4B model: the "Inspector doc comments" ones (#104 to #126) and the "Field guide page" ones. The vision tasks (concept art captions #145, README alt text #146) use the VL part of the model.
- Field guide facts come from a small model, so a reviewer should spot-check each Sources line before merging.
- If a run goes wrong, close its PR on GitHub and delete the `qwen/issue-N` branch; nothing reaches the game until a reviewer merges.
- Two field guide pages never share an `order` number: each issue gives its own.
