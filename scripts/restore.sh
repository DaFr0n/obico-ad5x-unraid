#!/bin/bash
# Kept for the documented recovery command. Recovery and first installation
# create the same files, so both use install.sh.
exec bash "$(dirname "${BASH_SOURCE[0]}")/install.sh" "$@"
