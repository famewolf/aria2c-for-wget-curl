#!/bin/sh
# Uninstall the aria2c wget/curl stubs and restore the original binaries.
#   curl -fsSL https://raw.githubusercontent.com/famewolf/aria2c-for-wget-curl/master/uninstall.sh | sh
set -eu
ID=$(. /etc/os-release 2>/dev/null && echo "$ID" || echo unknown)
SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO=sudo

uninstall_debian_prog() {
  prog=$1
  if [ -f /usr/bin/$prog-stub ]; then
    $SUDO update-alternatives --remove $prog /usr/bin/$prog-stub 2>/dev/null || true
    $SUDO rm -f /usr/bin/$prog-stub
  fi
  if [ -f /usr/bin/$prog-orig ]; then
    $SUDO update-alternatives --remove $prog /usr/bin/$prog-orig 2>/dev/null || true
    # Restore the real binary in place of the alternatives symlink.
    $SUDO cp /usr/bin/$prog-orig /usr/bin/$prog
    $SUDO chmod +x /usr/bin/$prog
    $SUDO rm -f /usr/bin/$prog-orig
  fi
  echo "$prog: restored"
}

uninstall_arch_prog() {
  prog=$1
  rm -f "$HOME/.local/bin/$prog"
  if [ -f "/usr/bin/$prog-orig" ] && ! head -c 4 "/usr/bin/$prog" 2>/dev/null | grep -q ELF; then
    # Only restore when /usr/bin/$prog is missing or not a real binary.
    if [ "$(id -u)" -eq 0 ] || sudo -n true 2>/dev/null; then
      $SUDO cp "/usr/bin/$prog-orig" "/usr/bin/$prog"
      $SUDO chmod +x "/usr/bin/$prog"
      $SUDO rm -f "/usr/bin/$prog-orig"
    else
      echo "WARNING: /usr/bin/$prog-orig kept; restore it manually (need sudo)." >&2
    fi
  fi
  echo "$prog: restored"
}

case "$ID" in
  debian|ubuntu|pop) uninstall_debian_prog wget; uninstall_debian_prog curl ;;
  arch|garuda|endeavouros) uninstall_arch_prog wget; uninstall_arch_prog curl ;;
  *) echo "unsupported distro: $ID" >&2; exit 1 ;;
esac
echo "Done. Verify: command -v wget curl; wget --version | head -1; curl --version | head -1"
