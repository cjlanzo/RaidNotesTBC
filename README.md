# RaidNotes

Write notes for each raid boss, and for the trash before it. RaidNotes shows the right ones on your screen as you clear the raid.

Works on Era, TBC, Wrath, Cata, Mists and Forever. The journal lists the raids of the client you're playing.

## Usage

1. Click the murloc on your minimap, or type `/raidnotes`, to open the journal.
2. Pick a raid and a boss, then type your notes. They save as you type.
3. While the journal is open, drag the on-screen notes to move them, or drag their corner to resize them.
4. If your raid kills bosses in a different order, change it with the up and down arrows next to the boss's name.

## When notes change

- **You zone in:** the first living boss.
- **You target a boss:** that boss. Forever hides targets from addons, so this doesn't work there.
- **You pull a boss:** that boss.
- **You kill a boss:** the next living boss.
- **You click the arrows on the notes:** the previous or next boss.

A wipe leaves the notes where they are.

## Test mode

Type `/raidnotes test`, or click **Test mode** in the journal, to try your notes from anywhere. Zone in, target, pull, wipe and kill with the buttons, and the notes react as they would in the raid. The log shows each event and what the addon did with it. Pulling a real boss ends test mode.

## Commands

| Command | What it does |
| --- | --- |
| `/raidnotes` | Open or close the journal |
| `/raidnotes test` | Simulate a raid |
| `/raidnotes show`, `/raidnotes hide` | Show or hide the notes |
| `/raidnotes minimap` | Show or hide the minimap button |
| `/raidnotes debug` | Print recent events, and new ones as they happen |
