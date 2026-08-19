#!/bin/bash

# Select directory using FZF
PROJECT_DIR=$(
  { find ~/projects ~/ia ~/dev -maxdepth 1 -mindepth 1 -type d 2>/dev/null; echo "$HOME/dotfiles"; } \
  | fzf --prompt="Select project: "
)

# Exit if no directory is selected
[ -z "$PROJECT_DIR" ] && exit 1

# Extract directory name for session/workspace name
SESSION_NAME=$(basename "$PROJECT_DIR")

# Check if the workspace already exists in Herdr
WORKSPACE_ID=$(python3 -c "
import json, subprocess
try:
    out = subprocess.check_output(['herdr', 'workspace', 'list'], stderr=subprocess.DEVNULL)
    data = json.loads(out)
    for ws in data.get('result', {}).get('workspaces', []):
        if ws.get('label') == '$SESSION_NAME':
            print(ws.get('workspace_id', ''))
            break
except Exception:
    pass
")

# Create new workspace and tabs if it doesn't exist
if [ -z "$WORKSPACE_ID" ]; then
  # 1. Create workspace (Window 1: nvim)
  CREATE_RES=$(herdr workspace create --label "$SESSION_NAME" --cwd "$PROJECT_DIR" --no-focus)
  WORKSPACE_ID=$(echo "$CREATE_RES" | python3 -c "import sys, json; print(json.load(sys.stdin)['result']['workspace']['workspace_id'])")
  TAB1_ID=$(echo "$CREATE_RES" | python3 -c "import sys, json; print(json.load(sys.stdin)['result']['tab']['tab_id'])")
  PANE1_ID=$(echo "$CREATE_RES" | python3 -c "import sys, json; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")

  # Configure Window 1: nvim
  herdr tab rename "$TAB1_ID" "nvim" >/dev/null 2>&1
  herdr pane run "$PANE1_ID" "nvim ."

  # 2. Window 2: execute
  TAB2_RES=$(herdr tab create --workspace "$WORKSPACE_ID" --cwd "$PROJECT_DIR" --label "execute" --no-focus)
  PANE2_ID=$(echo "$TAB2_RES" | python3 -c "import sys, json; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")

  # Sync GitHub issues in the execution window if gh-sync exists
  if [ -d "$PROJECT_DIR/.git" ]; then
    if command -v gh-sync >/dev/null 2>&1; then
      herdr pane run "$PANE2_ID" "gh-sync"
    elif [ -f "$HOME/.local/bin/gh-sync" ]; then
      herdr pane run "$PANE2_ID" "$HOME/.local/bin/gh-sync"
    fi
  fi

  # Run dev start script if it exists
  if [ -f "$PROJECT_DIR/scripts/dev-start-in-tmux.sh" ]; then
    herdr pane run "$PANE2_ID" "bash scripts/dev-start-in-tmux.sh"
  elif [ -f "$PROJECT_DIR/scripts/dev-start.sh" ]; then
    herdr pane run "$PANE2_ID" "bash scripts/dev-start.sh"
  fi

  # 3. Window 3: gitzz (lazygit)
  TAB3_RES=$(herdr tab create --workspace "$WORKSPACE_ID" --cwd "$PROJECT_DIR" --label "gitzz" --no-focus)
  PANE3_ID=$(echo "$TAB3_RES" | python3 -c "import sys, json; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")
  herdr pane run "$PANE3_ID" "lazygit"

  # 4. Window 4: codex
  TAB4_RES=$(herdr tab create --workspace "$WORKSPACE_ID" --cwd "$PROJECT_DIR" --label "codex" --no-focus)
  PANE4_ID=$(echo "$TAB4_RES" | python3 -c "import sys, json; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")
  if [[ "$PROJECT_DIR" == "$HOME/ia/"* ]]; then
    herdr pane run "$PANE4_ID" "cd ~/ia && codex"
  else
    herdr pane run "$PANE4_ID" "codex"
  fi

  # 5. Window 5: agy
  TAB5_RES=$(herdr tab create --workspace "$WORKSPACE_ID" --cwd "$PROJECT_DIR" --label "agy" --no-focus)
  PANE5_ID=$(echo "$TAB5_RES" | python3 -c "import sys, json; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")
  herdr pane run "$PANE5_ID" "agy"

  # Select Window 1 (nvim) initially
  herdr tab focus "$TAB1_ID" >/dev/null 2>&1
fi

# Switch to workspace
herdr workspace focus "$WORKSPACE_ID" >/dev/null 2>&1

# Handle attaching if we are not already inside Herdr
if [ -z "$HERDR_PANE_ID" ] && [ -z "$HERDR_ENV" ]; then
  herdr
fi
