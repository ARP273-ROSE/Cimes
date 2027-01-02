# Cimes manual

*[Version française](MANUEL.md)*

Cimes is a ski resort simulator: ski on the real terrain, ride the lifts, drive the groomer, alone or with others. This
manual assumes you have never played it.

- [Installing](#installing)
- [Your first run](#your-first-run)
- [Walking and skiing](#walking-and-skiing)
- [Riding the lifts](#riding-the-lifts)
- [Driving the Tignes funicular](#driving-the-tignes-funicular)
- [Driving the groomer](#driving-the-groomer)
- [The map](#the-map)
- [Time, night and weather](#time-night-and-weather)
- [Playing together](#playing-together)
- [Settings and smoothness](#settings-and-smoothness)
- [Troubleshooting](#troubleshooting)

## Installing

### Windows

1. Open the [releases page](https://github.com/ARP273-ROSE/Cimes/releases/latest).
2. Download **`Cimes-Setup.exe`** and run it. No administrator password is needed.
3. If Windows shows “Windows protected your PC”, choose *More info*, then *Run anyway*.

### Linux (x86_64)

1. On the same page, download the `Cimes-…-linux-x86_64.tar.gz` file and unpack it.
2. In the resulting folder, run `./Cimes.sh`. To get Cimes in your applications menu, run `./installer.sh` once.

### Without installing anything

Open <https://cimes.giff.re> in a browser, on a computer or a tablet, and pick a resort. The first load takes one to two
minutes. The picture is simpler than in the application, and the large resorts are heavy for a browser: start with
Praz de Lys – Sommand.

## Your first run

![The launcher: resorts by country and range, and the page of the selected one](captures/lanceur.en.jpg)

1. In the launcher, pick a resort in the list on the left. On the very first run they arrive over the internet: each one
   can be played as soon as it is there. Next time, the last one you picked is already selected.
2. Click **Play**. The game opens full screen; **F11** switches to a window.
3. Optional, for a far better-looking mountain: in the **High-definition scenery** box, click **Download**. This is terrain
   accurate to the metre and an aerial photo, from 0.2 to 2.6 GB depending on the resort. Keep twice that size free on the
   disk. With this scenery a resort takes longer to open: the waiting screen moves on while it loads.

### Finding a resort

- Resorts are sorted by **country**, then by **mountain range**. The *France*, *Switzerland* and *Italy* buttons show only
  part of them; an area that straddles the border appears under both its countries.
- **Search** (Ctrl+F) takes the name of a resort, a village or a range, with or without accents: *avoriaz*, *meije*.
- The **star** next to the name adds a resort to your favourites; the star button above the list shows only those.
- With the keyboard: arrows to pick, **Enter** to play.

To the right of each resort, the list tells how its scenery stands: **HD** badge (installed), down arrow (to download),
percentage (in progress or paused), round arrow (new version).

### Managing high-definition scenery

- **Pause**, then **Resume**: what was received is kept, even if you close Cimes or lose the connection.
- **Discard** deletes a paused download; **Remove** takes away installed scenery. The resort can still be played.
- **Download all**, below the list, fetches them all, one after the other (about 15 GB): you can play, pause or close
  Cimes, and it carries on when you open it again. **Download first** moves a resort to the front.

**Tignes – Val d'Isère** opens with a control desk around the 3D view, so that you can also run the funicular.

The controls are always at hand: the buttons on the right of the screen, and the **AIDE** button, which sums them up by
topic.

![The in-game help panel](captures/aide.jpg)

In the game, buttons are labelled in French; this manual gives those labels in capitals. Movement keys keep their
**place** on the keyboard: W A S D on an English or American keyboard, Z Q S D on a French one.

## Walking and skiing

You start on foot, skis in hand. Outdoors, on snow, **CHAUSSER** (E) puts your skis on.

![Skiing down](captures/ski.jpg)

| Action | Keyboard and mouse | Tablet |
|---|---|---|
| Walk (on foot) | W A S D or arrows | joystick, bottom left |
| Run or walk | you run; hold Shift to walk | COURIR button |
| Turn (on skis) | A / D or left / right | point the joystick where to go |
| Push with your poles | W or up | joystick forwards |
| Brake in a snowplough | S or down | joystick towards you |
| Schuss (faster) | hold Shift | SCHUSS button, or joystick all the way |
| Skis on, skis off | E | CHAUSSER / DÉCHAUSSER |
| Look around | drag with a mouse button held | drag one finger |
| Move the view closer or further | wheel | two fingers |
| First-person view, or from behind | V | CAMÉRA |
| Climb onto a platform or ledge (2.20 m at most) | Space | SE HISSER, when possible |
| Climb a tower ladder, skis off | G | GRIMPER |

After a fall, press **E** to put your skis back on. Inside a station, take them off to walk and use the stairs. An
elevator leaves by itself once you are in.

## Riding the lifts

The rule is the same everywhere: go where you would board in real life, and the game does the rest.

| Lift | Getting on | On the way | Getting off |
|---|---|---|---|
| **Chairlift** | move up to the boarding point; on foot, your skis are put on for you | nothing to do | automatic, at the top |
| **Gondola, 3S** | walk into the cabin at the platform | nothing to do | automatic; step out before the cabin leaves again |
| **Cable car** | walk into the cabin at the platform | you can walk inside | on foot, doors open |
| **Drag lift** | enter the departure lane, wait for the pole | stay on the track | automatic, at the top; **E** to let go earlier |
| **Funicular, train** | walk in, doors open | you can walk inside | on foot, doors open |

![Chairlift with a large bail](captures/telesiege.jpg)

- **Boarded a cabin by mistake?** While it is at the platform with its doors open, **SORTIR** (E) gets you out again.
  Once the doors are closing, it is too late.
- **Getting off at a mid station**: when the **DESCENDRE ICI** (N) button appears, it asks for a stop at the next station.
  Without it, you go through the station and stay on board. Press N again to change your mind.
- **Drag lift emergency stop**: at the top, stop in front of the green sign and press **STOP** (E). The line stops for one
  minute; pressing again extends it.
- **Other views**: on board, **VUE LIGNE** (T) switches between cameras (orbit, tower, station, tracking shot, drone).
- **Lift stopped away from a station**: **CORDE** has you lowered to the ground by rope, when your turn comes. On a drag
  lift, you let go of the pole and ski down.
- **Cable car**: on the way, **PILOTER** (E) gives you the controls; **TOIT** (G) takes you onto the roof.

![Aiguille du Midi cable car](captures/telepherique.jpg)

![Drag lift](captures/teleski.jpg)

The **PUPITRE** button opens the control desk of the lift you are on, or of the nearest one: start, stop, emergency stop,
speed, doors, lights, faults, and the lift's data sheet. In a train or on its platform, it is the train's desk. On board,
**H** controls the headlights, **C** the interior lights and **K** the horn, on vehicles that have them.

In **strong wind**, a lift slows down by itself. At the desk, **TOUT RÉPARER ET REPARTIR** gives it its normal speed
back for ten minutes; then the strong wind takes over again. In a storm the line stops, and stays stopped until the wind
drops.

### Closing the resort, skiing at night

Nothing closes unless you ask. The **CLOSING** button opens a panel:

- **CLOSE THE RESORT** or **CLOSE THIS LIFT**: a CLOSED banner bars the entrance and nobody boards any more. A drag lift runs
  until its last tow is back in. The line empties, puts its vehicles in the garage if the real one
  has a garage, then stops. One cabin or chair stays at the platform at each end. At real speed, allow ten minutes to an
  hour when you are nearby; far from you, it is immediate. If you are on board, the line waits until you have arrived.
- **TURN EVERYTHING ON**, **TURN THIS LIFT ON**: it runs at once, and the vehicles come back out one by one.
- **SEND ONE CABIN OUT** (or one chair): the lift runs for you alone, the others stay in the garage.
- **CLOSE EVERY DAY AT 4.45 PM**: automatic closing, off at first. **−** and **+** change the time. Everything opens again
  in the morning; whatever you turn on in the evening stays on.

The **PUPITRE** of a lift has the same commands, for that lift only. When playing together, the player who created the room
can close; anyone can turn things on. If you come back from far away to a long closed lift, it first finishes being built:
turned on straight away, it runs empty for a moment before the cabins come out.

In railway stations, each platform shows its **track number**.

![Modern gondola](captures/telecabine.jpg)

![Zermatt underground funicular](captures/funiculaire.jpg)

## Driving the Tignes funicular

At the driver's desk, **PILOTER** (E) gives you the controls; so does **F9**, from anywhere. **MODE SKIEUR** (F9) takes you
back on foot. On a computer, the desk around the 3D view has all the controls. In a browser:

| Action | Keyboard | Button |
|---|---|---|
| Ready, then departure; release the emergency stop | Enter | PRÊT / DÉPART |
| Speed setting | W / S or up / down | ± VITESSE |
| Brake | Space or B, held | FREIN |
| Emergency stop | Shift | URGENCE |
| Doors | D | PORTES |
| Reverse, when stopped | I | INVERSER |
| Automatic service | F3 | SERVICE AUTO |
| Headlights, cabin, tunnel | H, C, J | PHARES, ÉCLAIRAGE, TUNNEL |
| Camera | V or O | CAMÉRA |
| Normal game, challenge or faults | M | PARTIE NORMALE |
| Random fault, clear it (in every mode) | F1, F2 | PANNE: two taps, then one |
| Pick a fault, in faults mode | F | PANNE |
| Start again after a serious fault | R | NOUVEAU VOYAGE |
| Pause, resume | P | keyboard only |

Train stopped in the tunnel, on foot: **ÉVACUER** (U), then the service stairs lead to a station or to the emergency exit.

## Driving the groomer

By day, groomers are parked at the bottom of the runs. At night, they are at work. Walk up to within 6 m: **DAMEUSE** (E)
gets you in, and out again.

![Groomer at work, at night](captures/dameuse.jpg)

| Action | Keyboard | Button |
|---|---|---|
| Forwards, backwards, steer | W S A D or arrows | joystick |
| Front blade | L | LAME |
| Rear tiller | F | FRAISE |
| Winch | T | TREUIL |
| Beacon, headlights | G, H | GYROPHARE, PHARES |
| Two levers, one per track | B, then W S for the left and up / down arrows for the right | 2 LEVIERS, then the two sliders |
| View from the cab or from outside | V | CAMÉRA |
| Hook up or put down a snow gun | K | keyboard only |
| Get out | E | DESCENDRE |

- **Grooming**: tiller down, driving forwards. In reverse, the tiller lifts by itself.
- **Steep slopes**: above 33°, the tracks slip. The winch hooks to the nearest anchor uphill and lets you go up to 45°.
- **Snow gun**: stop with the blade less than 3 m from the gun, then press K. Press K again to put it down.
- **Passengers**: if someone is already driving, E seats you next to them; there are two seats. A night groomer on the move
  takes you along too, unless it is working on its winch.
- **Changing drivers without getting out**: the passenger asks for the wheel with **C** (VOLANT). The driver accepts with
  **C** (CÉDER) or refuses with **X** (REFUSER). The groomer stops, then you swap seats. The driver can also hand over the
  wheel without being asked. The driver of a night groomer always lets you have it.

## The map

**CARTE** (M) shows the runs around you, north up. On skis, it is shown by default.

- Wheel, **+** and **−** keys, or the map's buttons: zoom.
- Drag: move the map. Right click or the ◎ button: back to you.
- **Touch a lift: you are taken to its departure.** This is the quickest way to change area.
- **▲** button: **high-mountain routes** (the main ones, all, or none). They are neither groomed nor patrolled: a sign says so
  at the start, another warns above the cliffs.

Around the resort, **lit signs** show the piste map of the area, with a small inset of the whole resort; their lamps
tell which runs and lifts are open.

In some resorts, on skis, the **PAST LIFTS** button lets you choose between a lift of the past and the one that replaced it.
One line per lift: **OLD** on the left, **CURRENT** on the right, in green what is in place now. **CONFIRM AND RELOAD THE
RESORT** applies your choice; **BACK TO THE GAME** changes nothing.

## Time, night and weather

The **HEURE DU JEU** button sets the date, the time, how fast time passes (up to 360 times) and the weather: real (MÉTÉO
RÉELLE), sunny (GRAND BEAU), snowy (JOUR DE NEIGE) or set by hand (RÉGLÉE…). **Page Up** and **Page Down** move one hour forwards or backwards.

- **Real weather**: Open-Meteo forecasts at sixteen points of the resort, corrected in Switzerland with measurements from
  MeteoSwiss stations. It rains, snows or sleets depending on how cold it is.
- **Weather set by hand**: sliders for temperature, wind, gusts, clouds, precipitation, visibility and thunderstorms. In a shared
  session anyone can change it and everyone receives it.

At night, runs are closed, groomers come out, your headlamp turns on and cabins are lit inside. Snow guns blow at night or
in very cold weather.

![Gondola at night](captures/cabine_nuit.jpg)

## Playing together

1. Everyone starts the **same resort**, in the application or in a browser.
2. One player opens **MULTIJOUEUR** and touches **CRÉER UN SALON** (create a room).
3. The others open **MULTIJOUEUR** and touch that room in the list, or type its code.

A room holds eight players. Name and colour are chosen in the same panel. **REJOINDRE** (P) puts you next to another player,
wherever they are: on the run, in their chair, cabin, train or groomer.

## Settings and smoothness

- Picture detail **adapts to your machine by itself**: give it a few moments after loading.
- If the game still stutters: close other programs, try a smaller resort, or remove the resort's HD scenery in the
  launcher.
- **MESURE** (F10) records smoothness for one minute, to help tune the game for your device.
- Change the launcher's **language** and **appearance** (light, dark or same as the system) in the *Settings* menu. In the game, the help follows that language; the buttons are
  in French.
- **Updates** are announced at the top of the launcher; you can also look for them in the *Help* menu. Resorts and scenery already installed are updated by the launcher.
- **No update offered** although a newer version exists (launcher 0.2.33 or older, on some Windows PCs): install the
  latest version once by hand from the download page.

## Troubleshooting

| What happens | What to do |
|---|---|
| Windows blocks the installer | *More info*, then *Run anyway* |
| A resort “does not open” | the file is incomplete or was altered: download it again |
| HD scenery does not install | check your free space: it needs twice its size |
| The game stopped by itself | start the resort again; if it happens again, **Report…** in the launcher's message |
| E does not put your skis on | you can only do that outdoors, on snow; near a groomer or a ladder, E uses those first |
| The drag lift pole never comes | the line may be stopped: check its PUPITRE |
| “Remontée en préparation” (lift being prepared) | the station is still being built: wait a few seconds |
| Lost, or stuck somewhere | open the map and touch a lift |
| No room in the list | rooms from another resort are not shown: pick the same one |
| The web page closes or reloads | the resort is too heavy for the device: use Praz de Lys – Sommand, or the application |

Anything else? In the launcher, *Help* menu, **Report a problem…** The report holds the version, the system, the list of
resorts and your text, no personal file.
