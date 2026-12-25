# Chico

**English** · [Türkçe](README.tr.md)

A desktop pet for Windows: a small character that walks along the top of your taskbar, sits down, naps, and now and then has something to say.

![The characters](media/characters.png)

## What it does

- **Lives on the taskbar.** It walks, sits, sleeps, now and then leaps onto your open windows (this can be switched off in the settings), can be picked up with the mouse and dropped, and gets out of the way when an application goes full screen.
- **53 characters** in five categories (animals, professions, fantasy, objects, adventurers). Search by name, category or a trait; more can be downloaded from inside the application.
- **Talks.** Every character ships with 200 lines of its own, for mornings, late nights, weekends and long working stretches. It can call you by your name and you can rename the character.
- **Reminds.** Optional nudges to drink water and take a break.
- **Rests when you do.** After a minute without keyboard or mouse it pauses, and carries on when you are back.
- **Updates itself** from this repository's releases; the check can be turned off.
- **Light.** One native executable, no runtime to install, about 40 MB of memory.

<img src="media/settings.png" alt="The settings window" width="380">

The interface is in Turkish and English; it follows Windows at first and can be switched in the settings. Every character has 200 ready-made lines in each language.

## Install

Download `ChicoSetup-x.y.z.exe` from [Releases](https://github.com/kodamelesi/chico/releases) and run it. It installs for the current user only and needs no administrator rights. The installer carries eight characters to keep it small; the rest are one click away under **More characters** in the settings. The installer is not code-signed, so Windows SmartScreen may ask for confirmation the first time.

Requires 64-bit Windows 10 or 11.

## Fresh lines from Claude (optional)

With your own Anthropic API key, the character orders new lines in the background and says those first. This is off by default, and the shipped lines work without it.

- The key is stored encrypted for your Windows account (DPAPI), never in plain text.
- Your name is not sent: lines carry a placeholder that is filled in on your computer.
- At most five requests a day are made for lines.

With a key stored, the panel that opens when you click the character also has a **Chat** button. What you write is sent to Claude together with the character's name and personality. Chico does not add your name and does not write the chat to disk. Each message is one request, charged to your API account; there is no daily limit.

## Privacy

Chico makes network requests only for these: a daily update check against GitHub, the character catalog when you open it, and the Claude API if you use it for lines or chat. It collects nothing.

## Build

You need Delphi 13 (RAD Studio 37) with the Win64 compiler on the `PATH`.

```powershell
.\build.ps1
```

The executable is written to `bin\Chico.exe`. `Chico.dproj` opens the project in the IDE. To build the installer, compile `installer\Chico.iss` with [Inno Setup 6](https://jrsoftware.org/isinfo.php).

When publishing a release, tag it `vX.Y.Z` and change the version in both `installer\Chico.iss` and `src\Chico.App.Updater.pas`.

## Add a character

A character is a folder with a sprite sheet (`sheet.png`) and a description (`pet.ini`). Drop one into `assets\characters` and it is picked up while the application runs. The format, the download catalog and the line packs are described in [assets/characters/README.md](assets/characters/README.md) (in Turkish).

To share yours with everybody, follow [CONTRIBUTING.md](CONTRIBUTING.md); it has a template and a script that checks your work.

## License

[MIT](LICENSE)
