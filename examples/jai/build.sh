#!/bin/bash
set -e

pushd shim
bash build.sh
popd

pushd simple
bash build.sh
popd

pushd raylib
bash build.sh
popd
