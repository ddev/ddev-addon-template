## ddev-fresh: OK
Running add-on update checker in: /path/to/ddev-fresh

All checks passed, no actions needed.

The checker can't catch everything, such as wrong indentation or template changes that no check covers yet. If you haven't compared the add-on with the template yet, give your AI coding tool this prompt:

  Clone https://github.com/ddev/ddev-addon-template into a temp directory. Compare the files in
  /path/to/ddev-fresh that come from the template with their versions in the clone. Compare README.md with
  README_ADDON.md, and only the structure of install.yaml. Fix the differences that aren't
  add-on specific and keep the ones that are. Work on a new branch, commit, and ask me before
  pushing. Ask me before changing anything you're not sure is add-on specific.
