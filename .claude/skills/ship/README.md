# ship

Opens the PR for a finished change and waits for its CI. The agent reads [SKILL.md](SKILL.md); this page is for people.

```mermaid
flowchart TD
    start([Finished change]) --> rebase[Commit, rebase onto develop]
    rebase --> conflict{Did resolving a conflict<br/>change behaviour?}
    conflict -- yes --> back([Stop: review and test again])
    conflict -- no --> checks[Run lint and tests]
    checks --> notice{Would players<br/>notice the change?}
    notice -- yes --> changelog[Add a line to CHANGELOG.md]
    notice -- no --> open
    changelog --> open[Push, open the PR<br/>ready for review]
    open --> ci{Test workflow<br/>passes?}
    ci -- "no, because of this change" --> fix[Fix and push]
    fix --> ci
    ci -- yes --> done([Owner checks it in game and merges])
```

## Good to know

- **In-game checks are yours.** The tests run against a fake client, so the PR lists what still needs a look in the real game.
- **The changelog line** follows the [changelog](../changelog/SKILL.md) skill.
- **It doesn't release anything.** Releases still happen when you push a tag.

## Where it fits

`ship` is one step of `/ship-it`, which comes from [night-owl](https://github.com/cjlanzo/night-owl): `/harden` reviews the change and tries to break it, `ship` opens the PR, then `/ship-it` posts the test results on it.
