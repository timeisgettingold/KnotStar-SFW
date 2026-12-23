**A LAUNCHER FOR THE [VODKA](https://vodka.build) BUILD.** VODKA isn't in here. You get it from skuza.

# KnotStar SFW

### *All of the fur, none of the filth.*

The SFW version of KnotStar, a furry launcher for running GTA VI through VODKA.

KnotStar SFW swaps a boring grey launcher for 23 furry cover girls on a Vice City beach, a meter that revs up while the game loads, and 55 clean furry jokes along the bottom. Press **HIT THE ROAD** and go cause some trouble.

SFW here means no nudity and no dirty jokes. It's still a beach, so there are bikinis.

## 🎨 Artists and character owners: say the word and it's gone

> **If you drew something in this launcher, or a character in it is yours, and you want it out, it comes out. No arguing, no questions.**
>
> That goes for anyone who said yes before and changes their mind later. Open an issue on this repo and we delete it from everything we control: the launcher, the downloads, and every repo of ours, this one and old commits included.
>
> **It comes off players' PCs too.** The launcher checks [our GitGud page](https://gitgud.io/BredInViceCity/KnotStar-SFW) for updates when it opens. Once a picture is pulled, the launcher stops showing it the next time it checks in, and a required update deletes it for good. When an update is needed, an **Update now** button shows up on the launcher's **Updates** page.
>
> **What we can't reach:** copies other people already made. That means forks, mirrors, re-uploads, zips people already downloaded, and sites that archive repos, including the big one that archives GTA VI repos. Those are out of our control and we take no responsibility for them, so ask those sites directly. A launcher that never goes online won't hear about it either.

![Chase by LinkoLink](repo-art/m33.jpg)

<sub>Chase by [LinkoLink](https://x.com/LinkoLinkolink/status/2123877744882647392).</sub>

![The launcher](launcher.png)

## 🐾 Who's riding along

A new girl slides onto the Play page every twelve seconds. Chase the fox has a page all to himself, and more art keeps you company in Settings and while the shaders warm up. Every one of them is credited, because the artists deserve it.

![Yumi by YappCat](repo-art/thumbs/m0.jpg) ![Cover art by flawssle](repo-art/thumbs/m1.jpg) ![Aethar by AzrielArt](repo-art/thumbs/m2.jpg) ![Lyliniel by Jeremy Dytto](repo-art/thumbs/m3.jpg) ![Kimiko Five-Tails, from Fortnite by Pelu](repo-art/thumbs/m4.jpg) ![Loona, from Helluva Boss by DamnPai](repo-art/thumbs/m5.jpg) ![Frankie by DragonFu](repo-art/thumbs/m6.jpg) ![Loxie by Marcus Gray](repo-art/thumbs/m7.jpg) ![Diane by Lyorenth](repo-art/thumbs/m9.jpg) ![Val'kia by furgotmyname](repo-art/thumbs/m10.jpg) ![Cover art by darkito420](repo-art/thumbs/m11.jpg) ![Etta by Anarietta](repo-art/thumbs/m12.jpg)

## 🔑 Start it

1. Download it from the **Releases** page and unzip the whole folder somewhere. Don't run it from inside the zip.
2. Get VODKA v0.9.0 from [skuza's site](https://vodka.build): it's `vodka-win64.zip`. Make a folder called `vodka` next to `KnotStarSFW.cmd` and unzip it in there, so the file is at `vodka\vodka.exe`.
3. Open `vodka-launcher.exe` in that folder once. It downloads the Microsoft and AMD or NVIDIA files your graphics card needs. Close it when it's done.

   Already have VODKA set up somewhere else? Skip steps 2 and 3 and pick its folder in **Settings**.
4. Double-click `KnotStarSFW.cmd`.
5. Open **Settings**, pick your **Game folder** (the one with `game_scarlett_master.exe` in it) and save.
6. Open **Shaders** and run **Prepare Shaders** once. It takes about ten minutes.
7. Go back to **Play** and press **HIT THE ROAD**.

No game files come with this. You need your own copy of the game, Windows 10 or 11, and a graphics card that works with DirectX 12.

## 🐶 Good to know

- VODKA doesn't come with this version. If the launcher says there's no `vodka.exe`, check step 2. If VODKA closes right after it starts, do step 3 again.
- VODKA v0.9.0 is the version this was made for and tested with. Newer ones might work, but nobody's checked.
- Preparing shaders opens VODKA's own window next to the loading screen. Leave VODKA's window alone. You can hide the loading screen and it keeps working.
- The loading screen's percentage is a guess. VODKA only shows its real progress in its own window, so the launcher counts finished shader files instead.
- Closing the launcher closes the game too. It asks first.
- Your settings are saved in `knotstar-sfw.json` next to the launcher.
- The art, quotes and start button are encrypted in `assets.pack`, so nobody gets handed the artists' work as loose files. The pack is signed and tied to the launcher's own scripts. If the pack or any script is changed, the launcher won't open, and unzipping it again fixes that. The `vodka` folder isn't part of that, so you can still update or change VODKA.
- When it opens, the launcher downloads our `update.json` from gitgud.io to see if there's an update. No account, no ID, and nothing about you or your PC goes with it. Updates are signed, and the launcher only installs one that carries our signature and matches its fingerprint. Your settings, shaders and mods stay put.
- The last signed update list is also kept in `%LOCALAPPDATA%\KnotStar launchers`, so art an artist pulled stays gone even if you unzip an old download. That's the only thing the launcher keeps outside its own folder and the folders you pick.

## What's different from plain VODKA

VODKA itself isn't changed. The launcher turns on VODKA's RAM floor by default, runs its full shader preparation behind a loading screen, and adds a mod manager. Every change is listed in [VODKA_CHANGES.md](VODKA_CHANGES.md). Same VODKA, just fluffier.

## 🧰 Mods

Open **Mods** and drop a mod in, or press **Add mods**. It tells you where the files go and asks before it copies anything.

- `.dll` and `.asi` mods go in `vodka\mods`, where VODKA loads them.
- Mods made for VISE go in `plugins`, `scripts` or `packages` next to `vodka.exe`. They need [VISE](https://github.com/letilav0/VISE/releases/latest) first. Get the zip with `windows-x64` in its name and drop it in whole, like any other mod.
- ViceHook mods need `ViceHook.dll`. Drop its zip in the same way.
- **On** and **Off** switch a mod without deleting it. **Remove** sends it to the Recycle Bin.
- **Turn all mods off** starts the game clean, which helps when you want to know if a mod is what's crashing it.
- Close the game before you change anything.
- `.7z` and `.rar` files have to be unpacked first. Then drop the folder in.
- Installers (`.exe`, `.bat`) are never run or copied. Run those yourself and pick the `vodka` folder.
- Mods that replace the game's own `.rpf` files aren't supported. The launcher leaves your game files alone.

Mods are programs that run on your PC, and nobody checks them for you. Only add ones you trust.

## Want the dirty ones?

There are two adult versions. They're the same launcher with much dirtier jokes.

- [KnotStar](https://gitgud.io/BredInViceCity/KnotStar): the same girls with much dirtier jokes. 18+ only.
- [BulgeStar](https://gitgud.io/BredInViceCity/BulgeStar): furry guys, just as dirty. 18+ only.

## Why this is legal

The short version: this is a launcher we wrote ourselves, plus fan art. It contains none of Rockstar's or Take-Two's game files or code. The only nods to them are a parody name and logo.

**No game in here.** This repo and its downloads have no game files, game code, game assets, saves, shader caches or encryption keys. The launcher doesn't download, unpack, decrypt or patch the game, and it never writes to the game's folder. You point it at your own copy.

**The launcher is our own code.** KnotStar SFW is a PowerShell script written from scratch. It starts VODKA with VODKA's own command-line options and settings, the ones VODKA's README documents. It doesn't contain or change any of Rockstar's code.

**VODKA is a separate, open-source program.** [VODKA](https://vodka.build) is skuza's Xbox Series compatibility layer, released under the GNU GPL v3. None of it is in this repo or its downloads. You get it from skuza's site yourself. Everything the launcher does around it is listed in [VODKA_CHANGES.md](VODKA_CHANGES.md). Emulators and compatibility layers are legal in the US: courts have held that reverse engineering a console so its games run on other hardware is fair use (*Sony Computer Entertainment v. Connectix*, 9th Cir. 2000), and that add-ons which change how you play a game you own don't infringe it (*Lewis Galoob Toys v. Nintendo of America*, 9th Cir. 1992).

**The name and logo are a parody.** KnotStar SFW and its logo make fun of Rockstar's name and logo. They're obviously a joke: nobody is going to mistake a furry fan launcher with a rope knot for a logo for an official Rockstar product. This project isn't made by, endorsed by or connected to Rockstar Games or Take-Two Interactive. Grand Theft Auto, GTA and Rockstar Games are their trademarks, named here only to say what the launcher works with.

**It's free.** Nothing here is sold. There are no ads and nothing to pay for or donate to.

**The art is fan art, credited and removable.** Every picture is credited to its artist and character owner, with links, on the launcher's **Credits** page and in [CREDITS.md](CREDITS.md). Anything an artist or owner wants gone gets deleted from everything we control, and the launcher's update check takes it off players' PCs. Copies other people made are out of our hands (see the top of this page).

**Mods are your call.** The Mods page only copies files you pick into VODKA's folder. No mods come with the launcher.

**Something in here yours?** Open an issue on this repo and it gets dealt with fast. That's quicker for everyone than a takedown notice.

*This is our reading of the law, not legal advice.*

## Credits

Everyone is on the **Credits** page in the launcher and in [CREDITS.md](CREDITS.md).

## License

MIT for the launcher's own code. The pictures, the logo, the start button art and VODKA have their own owners and licenses. See [LICENSE](LICENSE).

---

<sub>Also by BredInViceCity: [KnotStar SFW with VODKA included](https://gitgud.io/BredInViceCity/KnotStar-SFW) · [KnotStar](https://gitgud.io/BredInViceCity/KnotStar) (the dirty version, 18+) · [BulgeStar](https://gitgud.io/BredInViceCity/BulgeStar) (furry guys, 18+)</sub>
