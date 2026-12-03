# Git configuration

`install/git.sh` links this configuration to `~/.gitconfig` and the `hooks/`
directory to `~/.config/git/hooks`. It also links the `scripts/` directory to
`~/.config/git/scripts`.

This configuration has no global name or email. Instead, you save a name and
email for each SSH key. They live in `config/git/identity`. Git ignores that
file, so your names and emails stay out of this repository.

To manage them, run this command in a terminal:

```sh
git config-identity
```

It shows the saved identities and a menu with these actions:

- **Add or change an identity:** Pick an SSH key from `~/.ssh`, or type a key
  file name. Then enter the name and email. Press Enter to keep a saved value.
- **Remove an identity:** Pick a saved key to delete its name and email.
- **Quit**

In each repository, run this command:

```sh
git config-setup
```

It reads the URL of the `origin` remote, or of the first remote if there is no
`origin`. It asks `ssh -G` which key file `~/.ssh/config` selects for the host
in that URL. Then it sets `user.name` and `user.email` in the repository's
config to the values saved for that key. For example, a remote
`git@work.github.com:org/repo.git` uses the key of `Host work.github.com`.

The command stops with an error in these cases:

- The remote uses HTTPS or a local path, so no SSH key applies.
- No key file exists for the host.
- No name and email are saved for the key.

Both aliases run `scripts/identity.sh`.

`hooks/post-checkout` handles the worktree creation check. It runs
`hooks/post-checkout.d/copy-env.sh` for every new worktree.

## Worktree `.env` hook

The `hooks/post-checkout` hook copies `.env` into a newly created worktree.
It uses the all-zero previous commit passed by `git worktree add` to distinguish
worktree creation from a normal branch or file checkout.

The hook follows these steps:

1. Ignore normal checkouts and branch switches.
2. Stop if the new worktree already has an `.env` file or symlink.
3. For a bare repository, first look for `.env` in the bare repository itself.
4. Search the other registered worktrees in order and use the first `.env`
   found. In a non-bare repository, the main worktree is normally first.
5. Copy the selected `.env` into the new worktree.

If no `.env` is found, the hook does nothing. It uses Git's null-delimited
worktree output so paths containing spaces or special characters are handled
correctly.

### Non-bare repository

```text
project/
├── .git/
├── .env                 source
└── source files

project-feature/
└── .env                 copied by the hook
```

### Bare repository

The bare repository is the preferred source:

```text
project.git/
├── HEAD
├── objects/
└── .env                 preferred source

project-feature/
└── .env                 copied by the hook
```

If `project.git/.env` does not exist, the hook uses the first registered
worktree containing `.env`:

```text
project.git/

project-main/
└── .env                 fallback source

project-feature/
└── .env                 copied by the hook
```
