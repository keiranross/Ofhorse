<p align="center">
  <img src=".github/ofhorse-title.svg" alt="Ofhorse" width="100%">
</p>

<p align="center">
  <b>Can you ride horses in GTA VI? Ofhorse you can.</b>
</p>

<p align="center">
  <a href="https://github.com/keiranross/Ofhorse/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/keiranross/Ofhorse?style=flat-square&color=2b3240&label=release"></a>
  <img alt="GTA VI 1.0.2.1" src="https://img.shields.io/badge/GTA%20VI-1.0.2.1-E81B2C?style=flat-square">
  <img alt="Built for VISE" src="https://img.shields.io/badge/built%20for-VISE-2160F0?style=flat-square">
  <img alt="Horsepower: 1" src="https://img.shields.io/badge/horsepower-1-C8772E?style=flat-square">
  <img alt="Horses harmed: 0" src="https://img.shields.io/badge/horses%20harmed-0-2b3240?style=flat-square">
  <img alt="License: GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-2b3240?style=flat-square">
</p>

<p align="center">
  <img src=".github/ofhorse-ride.gif" alt="Riding a horse down a Vice City street in GTA VI" width="100%">
</p>

---

GTA VI has horses. It has saddles. It has a whole state full of swamps,
beaches and back roads that are crying out to be ridden through at a gallop.

It does not have horse riding.

**Ofhorse** fixes that. Whistle for a horse, climb into the saddle, and ride
it anywhere the game lets a horse go: walk, trot and gallop, steered with the
same keys or stick you walk with. The horse is the game's own, with its own
legs, its own gallop and its own saddle. Jason, on the other hand, had never
been on a horse in his life, so we had to teach him.

## What you get

- **A horse on call.** Press H (D-pad left) and one is brought to you. If
  yours has wandered off, it comes back.
- **Getting on and off, properly.** Jason walks up to the horse's left side,
  puts a foot in the stirrup and swings up into the saddle. Getting off is the
  same thing backwards. No teleporting onto its back like a cursed carousel.
- **Real tack.** The game's own saddle and blanket, a bridle fitted to the
  horse's head (in seven sizes, because horses come in sizes), and reins that
  run from the bit to Jason's hands and move with them.
- **A rider who moves.** Standing still he breathes and looks around. At a
  walk his hips sway with the horse, at a trot he sits it out, and at a gallop
  he leans forward over the neck like he means it.
- **Steering that feels like riding.** Push where you want to go (forward is
  where the camera looks) and the horse goes there. Hold sprint to gallop.
  Let go and it stops.
- **A bit of bounce.** The camera moves with the horse's stride, so you feel
  every hoof.

## Install

You need GTA VI **1.0.2.1** on PC and
[VISE](https://github.com/letilav0/VISE) **v0.9.0** or newer, with its
`vise-vfs` plugin (it comes with VISE and loads the horse's tack and
Jason's riding animations).

1. Install VISE into your game folder by following its README.
2. Download the latest `Ofhorse-*.zip` from the
   [latest release](https://github.com/keiranross/Ofhorse/releases/latest)
   and unzip it into your game folder. It holds `scripts/horseride.luau` and
   the tack and animations in `mods/stream/addon/`.
3. Start the game. The tack and the animations load when the game starts, so
   if it was already running, restart it.

To take it out again, delete `scripts/horseride.luau` and the `horseride*`
files in `mods/stream/addon/`. The horses will understand.

## Riding

| | Keyboard | Controller |
|---|---|---|
| Call a horse | H | D-pad left |
| Get on / get off | F | Triangle / Y |
| Walk and steer | WASD | Left stick |
| Gallop | Hold Shift | Hold Cross / A |
| Sit like you're on something else | P | D-pad right |

These are the game's own controls (enter, sprint and so on), so any controller
the game takes works.

**P** swaps your riding pose for one of the game's other seats: the quad bike,
or the back of a motorbike. Nobody asked for this. It's there anyway. Press it
until you're back on a horse.

## Questions nobody asked

**Is it a real horse?**
It's the game's own horse, with the game's own walk, trot and gallop. You are
the fake part.

**Where did the get-on animation come from?**
The game has no animation for getting on a horse, because nobody in Leonida
rides one. It does have one for getting on a quad bike. That one has been
stretched, bent and argued with until it fits a horse. The horse hasn't
noticed.

**Why don't Jason's bounces always match the hooves?**
The horse moves with its own animation system, which doesn't tell anyone
where it is in its stride. Jason rides each gait at the right rhythm, just
not always on the same beat. Think of it as his first lesson.

**Can I take it on the highway?**
You can. Whether you should is between you and the traffic.

**Does it eat?**
No. It runs on vibes.

## In `vise.log`

Lines start with `horseride: `: the horse being called, getting on and off,
the tack going on, and which riding pose you're in.

## Credits

The horse head in the logo is
[horse-head](https://game-icons.net/1x1/delapouite/horse-head.html) by
Delapouite from [game-icons.net](https://game-icons.net), under
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).

## License

Ofhorse is free software under the [GNU General Public License v3.0](LICENSE).
