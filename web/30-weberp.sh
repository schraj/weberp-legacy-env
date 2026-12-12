# Sourced by the image's entrypoint on every container start.
# /legacy is the webERP source, mounted read-only. webERP wants config.php and its company folder inside
# its own tree, so the tree is copied to /app (inside the container) and the prepared files are laid on top.
if [ ! -f /app/index.php ]; then
    echo "weberp: copying source to /app"
    mkdir -p /app
    tar -C /legacy --exclude=./.git -cf - . | tar -C /app -xf -    # a git clone's history is not needed
    chown -R application:application /app
fi
if [ "${WEBERP_SEED_MODE:-run}" = "build" ]; then
    echo "weberp: seed-build mode, no prepared config.php (the web installer will run)"
else
    /usr/local/bin/weberp-restore-files
fi
