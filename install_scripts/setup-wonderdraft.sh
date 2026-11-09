#!/usr/bin/env bash
# Registers a Wonderdraft .deb (any filename) with Nix's `requireFile` mechanism
# so nixpkgs' `wonderdraft` package can build, then wires it into the flake's
# system packages.
#
# Usage: setup-wonderdraft.sh /path/to/Wonderdraft-whatever.deb
set -euo pipefail

if [ $# -ne 1 ]; then
    echo "Usage: $0 <path-to-wonderdraft.deb>" >&2
    exit 1
fi

src_deb=$1
repo_dir=$(cd "$(dirname "$0")/.." && pwd)
pkgs_file="$repo_dir/config/pkgs/nixpkgs.nix"

if [ ! -f "$src_deb" ]; then
    echo "error: '$src_deb' is not a file" >&2
    exit 1
fi

echo "==> Reading expected Wonderdraft source metadata from flake.lock's nixpkgs..."
expected_name=$(nix eval --impure --raw --expr '
    let flake = builtins.getFlake "'"$repo_dir"'";
        pkgs = import flake.inputs.nixpkgs { system = "x86_64-linux"; config.allowUnfree = true; };
    in pkgs.wonderdraft.src.name
')
expected_hash=$(nix eval --impure --raw --expr '
    let flake = builtins.getFlake "'"$repo_dir"'";
        pkgs = import flake.inputs.nixpkgs { system = "x86_64-linux"; config.allowUnfree = true; };
    in pkgs.wonderdraft.src.outputHash
')
echo "    expected file: $expected_name"
echo "    expected hash: $expected_hash"

actual_hash=$(nix hash file --type sha256 --sri "$src_deb")

if [ "$actual_hash" != "$expected_hash" ]; then
    echo "error: hash mismatch" >&2
    echo "  '$src_deb' hashes to $actual_hash" >&2
    echo "  nixpkgs' wonderdraft package expects $expected_hash" >&2
    echo "This usually means the Wonderdraft version doesn't match what's pinned in nixpkgs." >&2
    echo "Download the matching Linux64 .deb from your Wonderdraft account and retry." >&2
    exit 1
fi

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
staged="$tmpdir/$expected_name"
cp "$src_deb" "$staged"

echo "==> Registering $expected_name in the Nix store..."
store_path=$(nix-store --add-fixed sha256 "$staged")
echo "    added: $store_path"

echo "==> Building wonderdraft to confirm it works..."
NIXPKGS_ALLOW_UNFREE=1 nix build --no-link --impure --expr '
    let flake = builtins.getFlake "'"$repo_dir"'";
        pkgs = import flake.inputs.nixpkgs { system = "x86_64-linux"; config.allowUnfree = true; };
    in pkgs.wonderdraft
'

echo "==> Adding wonderdraft to $pkgs_file (if not already present)..."
if grep -qE '(^|[^a-zA-Z0-9_])wonderdraft([^a-zA-Z0-9_]|$)' "$pkgs_file"; then
    echo "    already present, skipping"
else
    sed -i 's/^\( *\)krita$/\1krita\n\1wonderdraft/' "$pkgs_file"
    if ! grep -qE '(^|[^a-zA-Z0-9_])wonderdraft([^a-zA-Z0-9_]|$)' "$pkgs_file"; then
        echo "error: could not automatically insert 'wonderdraft' into $pkgs_file" >&2
        echo "Add it manually to environment.systemPackages." >&2
        exit 1
    fi
    echo "    added next to 'krita'"
fi

echo
echo "Done. Review the diff in $pkgs_file, then run:"
echo "  sudo nixos-rebuild switch --flake $repo_dir#nixos"
