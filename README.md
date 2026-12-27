# aria2c-for-wget-curl

Stubs of `wget` and `curl` that translate supported flags to an `aria2c`
command (`-s 8 -x 8` by default: 8 splits, 8 connections per server) and
fall back to the original binary whenever a flag cannot be replicated.
The stub is a single Python script per tool; there is no pip package —
`setup.py` is vestigial.

## Install (one-liner, no pip)

```sh
curl -fsSL https://raw.githubusercontent.com/famewolf/aria2c-for-wget-curl/master/install.sh | sh
```

`install.sh` downloads the two stub scripts, installs `aria2` (apt on
Debian/Ubuntu, pacman on Arch/Garuda), keeps the real binaries as
`wget-orig`/`curl-orig` for fallback, and registers the stubs via
`update-alternatives` (Debian) or `~/.local/bin` PATH shadow (Arch).
Set `ARIA2C_STUB_BASE` to override the download base; running from a local
checkout uses the local files. Manual steps below remain the reference.

## Configure parallelism (optional — nothing to set by default)

Plain `wget`/`curl` already use aria2c with 8 splits / 8 connections.
Existing scripts need no changes. The env vars below only tune that:

```sh
ARIA2C_STUB_SPLIT=16 ARIA2C_STUB_CONNECTIONS=16 wget https://example.com/big.iso
ARIA2C_STUB_SPLIT=1 wget https://example.com/small.txt   # single connection
```

## Debian / Ubuntu (update-alternatives)

```sh
sudo apt install aria2 wget curl
sudo cp /usr/bin/wget /usr/bin/wget-orig
sudo cp /usr/bin/curl /usr/bin/curl-orig
# install wget/__main__.py as /usr/bin/wget-stub and curl/__main__.py as /usr/bin/curl-stub
sudo update-alternatives --install /usr/bin/wget wget /usr/bin/wget-orig 30
sudo update-alternatives --install /usr/bin/wget wget /usr/bin/wget-stub 40
sudo update-alternatives --install /usr/bin/curl curl /usr/bin/curl-orig 30
sudo update-alternatives --install /usr/bin/curl curl /usr/bin/curl-stub 40
```

The stub resolves the original binary as `<prog>-orig`, then `/usr/bin/<prog>`,
skipping itself. `-h`/`--help`, unknown flags, and unreplicable flags
(`-f`, `-I`, `-w`, `-D`, `-J`, `-C`, `-G`, auth, `--cookie-jar`, …) run the
original silently. Pass `--orig` to force the original.

Revert: `sudo update-alternatives --config wget` (and `curl`), pick `-orig`.

## Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/famewolf/aria2c-for-wget-curl/master/uninstall.sh | sh
```

Removes the stubs and restores the original binaries (Debian: drops the
stub alternative and puts the real binary back at `/usr/bin/<prog>`;
Arch: removes the `~/.local/bin` shadows).

`install.sh` checks for `aria2c`, `wget`, `curl`, and `python3` first and
installs only what's missing (prompts on a TTY; auto-installs when piped;
`ARIA2C_STUB_ASSUME_YES=1` / `ARIA2C_STUB_NO_INSTALL=1` override). `aria2c`
is required — if it still isn't installed after the attempt, no stubs are
installed. A missing `wget`/`curl` skips just that stub.

## Arch / other (PATH shadow)

No `update-alternatives`. Copy the stub to `~/.local/bin/wget` and
`~/.local/bin/curl` (ahead of `/usr/bin` in PATH). The original is found at
`/usr/bin/<prog>`. `wget-orig`/`curl-orig` copies are optional but take
precedence if present.

## Flag mapping (2026-12-25)

Every flag is either mapped to an aria2c option, accepted as a no-op
(aria2c's default already matches), or falls back to the original binary.
Unknown flags always fall back. Exit codes propagate from whichever
binary ran. Tested against aria2c 1.37, wget 1.25, curl 8.24.

### curl

#### Mapped

| Flag | aria2c |
|---|---|
| `-o` / `--output` | `--dir` + basename (absolute path) |
| `-c` / `-C -` | `-c` (resume) |
| `-L` | — (redirects are aria2c default) |
| `-k` / `--insecure` | `--check-certificate=false` |
| `-m` / `--max-time` | `--timeout` (connection timeout; approximation of a total-time cap) |
| `--connect-timeout` | — |
| `--retry` | `-m` |
| `--retry-delay` | `--retry-wait` |
| `--limit-rate` | `--max-overall-download-limit` |
| `--speed-limit` | `--lowest-speed-limit` |
| `--cacert` | `--ca-certificate` |
| `--cert` / `--key` | — (PEM only) |
| `--cookie` | `--load-cookies` |
| `--cookie-jar` | `--save-cookies` |
| `-x` | `--all-proxy` |
| `-U` | `--all-proxy-user` / `--all-proxy-passwd` |
| `-p` | `--all-proxy-tunnel` |
| `-A` | `--user-agent` |
| `-e` | `--referer` |
| `-H` / `--header` | — (no `@file` form) |
| `-u` | `--http-user` / `--http-passwd` |
| `-4` | `--disable-ipv6` |
| `-6` | `--disable-ipv6=false` |
| `-n` / `--netrc` | `--no-netrc=false` |
| `--no-netrc` | — |
| `-s` | `-q` |
| `--output-dir` | `--dir` |
| `--proto-default` | prepends scheme to schemeless URLs |

#### No-op (accepted; aria2c default matches)

| Flag | aria2c |
|---|---|
| `-O` | — |
| `-R` / `--remote-time` | — |
| `--create-dirs` | — |
| `-v` | — |
| `-#` | — |
| `-S` | — |
| `-N` | — |
| `--http1.1` | — |
| `--http2` | — |
| `--retry-all-errors` | — |
| `--no-progress-meter` | `-q` |

