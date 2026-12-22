#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v iverilog >/dev/null || ! command -v vvp >/dev/null; then
    echo "Install Icarus Verilog (iverilog and vvp) to run the standalone smoke tests." >&2
    exit 1
fi
mkdir -p build/smoke
iverilog -g2012 -s tb_gba_keyboard -o build/smoke/keyboard.vvp \
    rtl/platform/gba_keyboard.sv tests/tb_gba_keyboard.sv
vvp build/smoke/keyboard.vvp
iverilog -g2012 -s tb_ddram_to_mig -o build/smoke/ddram_to_mig.vvp \
    rtl/platform/ddram_to_mig.sv tests/tb_ddram_to_mig.sv
vvp build/smoke/ddram_to_mig.vvp
