#!/usr/bin/env bash
set -euo pipefail

# ==================================================
# macOS installation script
# ==================================================

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_NAME="perfusion"

cd "$PROJECT_DIR"

echo "======================================"
echo " Installing project dependencies"
echo "======================================"

# 1. Check prerequisites
if ! command -v conda >/dev/null 2>&1; then
    echo "ERROR: Conda is not installed."
    exit 1
fi

# 2. Create or update Conda environment
if conda env list | grep -qE "^${ENV_NAME}[[:space:]]"; then
    echo "Updating existing Conda environment..."
    conda env update -n "$ENV_NAME" -f environment.yml
else
    echo "Creating Conda environment..."
    conda env create -f environment.yml
fi

# 3. Install local project packages
echo "Installing in-silico-trial..."

conda run -n "$ENV_NAME" python -m pip install \
    --no-cache-dir "$PROJECT_DIR/in-silico-trial"

echo "Install bloodflow..."

# bloodflow expects its own copy of in-silico-trial, create a temporary
# symlink to avoid changing the code
ln -s ../in-silico-trial bloodflow/in-silico-trial

conda run -n "$ENV_NAME" python -m pip install \
    --no-cache-dir "$PROJECT_DIR/bloodflow"

# remove symlink
rm bloodflow/in-silico-trial

# 4. Install pip dependencies
echo "Installing Python requirements..."

conda run -n "$ENV_NAME" python -m pip install \
    --upgrade pip distlib

conda run -n "$ENV_NAME" python -m pip install \
    --no-cache-dir -r requirements.txt



echo ""
echo "======================================"
echo " Installation finished!"
echo "======================================"
echo ""
echo "Activate with:"
echo "conda activate $ENV_NAME"
echo ""
echo "Run with:"
echo "bash coupled_perfusion_runner.sh"