#### Fallback (aria2c cannot replicate)

| Flag |
|---|
| `-f` |
| `-I` |
| `-w` |
| `-D` |
| `-G` |
| `-J` |
| `-C <offset>` |
| `-2` / `-3` |
| `--http1.0` |
| `--capath` |
| `--dns-servers` |
| `--max-redirs` |
| `--max-filesize` |
| `--disallow-username-in-url` |
| upload (`-T`, `-d`, `-F`) |
| auth |
| `--trace` |
| `--resolve` |
| `--connect-to` |
| `--abstract-unix-socket` |
| `.curlrc` |

### wget

#### Mapped

| Flag | aria2c |
|---|---|
| `-O` | `--dir` + basename (absolute path) |
| `-c` | resume |
| `-t` | `-m` |
| `-T` | `-t` |
| `--connect-timeout` | — |
| `--limit-rate` | `--max-overall-download-limit` |
| `--bind-address` | `--interface` |
| `-P` | `--dir` |
| `-q` | `-q` |
| `-d` | `--log-level=debug` |
| `-o` / `-a` | `-l` |
| `-i` | `-i` |
| `-N` | `--conditional-get` |
| `--header` | — |
| `--referer` | — |
| `-U` | — |
| `--http-user` / `--http-password` | — |
| `--proxy-user` / `--proxy-password` | `--all-proxy-user` / `--all-proxy-passwd` |
| `--user` / `--password` | `--http-*` + `--ftp-*` |
| `--no-cache` | `--http-no-cache` |
| `--no-http-keep-alive` | — |
| `--load-cookies` | — |
| `--save-cookies` | — |
| `--no-check-certificate` | — |
| `--certificate` | — |
| `--private-key` | — |
| `--ca-certificate` | — |
| `--ftp-user` / `--ftp-password` | — |
| `--no-passive-ftp` | `--ftp-pasv=false` |
| `--no-netrc` | — |
| `--auth-no-challenge` | `--http-auth-challenge=false` |
| `--wait` | `--retry-wait` |

#### No-op (accepted; aria2c default matches)

| Flag | Note |
|---|---|
| `-v` | |
| `-nv` | |
| `--progress` | |
| `--no-host-directories` | |
| `--force-directories` | |
| `--retry-connrefused` | |
| `--no-clobber` | aria2c default refuses overwrite |
| `--ignore-case` | |

#### Fallback (aria2c cannot replicate)

| Flag |
|---|
| `--content-disposition` |
| `--trust-server-names` |
| `--ca-directory` |
| non-PEM `--private-key-type` |
| `-r` |
| `-np` |
| `--spider` |
| `--background` |
| `--mirror` |
| upload/post |
| `--use-askpass` |

## Note

* If a command cannot be translated, it falls back to the original program.
* Use `--orig` to use the original program.
* `.curlrc` is not supported.
