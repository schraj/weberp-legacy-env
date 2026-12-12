# Sourced by the image's php-fpm start script just before it execs php-fpm.
# Workers are forked from this process, so every PHP request sees the fixed clock.
if [ -n "${FAKETIME:-}" ]; then
    export LD_PRELOAD=/usr/local/lib/faketime/libfaketime.so.1
    export DONT_FAKE_MONOTONIC=1
fi
