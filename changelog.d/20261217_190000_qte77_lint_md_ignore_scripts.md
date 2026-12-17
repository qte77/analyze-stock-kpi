### Security

- The markdownlint job in `lint-md-links.yml` installs `markdownlint-cli` with `--ignore-scripts`, like the
  other npm installs in the workflows and the Makefile.
