#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
AGENT_NAME="eks-operation-review"

KIRO_AGENTS_DIR="$HOME/.kiro/agents"
RESOURCES_DIR="$HOME/.kiroresources/agents/$AGENT_NAME"
SKILLS_DIR="$RESOURCES_DIR/skills/eks-best-practices-review"

echo "🚀 Deploying $AGENT_NAME Kiro CLI agent..."

# Create directories
mkdir -p "$KIRO_AGENTS_DIR" "$SKILLS_DIR"

# Copy agent JSON config
cp "$SCRIPT_DIR/eks-operation-review.json" "$KIRO_AGENTS_DIR/$AGENT_NAME.json"
echo "  ✓ Agent config → $KIRO_AGENTS_DIR/$AGENT_NAME.json"

# Copy resources
cp "$SCRIPT_DIR/prompt.md" "$RESOURCES_DIR/prompt.md"
echo "  ✓ Prompt → $RESOURCES_DIR/prompt.md"

cp "$SCRIPT_DIR/eks-report-template.html" "$RESOURCES_DIR/eks-report-template.html"
echo "  ✓ HTML template → $RESOURCES_DIR/eks-report-template.html"

cp "$SCRIPT_DIR/skills/eks-best-practices-review/SKILL.md" "$SKILLS_DIR/SKILL.md"
echo "  ✓ Skill → $SKILLS_DIR/SKILL.md"

echo ""
echo "✅ Deployed successfully!"
echo ""
echo "Prerequisites (install if not already present):"
echo "  npm install -g kubernetes-mcp-server"
echo "  pip install uv  # or: brew install uv"
echo ""
echo "Run with:"
echo "  kiro-cli chat --agent $AGENT_NAME"
