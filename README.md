# print-files-structure

Pretty print files structure

```bash
print_files_structure ./src -d 1

src/
 ├─ testing/
 │  ├─ 1-empty-src/
 │  ├─ 10-hidden-files/
 │  ├─ 11-skip-hidden/
 │  ├─ 2-empty-src-with-hidden/
 │  ├─ 3-multi-files-no-dirs/
 │  ├─ 4-no-files-multi-dirs-one-file/
 │  ├─ 5-files-multi-dirs-one-file/
 │  ├─ 6-no-files-dirs-some-files/
 │  ├─ 7-files-dirs-some-files/
 │  ├─ 8-limit-depth-0/
 │  ├─ 9-limit-depth-1/
 │  └─ tests.zig
 ├─ cli.zig
 ├─ main.zig
 ├─ print.zig
 └─ scanner.zig
```

### Help
```bash
print_files_structure help

Usage:
  print-files-structure [PATH|COMMAND] [OPTIONS]

Examples:
  print-files-structure ./src
  print-files-structure ./src --skip-hidden
  print-files-structure ./src -d 10 --skip-hidden
  print-files-structure ./src -o ./output.txt

Commands:
  help                        Show this help message and exit
  version                     Show version information and exit

Options:
  -h, --help                  Show this help message and exit
  -v, --version               Show version information and exit
  -sh, --skip-hidden          Skip hidden files and directories
  -d, --depth <INTEGER>       Maximum depth of directories to traverse
  -o, --out <PATH>            Relative path for the output file
  -s, --silent                Suppress all console output except errors
```

### Building
```bash
zig build -Doptimize=ReleaseSafe
```

or using [mise](https://mise.jdx.dev/)
```bash
mise build
```
