# Contributing

Building requires Swift 6.2 or later, from Xcode or the Command Line Tools.

- Run tests: `sh scripts/test.sh`
- Build `dist/dib.app`: `sh scripts/bundle.sh`
- Redraw the app icon and social preview image: `uv run --script icon/draw.py`

Open pull requests against `main`. They must pass the tests and CodeQL.
