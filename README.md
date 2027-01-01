# RaidNotes

Write notes for each raid boss, and for the trash before it. RaidNotes shows the right ones on your screen as you clear the raid.

Works on Era, TBC, Wrath, Cata, Mists and Forever. The journal lists the raids of the client you're playing.

## Usage

1. Click the murloc on your minimap, or type `/raidnotes`, to open the journal.
2. Pick a raid and a boss, then type your notes. They save as you type.
3. While the journal is open, drag the on-screen notes to move them, or drag their corner to resize them.
4. If your raid kills bosses in a different order, change it with the up and down arrows next to the boss's name.

## Boss plans

Above each boss's notes is a plan. Whatever you set there shows on the on-screen notes too.

- **Trinkets:** hover a slot to list the trinkets you wear or have in your bags, and click one. Trinkets made for the boss's creature type come first, and ones made for another type come last. You can also drag a trinket onto a slot. Right-click to clear it. A trinket with a use effect joins your cooldowns.
- **Potion:** click the damage potion or the health potion. The bright one is selected.
- **Bane** (warlocks on Forever): **Auto** plans it from the fight length: as many Dooms as can land at least 7 seconds before the kill, then Agony. For fights that need something else, pick **Doom**, **Agony** or **Skip**, or type your own steps next to **Custom**, such as `agony, 0:30 doom`.
- **When to use cooldowns:** click **Pull**, **On CD**, **%**, **Time**, **Custom** or **Skip** for each group. On CD works out when the group is ready again and lists it at that time. Lit buttons are on, and you can combine them, such as Pull and 20%. Turning one off keeps what you typed.
- **Fight length:** how long you expect the fight to last, such as `2:15`.

The notes show a row for each moment of the fight, with the icons of everything to use then.

### Cooldown groups

Cooldowns of the same length share a group. Click **Edit cooldown groups** to change that for every boss in the profile.

- Drag an icon to another group to combine them, or to **New group** to split it off.
- Drag a spell from your spellbook, or a consumable, onto the box at the bottom to add it. Right-click it to remove it.
- Your on-use trinkets are always listed. They only count on bosses you picked them for.

## Profiles

Click **Profile** at the top of the journal to switch profiles, or to copy, rename or delete the current one. Each profile has its own notes and plans, so you can keep one per spec. Fight lengths and boss order are shared between them.

Click **Export** to copy the current profile as text. Click **Import** to paste in someone else's. An import changes only the bosses and settings it mentions.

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
| `/raidnotes` or `/rn` | Open or close the journal |
| `/raidnotes test` | Simulate a raid |
| `/raidnotes show`, `/raidnotes hide` | Show or hide the notes |
| `/raidnotes minimap` | Show or hide the minimap button |
| `/raidnotes debug` | Print recent events, and new ones as they happen |
