# Contributing to mtg

Thanks for your interest in contributing!

## Getting Started

1. Fork the repository
2. Clone your fork:
   ```bash
   git clone https://github.com/YOUR_USERNAME/meeting-buffer.git
   cd meeting-buffer
   ```
3. Build and test:
   ```bash
   make build
   make test
   ```

## Development

### Building

```bash
make build      # Debug build
make release    # Optimized release build
make run        # Build and run
make test       # Run all output modes
make clean      # Clean build artifacts
```

### Project Structure

```
meeting-buffer/
├── Sources/mtg/main.swift   # All code lives here
├── Package.swift            # Swift Package Manager config
├── Makefile                 # Build commands
├── config.json              # Example config
└── .github/workflows/       # CI configuration
```

### Code Style

- Single file for simplicity - keep it that way unless there's a good reason
- Use Swift's standard library where possible
- Keep dependencies at zero
- Comment non-obvious logic

## Submitting Changes

### Pull Requests

1. Create a feature branch from `main`
2. Make your changes
3. Run `make test` to verify everything works
4. Submit a pull request

### Commit Messages

Keep them short and descriptive:

```
Add --today flag for daily summary
Fix timezone handling in date parsing
Update README with tmux integration
```

### What We're Looking For

- Bug fixes
- Performance improvements
- New output formats or flags
- Documentation improvements
- Shell/editor integrations

### What We're NOT Looking For

- Dependencies on external packages
- Cross-platform support (this is intentionally macOS-only)
- Features that require network access
- Significant complexity increases

## Reporting Issues

When reporting bugs, please include:

- macOS version
- Output of `mtg --json`
- Steps to reproduce
- Expected vs actual behavior

## Questions?

Open an issue - happy to help!
