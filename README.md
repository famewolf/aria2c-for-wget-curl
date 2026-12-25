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

## Arch / other (PATH shadow)

No `update-alternatives`. Copy the stub to `~/.local/bin/wget` and
`~/.local/bin/curl` (ahead of `/usr/bin` in PATH). The original is found at
`/usr/bin/<prog>`. `wget-orig`/`curl-orig` copies are optional but take
precedence if present.

## Flag coverage (2026-12-25)

Tested against aria2c 1.36/1.37, wget 1.21/1.25, curl 7.88/8.24.
Covered: `-O`/`-o` (absolute and relative), `-c`/`-C -` (resume),
`-P`/`--directory-prefix`, `--limit-rate`, `-m`/`--max-time`, `-k`/`--insecure`
(`--check-certificate=false`), `-L`, `-v`, `-#`, `--progress`, headers,
proxy, user-agent, referer, `--timeout`, `--netrc`, `--no-cookies`,
`--content-disposition`, `--header`, `--connect-timeout`, `--max-filesize`.
Not covered (falls back to original): upload, cookies, auth, HEAD,
write-out formats, directory listings, `--http1.1`/`--http2` (accepted,
ignored), `.curlrc`.

## Note

* If a command cannot be translated, it falls back to the original program.
* Use `--orig` to use the original program.
* `.curlrc` is not supported.
