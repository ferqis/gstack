# log.sh RUN [PATTERN]
cd /workspace/gstack
for j in $(gh run view $1 --json jobs --jq '.jobs[]|select(.status=="completed")|.databaseId'); do echo "##### $j $(gh run view $1 --json jobs --jq ".jobs[]|select(.databaseId==$j)|.name[0:30]+\" \"+.conclusion")"; gh api --allow-escape-sequences repos/garrytan/gstack/actions/jobs/$j/logs 2>/dev/null | sed 's/^[^ ]* //; s/\x1b\[[0-9;]*m//g' > ~/.capy/work/$j.log; grep -E "${2:-PROOF|old install|^exit }" ~/.capy/work/$j.log | cut -c1-260; done
