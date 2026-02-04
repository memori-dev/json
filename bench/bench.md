https://github.com/json-iterator/go?tab=readme-ov-file#benchmark

### bench
go env -w GO111MODULE=off; go test -bench=.

### perf
zig build
perf record -F max -g ./zig-out/bin/bench
perf script report flamegraph --template flamgraph_template.html

### alternative profilers
Tracy / ZTracy https://www.reddit.com/r/Zig/comments/zpwoca/comment/j0xfu1c/
valgrind
https://github.com/andrewrk/poop
