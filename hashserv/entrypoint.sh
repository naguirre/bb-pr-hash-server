#!/bin/sh
set -e
# bitbake-hashserv already runs in the foreground and reads all of its
# configuration from HASHSERVER_* environment variables (see README).
exec /opt/bitbake/bin/bitbake-hashserv
