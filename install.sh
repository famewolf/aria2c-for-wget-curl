#!/bin/sh
# One-liner installer for the aria2c wget/curl stubs. No pip.
#   curl -fsSL https://raw.githubusercontent.com/famewolf/aria2c-for-wget-curl/master/install.sh | sh
# Env: ARIA2C_STUB_BASE overrides the download base (default: GitHub raw).
# Running from a local checkout uses the local wget/__main__.py and curl/__main__.py.
set -eu
BASE=${ARIA2C_STUB_BASE:-https://raw.githubusercontent.com/famewolf/aria2c-for-wget-curl/master}
ID=$(. /etc/os-release 2>/dev/null && echo "$ID" || echo unknown)
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO=sudo
TEST_URL=https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.12.tar.sign

fetch_stubs() {
  if [ -f wget/__main__.py ] && [ -f curl/__main__.py ]; then
    cp wget/__main__.py /tmp/wget-stub; cp curl/__main__.py /tmp/curl-stub
  else
    curl -fsSL "$BASE/wget/__main__.py" -o /tmp/wget-stub
    curl -fsSL "$BASE/curl/__main__.py" -o /tmp/curl-stub
  fi
  chmod +x /tmp/wget-stub /tmp/curl-stub
}

install_debian() {
  export DEBIAN_FRONTEND=noninteractive
  $SUDO apt-get update -qq
  $SUDO apt-get install -y -qq aria2 wget curl python3
  for prog in wget curl; do
    # Save the real binary as <prog>-orig only if missing or clobbered by a stub.
    if [ ! -f /usr/bin/$prog-orig ] || head -c 20 /usr/bin/$prog-orig | grep -q python; then
      real=$(readlink -f /usr/bin/$prog)
      case "$real" in */$prog-stub|*/$prog-orig) $SUDO apt-get install --reinstall -y -qq $prog; real=$(readlink -f /usr/bin/$prog);; esac
      $SUDO cp "$real" /usr/bin/$prog-orig
    fi
    $SUDO install -m 755 /tmp/$prog-stub /usr/bin/$prog-stub
    $SUDO rm -f /usr/bin/$prog  # plain file blocks alternatives takeover
    $SUDO update-alternatives --install /usr/bin/$prog $prog /usr/bin/$prog-orig 30
    $SUDO update-alternatives --install /usr/bin/$prog $prog /usr/bin/$prog-stub 40
  done
}

install_arch() {
  if [ "$(id -u)" -eq 0 ] || sudo -n true 2>/dev/null; then
    $SUDO pacman -Sy --noconfirm aria2 wget curl python
  else
    echo "note: passwordless sudo unavailable; skipping pacman (install aria2 manually if missing)"
    command -v aria2c >/dev/null || echo "WARNING: aria2c not found"
  fi
  mkdir -p "$HOME/.local/bin"
  install -m 755 /tmp/wget-stub "$HOME/.local/bin/wget"
  install -m 755 /tmp/curl-stub "$HOME/.local/bin/curl"
}

fetch_stubs
case "$ID" in
  debian|ubuntu|pop) install_debian ;;
  arch|garuda|endeavouros) install_arch ;;
  *) echo "unsupported distro: $ID" >&2; exit 1 ;;
esac

# Verify both tools route through aria2c.
rm -f /tmp/verify_wget.txt /tmp/verify_curl.txt
wget -O /tmp/verify_wget.txt "$TEST_URL" 2>&1 | grep -q '|OK' && echo "wget: aria2c OK" || echo "wget: VERIFY FAIL"
curl -L -k -o /tmp/verify_curl.txt "$TEST_URL" 2>&1 | grep -q '|OK' && echo "curl: aria2c OK" || echo "curl: VERIFY FAIL"
rm -f /tmp/verify_wget.txt /tmp/verify_curl.txt /tmp/wget-stub /tmp/curl-stub
