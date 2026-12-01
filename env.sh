# Source this before using Swift/xtool:  . ./env.sh
# Assumes Swift was installed with swiftly and xtool lives in ~/.local/bin (see README).
export PATH="$HOME/.local/share/swiftly/bin:$HOME/.local/bin:$PATH"
export SWIFTLY_HOME_DIR="$HOME/.local/share/swiftly" SWIFTLY_BIN_DIR="$HOME/.local/share/swiftly/bin"
# Xcode.xip extraction needs many GB of temp space; a small tmpfs /tmp makes it fail or hang.
_here="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
export XTL_TMPDIR="$_here/tmp" TMPDIR="$_here/tmp"
mkdir -p "$XTL_TMPDIR"
