# bb-pr-hash-server

"Minimal" container images for the three caching services that speed up a shared
OE/bitbake build:

| Image         | Service                          | Port | Base            |
|---------------|----------------------------------|------|-----------------|
| `bb-prserv`   | bitbake PR Server                | 8585 | `python:alpine` |
| `bb-hashserv` | bitbake Hash Equivalence Server  | 8686 | `python:alpine` |
| `bb-sstate`   | static HTTP sstate mirror        | 8080 | `scratch`       |

Each service is a separate image. The two bitbake images pin **bitbake `2.18`**,
the version shipped with **Yocto 6.0 (wrynose)**. Override with the
`BITBAKE_VERSION` build-arg to track a different release.

Images are published to GHCR:

```
ghcr.io/naguirre/bb-prserv
ghcr.io/naguirre/bb-hashserv
ghcr.io/naguirre/bb-sstate
```

## Quick start

```sh
# PR Server: keeps PR (package revision) values stable.
podman run -d --init --name bb-prserv -p 8585:8585 -v ./data/prserv:/data \
    ghcr.io/naguirre/bb-prserv

# Hash Equivalence Server: enables sstate reuse via hash equivalence
podman run -d --init --name bb-hashserv -p 8686:8686 -v ./data/hashserv:/data \
    ghcr.io/naguirre/bb-hashserv

# sstate mirror: serves your SSTATE_DIR over HTTP (read-only)
podman run -d --name bb-sstate -p 8080:8080 -v /path/to/sstate-cache:/sstate-cache:ro \
    ghcr.io/naguirre/bb-sstate
```

## Run as systemd services (Quadlet)

Quadlet files are provided as exampme, they are located in the
[Quadlet](quadlet/) directory. Copy them to the podman systemd generator
directory and start them:

```sh
# rootless
cp quadlet/*.container ~/.config/containers/systemd/
systemctl --user daemon-reload
systemctl --user start bb-prserv bb-hashserv bb-sstate

```

Edit `bb-sstate.container`'s `Volume=` to point at your build host's
`SSTATE_DIR` before starting. `Restart=always` keeps the services up across
reboots.


## How to configure Yocto to use it

Add it into your Yocto build (`local.conf`)

```python
# PR Server
PRSERV_HOST = "<host>:8585"

# Hash Equivalence Server
BB_HASHSERVE = "<host>:8686"
BB_SIGNATURE_HANDLER = "OEEquivHash"

# sstate mirror
SSTATE_MIRRORS = "file://.* http://<host>:8080/PATH;downloadfilename=PATH"
```

## Configuration

### `bb-prserv`

| Env var           | Default                 | Description                          |
|-------------------|-------------------------|--------------------------------------|
| `PRSERV_FILE`     | `/data/prserv.sqlite3`  | Database file                        |
| `PRSERV_LOGLEVEL` | `INFO`                  | Log level                            |
| `PRSERV_HOST`     | `0.0.0.0`               | Bind address                         |
| `PRSERV_PORT`     | `8585`                  | Bind port                            |
| `PRSERV_READ_ONLY`| _(unset)_               | Set to `1`/`true` for read-only mode |
| `PRSERV_UPSTREAM` | _(none)_                | Upstream PR service (`host:port`)    |


### `bb-hashserv`

| Env var                  | Default              | Description                       |
|--------------------------|----------------------|-----------------------------------|
| `HASHSERVER_BIND`        | `:8686`              | Bind address (TCP `ADDRESS:PORT`) |
| `HASHSERVER_DB`          | `/data/hashserv.db`  | Database file                     |
| `HASHSERVER_LOG_LEVEL`   | `INFO`               | Log level                         |
| `HASHSERVER_UPSTREAM`    | _(none)_             | Upstream hash server              |
| `HASHSERVER_READ_ONLY`   | _(unset)_            | Disable client hash reports       |
| `HASHSERVER_ADMIN_USER` / `HASHSERVER_ADMIN_PASSWORD` | _(none)_ | Admin credentials |

Defaults to a plain TCP bind (`:8686`); clients connect with `BB_HASHSERVE =
"host:8686"`. The image also bundles the `websockets` package, so you can switch
to the WebSocket transport with `HASHSERVER_BIND=ws://:8686` (clients then use
`BB_HASHSERVE = "ws://host:8686"`).

### `bb-sstate`

Serves `/sstate-cache` over HTTP on port 8080 with directory listing enabled,
using a single static [`static-web-server`](https://static-web-server.net/)
binary on a `scratch` base. The defaults work out of the box; override via these
`static-web-server` env vars:

| Env var                    | Default          | Description                     |
|----------------------------|------------------|---------------------------------|
| `SERVER_HOST`              | `0.0.0.0`        | Bind address                    |
| `SERVER_PORT`              | `8080`           | Bind port                       |
| `SERVER_ROOT`              | `/sstate-cache`  | Directory served                |
| `SERVER_DIRECTORY_LISTING` | `true`           | Enable directory listing        |

**The cache is read-only over HTTP.** Populate it out-of-band: mount your build
host's `SSTATE_DIR` at `/sstate-cache` (read-only is fine), or rsync/NFS-sync
artifacts into the volume. This container does not accept uploads.

## Building locally

```sh
podman build -t bb-prserv   ./prserv
podman build -t bb-hashserv ./hashserv
podman build -t bb-sstate   ./sstate

# Track a different Yocto release:
podman build --build-arg BITBAKE_VERSION=scarthgap -t bb-prserv ./prserv
```

## License

The contents of this repository — the Containerfiles, the `bb-prserv-foreground`
launcher, the Quadlet units, and the documentation — are licensed under the
**MIT** license; see [LICENSE](LICENSE).

The `bb-prserv` and `bb-hashserv` images bundle **bitbake**, which is cloned
from the OpenEmbedded project at build time and is **not** covered by the MIT
license above. bitbake is licensed under **GPL-2.0-only**. Its license files are
included in the images under `/opt/bitbake`: the top-level
[`LICENSE`](https://github.com/openembedded/bitbake/blob/2.18/LICENSE) and the
full text in
[`LICENSE.GPL-2.0-only`](https://github.com/openembedded/bitbake/blob/2.18/LICENSE.GPL-2.0-only).
