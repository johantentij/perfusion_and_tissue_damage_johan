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

if ! command -v xcode-select >/dev/null 2>&1; then
    echo "ERROR: Xcode Command Line Tools are required."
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

# 3. Install stripped mgmetis
echo "Installing mgmetis..."

tar xf mgmetis_minus_parmetis.tar.xz

if [ -d "$PROJECT_DIR/mgmetis_minus_parmetis" ]; then
    conda run -n "$ENV_NAME" python -m pip install \
        --no-build-isolation \
        --no-cache-dir \
        "$PROJECT_DIR/mgmetis_minus_parmetis/mgmetis-0.1.1"
else
    echo "ERROR: mgmetis_minus_parmetis directory not found."
    exit 1
fi

rm -rf mgmetis_minus_parmetis

# 4. Install local project packages
echo "Installing in-silico-trial..."

conda run -n "$ENV_NAME" python -m pip install \
    --no-cache-dir "$PROJECT_DIR/in-silico-trial"

echo "Installing bloodflow..."

# bloodflow expects its own copy of in-silico-trial, create a temporary
# symlink to avoid changing the code
ln -s ../in-silico-trial bloodflow/in-silico-trial

conda run -n "$ENV_NAME" python -m pip install \
    --no-cache-dir "$PROJECT_DIR/bloodflow"

# remove symlink
rm bloodflow/in-silico-trial

# 5. Install pip dependencies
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
