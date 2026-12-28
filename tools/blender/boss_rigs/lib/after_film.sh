#!/bin/bash
# Run something longer than ten seconds only outside film hours, only when no film is recording, and only one such script of this chat at a time: bash after_film.sh COMMAND...
L=C:/Users/disha/AsurasPath/work/boss_rigs/one_script.lock
while :; do
	if [ ! -e C:/Users/disha/AsurasPath/work/orch_v/queue/FILM_BLOCK ] && ! python C:/Users/disha/AsurasPath/tools/job_queue.py list | grep -q "running *film" && mkdir "$L" 2>/dev/null; then break; fi
	sleep 20
done
trap 'rmdir "$L"' EXIT
"$@"
