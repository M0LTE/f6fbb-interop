#!/bin/bash
# Headless xfbbd launcher. xfbbd reads its sysop console from fd 0; on /dev/null
# the constant EOF makes its select()/read(0) loop busy-spin at 100% CPU. Give it
# a stdin that blocks forever (a fifo nobody writes to) so the console path idles.
# FBB's data files are pre-created at build time (build/45-fbb-firstinit.sh), so
# there are no first-run "create file? (Y/N)" prompts to answer here.
exec /usr/local/sbin/xfbbd 0< <(exec sleep infinity)
