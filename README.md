# shell-splash

Just a fun quick project that prints a random ASCII art splash when you open a new terminal.

It comes with 10 art pieces pre-loaded in `art/` so it works right out of the box. 
You can add or remove any art in art folder and project will automatically pick up!

## Setup

Add this to your `~/.zshrc` or `~/.bashrc`:

```bash
source /path/to/shell-splash/engine.sh
```

Reload your shell (`source ~/.zshrc` or `source ~/.bashrc`) and you're good to go.

## How it works

- Runs only in interactive Bash or Zsh sessions
- Skips printing if your terminal is narrower than 75 columns
- Picks a random `.txt` file from `art/` — drop your own `.txt` files in there anytime to add more
