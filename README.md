# pdfbates

Adds Bates page numbers to PDF files, in-place.

## Usage

```bash
pdfbates .                        # number all *.pdf / *.PDF in current directory
pdfbates -a                       # same
pdfbates report.pdf notes.pdf     # number specific files
pdfbates -s 100 -p 6 exhibit.pdf  # start at 100, zero-pad to 6 digits
pdfbates -n .                     # dry-run: show what would happen, modify nothing
pdfbates -v .                     # verbose: report each file as it's numbered
pdfbates -q .                     # quiet: no output unless there's an error
pdfbates -- -oddly-named.pdf      # use -- to pass filenames starting with -
```

`pdfbates` is silent on success by default (the Rule of Silence) — pass `-v` to see which files were numbered.

## Options

| Flag | Long form | Description |
|------|-----------|-------------|
| `-s N` | `--start N` | Starting Bates number (default: `1`) |
| `-p N` | `--pad N` | Zero-pad Bates numbers to `N` digits (default: `0`) |
| `.` or `-a` | `--all` | Process all `*.pdf` / `*.PDF` in current directory |
| `-n` | `--dry-run` | Show what would be done without modifying files |
| `-v` | `--verbose` | Report each file as it's numbered (default: silent on success) |
| `-q` | `--quiet` | Suppress all non-error output, overriding `-v` |
| `-V` | `--version` | Print version and backend version, then exit |
| `-h` | `--help` | Print help and exit |
| `--` | | End of options; treat remaining args as filenames |

## Installation

```bash
git clone https://github.com/marekkowalczyk/pdfbates.git
cd pdfbates
make install
```

`make install` symlinks `pdfbates` into `$PREFIX/bin` (default `PREFIX=/usr/local`; override with `make install PREFIX=...`). Run `make uninstall` to remove it.

Or install the full [pdftools](https://github.com/marekkowalczyk/pdftools) suite.

## Requirements

- [cpdf](https://www.coherentpdf.com/) (Coherent PDF command-line tools)
- bash

## How it works

For each PDF file:

1. Runs `cpdf -add-text "%Bates"` at the bottom-right corner of each page
2. Writes output to a temp file (`mktemp`) in the same directory as the source
3. Copies file permissions and extended attributes (Finder tags, Spotlight comments) to the temp file
4. Replaces the original atomically (`mv`) if output is non-empty
5. Cleans up the temp file on exit, even if interrupted

## Development

```bash
make hooks   # install the pre-commit hook (runs the test suite before every commit)
make test    # run the bats suite
```

## License

MIT
