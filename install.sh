#!/bin/sh
# One-liner installer for the aria2c wget/curl stubs. No pip.
#   curl -fsSL https://raw.githubusercontent.com/famewolf/aria2c-for-wget-curl/master/install.sh | sh
# Env: ARIA2C_STUB_BASE overrides the download base (default: GitHub raw).
#      ARIA2C_STUB_ASSUME_YES=1 installs missing tools without prompting.
#      ARIA2C_STUB_NO_INSTALL=1 never installs packages; stubs are installed
#      only for tools already present, and aria2c must already exist.
# Running from a local checkout uses the local wget/__main__.py and curl/__main__.py.
set -eu
BASE=${ARIA2C_STUB_BASE:-https://raw.githubusercontent.com/famewolf/aria2c-for-wget-curl/master}
ID=$(. /etc/os-release 2>/dev/null && echo "$ID" || echo unknown)
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO=sudo
TEST_URL=https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.12.tar.sign

have() { command -v "$1" >/dev/null 2>&1; }
can_sudo() { [ "$(id -u)" -eq 0 ] || sudo -n true 2>/dev/null; }

# Package name for a command, per distro family.
pkg_for() {
  case "$ID" in
    debian|ubuntu|pop) case "$1" in aria2c) echo aria2;; python) echo python3;; *) echo "$1";; esac ;;
    *) case "$1" in aria2c) echo aria2;; python) echo python;; *) echo "$1";; esac ;;
  esac
}

# Print space-separated package names for every missing tool, in a fixed order.
missing_pkgs() {
  for tool in aria2c wget curl python3; do
    have "$tool" || echo -n "$(pkg_for "$tool") "
  done
}

fetch_stubs() {
  if [ -f wget/__main__.py ] && [ -f curl/__main__.py ]; then
    cp wget/__main__.py /tmp/wget-stub; cp curl/__main__.py /tmp/curl-stub
  else
    curl -fsSL "$BASE/wget/__main__.py" -o /tmp/wget-stub
    curl -fsSL "$BASE/curl/__main__.py" -o /tmp/curl-stub
  fi
  chmod +x /tmp/wget-stub /tmp/curl-stub
}

# Install only the missing packages. aria2c is the hard requirement; wget/curl
# are best-effort. Returns 0 if nothing is missing or the install succeeded.
install_missing() {
  pkgs=$(missing_pkgs)
  [ -z "${pkgs% }" ] && return 0
  echo "Missing tools: $pkgs"
  if [ "${ARIA2C_STUB_NO_INSTALL:-0}" = 1 ]; then
    echo "ARIA2C_STUB_NO_INSTALL=1: not installing packages."
    return 1
  fi
  if [ "${ARIA2C_STUB_ASSUME_YES:-0}" != 1 ] && [ -t 0 ]; then
    printf 'Install missing packages (%s)? [Y/n] ' "$pkgs"
    read -r ans || ans=y
    case "$ans" in n|N|no|NO) echo "Skipping package install."; return 1;; esac
  fi
  if ! can_sudo; then
    echo "WARNING: no passwordless sudo; cannot install: $pkgs" >&2
    echo "Install them manually, then re-run this installer." >&2
    return 1
  fi
  case "$ID" in
    debian|ubuntu|pop)
      export DEBIAN_FRONTEND=noninteractive
      $SUDO apt-get update -qq
      $SUDO apt-get install -y -qq $pkgs ;;
    arch|garuda|endeavouros)
      $SUDO pacman -Sy --noconfirm $pkgs ;;
    *)
      echo "unsupported distro: $ID" >&2; return 1 ;;
  esac
}

# Debian: register $prog-stub via update-alternatives, saving the real binary
# as $prog-orig. Skips gracefully when no real binary exists to fall back to.
install_debian_prog() {
  prog=$1
  if ! have "$prog" && [ ! -f "/usr/bin/$prog-orig" ]; then
    echo "WARNING: real $prog not found; skipping $prog stub." >&2
    return 0
  fi
  if [ ! -f /usr/bin/$prog-orig ] || head -c 20 /usr/bin/$prog-orig | grep -q python; then
    real=$(readlink -f /usr/bin/$prog)
    case "$real" in */$prog-stub|*/$prog-orig) $SUDO apt-get install --reinstall -y -qq $prog; real=$(readlink -f /usr/bin/$prog);; esac
    $SUDO cp "$real" /usr/bin/$prog-orig
  fi
  $SUDO install -m 755 /tmp/$prog-stub /usr/bin/$prog-stub
  $SUDO rm -f /usr/bin/$prog  # plain file blocks alternatives takeover
  $SUDO update-alternatives --install /usr/bin/$prog $prog /usr/bin/$prog-orig 30
  $SUDO update-alternatives --install /usr/bin/$prog $prog /usr/bin/$prog-stub 40
}

# Arch/Garuda: PATH-shadow via ~/.local/bin. Skips when no real binary exists.
install_arch_prog() {
  prog=$1
  if ! have "$prog" && [ ! -f "/usr/bin/$prog-orig" ]; then
    echo "WARNING: real $prog not found; skipping $prog stub." >&2
    return 0
  fi
  install -m 755 /tmp/$prog-stub "$HOME/.local/bin/$prog"
}

fetch_stubs
install_missing || true
if ! have aria2c; then
  echo "ERROR: aria2c is required and still not installed; stubs not installed." >&2
  echo "Install aria2 (apt/pacman) and re-run, or set ARIA2C_STUB_ASSUME_YES=1." >&2
  rm -f /tmp/wget-stub /tmp/curl-stub
  exit 1
fi

case "$ID" in
  debian|ubuntu|pop) install_debian_prog wget; install_debian_prog curl ;;
  arch|garuda|endeavouros)
    mkdir -p "$HOME/.local/bin"
    install_arch_prog wget; install_arch_prog curl ;;
  *) echo "unsupported distro: $ID" >&2; rm -f /tmp/wget-stub /tmp/curl-stub; exit 1 ;;
esac

# Verify each installed stub routes through aria2c.
for prog in wget curl; do
  case "$ID" in
    arch|garuda|endeavouros) [ -f "$HOME/.local/bin/$prog" ] || continue ;;
    *) update-alternatives --query "$prog" 2>/dev/null | grep -q "$prog-stub" || continue ;;
  esac
  case "$prog" in
    wget) wget -O /tmp/verify_$prog.txt "$TEST_URL" 2>&1 | grep -q '|OK' && echo "wget: aria2c OK" || echo "wget: VERIFY FAIL" ;;
    curl) curl -L -k -o /tmp/verify_$prog.txt "$TEST_URL" 2>&1 | grep -q '|OK' && echo "curl: aria2c OK" || echo "curl: VERIFY FAIL" ;;
  esac
  rm -f /tmp/verify_$prog.txt
done
rm -f /tmp/wget-stub /tmp/curl-stub
