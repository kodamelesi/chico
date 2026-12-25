# Sending in a character

**English** · [Türkçe](CONTRIBUTING.tr.md)

You drew a character for Chico and would like others to have it? Send it as a pull request. Once it is merged it shows up under **More characters** in everybody's settings, without a new release of the application.

You need Windows and Git. You do not need Delphi: nothing here compiles the application.

## What makes a good character

- **It is yours to give.** The repository is under the [MIT license](LICENSE), and so will your character be. Please do not send characters from films, games or brands, or drawings you do not have the rights to.
- **It suits everybody.** Chico sits on office computers too: nothing violent, sexual, hateful or political, in the drawing or in the lines.
- **It reads when small.** A character is about 100 pixels high on screen. Clear shapes and a visible outline work better than fine detail.

## 1. Make the folder

Fork the repository, clone your fork and make a branch. Then make a folder for the character; its name is the character's permanent id, in lower-case English letters, digits, `-` and `_`:

```powershell
mkdir assets\characters\my_character
```

```powershell
copy templates\character\pet.ini assets\characters\my_character\
```

## 2. Draw

Draw 18 pictures on one transparent PNG, 6 columns by 3 rows, and save it in the folder as `sheet1.png`:

| Row | Drawings |
|---|---|
| 1 | idle ×4, sit ×2 |
| 2 | walk ×6 |
| 3 | sleep ×2, drag ×2 (held up by the mouse), fall ×2 |

[`templates/character/sheet1-guide.png`](templates/character/sheet1-guide.png) shows the layout at a good size (1800 × 900). Use it as a layer underneath and hide it before saving.

- The character faces **right**. The application mirrors it to walk left.
- Drawings must not touch one another. They need not sit exactly in the grid; each is lined up for you, standing on the same line.
- Keep every drawing under 310 pixels in width and height.
- The background must really be transparent, not white.

Then turn it into the sprite sheet the application loads, `sheet.png`:

```powershell
powershell -ExecutionPolicy Bypass -File tools\pack-sheets.ps1
```

`sheet1.png` stays on your computer; Git ignores it. If you prefer to make `sheet.png` yourself, with other frame sizes or numbers of frames, the format is described in [assets/characters/README.md](assets/characters/README.md) (in Turkish).

## 3. Describe it

Open `pet.ini` in the folder and replace every `TODO`: the name, category, search words, six lines, three reminders and a sentence or two on the character's personality.

- **Lines** are at most 90 characters, better under 80. No emoji: the bubble cannot draw them.
- **Placeholders** are filled in when a line is shown: `{name}` is the user's name, `{pet}` the character's, `{time}` the time and `{minutes}` the minutes since the last break. The user may not have given a name, so do not start a line with `{name}`.
- **Two languages.** The plain entries are Turkish, those with `.en` English. If you only speak one of them, delete the `TODO` entries of the other and say so in the pull request. A missing `name` is the one thing that is not allowed, so put the English name there as well.
- Notes go on a line of their own, starting with `;`. Behind a value they become part of it.

The large packs of ready-made lines (`lines.json`, `lines.en.json`) are optional.

## 4. Check it

```powershell
powershell -ExecutionPolicy Bypass -File tools\check-character.ps1 my_character
```

An `ERROR` has to be fixed. A `warning` is something to look at; if it is meant that way, leave it.

Then see it move. With Chico installed, copy the two files into a folder of the same name under `%APPDATA%\Chico\characters`. The character appears in the settings after a few seconds:

```powershell
robocopy assets\characters\my_character "$env:APPDATA\Chico\characters\my_character" pet.ini sheet.png
```

Let it walk both ways, sit and sleep, pick it up and drop it, and try it at 200% size.

## 5. Send it

Commit only your character's folder, with `pet.ini` and `sheet.png` (and the line packs, if you made any), and open a pull request. One character per pull request is easiest to look at. A screenshot or short recording helps.

Leave `thumb.png` and `index.json` out: they are made after merging, so that pull requests do not get in each other's way.

## For the maintainer

After merging a character:

1. Run `tools\check-character.ps1 <id>` once more.
2. Fill in a missing language, and make the line packs if wanted (`tools\MakeLinePacks.dpr`; this costs money).
3. Run `tools\make-store-index.ps1`, which writes `thumb.png` and `index.json`. Always do this last: the catalog holds a hash of every file, and the application refuses a file that does not match.
4. Commit and push. The catalog is read from the default branch, so the character is available from then on.
