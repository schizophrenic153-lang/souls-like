#!/bin/bash
set -e

echo "Installing Godot 4.3 (standard)..."

cd /tmp
wget -q https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip
unzip -q Godot_v4.3-stable_linux.x86_64.zip
sudo mv Godot_v4.3-stable_linux.x86_64 /usr/local/bin/godot
sudo chmod +x /usr/local/bin/godot

# Verify installation
godot --version

echo "Godot installed successfully!"
echo "Run 'godot --editor' to start the editor (headless in Codespaces)"
echo "Run 'godot --headless --path /workspaces/<repo>' for CI exports"