# Vola-Tile

A tile game for two to four players. Take turns claiming hexagons on a 10 x 10 board. Five or more of your tiles in a
line (along a row or either diagonal) score a point each, then burn: nobody can take them for 5 moves. Once they
cool they're scorched for 7 more, and a line that scores through a scorched tile is worth 5 more for each. The most
points when the clock runs out (or the board fills) wins.

This is the Godot 4.6 version, built on the [Thicket SDK](https://github.com/RhemaGames/thicket_sdk)
(`addons/thicket_sdk`, a submodule). The older Qt version (Android, with its own "cafe sync" server) is in
[`legacy-qt/`](legacy-qt/) for reference.

## Playing

- **Play here.** Each player presses A on their own controller (or Enter on the keyboard) to take one of four seats,
  and plays their turns with it; a mouse click plays for whoever's turn it is.
- **Play online.** Each machine seats its own players (one to four), who all log in, and joins the same lobby name.
  It's a P2P match: the lobby's host machine keeps the board and the clock, and starts the game when everyone's in.

## Logging in with a PIN

Each seat can play as a guest, or log in so the scores and achievements are the player's own. The first time, a
player logs in with their username and password (the login is remembered on this machine) and can then press **Lock
with a PIN**. After that, their name is in the seat's list: pick it and type the PIN on the on-screen pad (a
controller works it, the screen shows dots). Too many wrong PINs and the account needs its password again here.

## Thicket features

| Feature | Where |
|---|---|
| Four local players, each with their own account | `components/player_seat.gd` (seat 1 is `Service`, the others `Service.add_player()`) |
| PIN logins: remembered accounts, `set_pin`, `login_with_pin` | `components/player_seat.gd`, `components/pin_pad.gd`, `components/saved_account.gd` |
| Network multiplayer: a P2P lobby, the host keeps the game | `main.gd` (`lobby_join` with mode `p2p`, `match_ready`), `game/net.gd` (RPCs) |
| Shared config: the game's length | `tools/make_config.gd` (`minutes`), `main.gd` (`apply_settings`) |
| High scores, here and online | `main.gd` (`submit_score` per seat, `request_scores`) |
| Achievements | `main.gd` (`ACHIEVEMENTS`) |

**Achievements** (declare them on the Dashboard with these keys): `first_win`, `long_line` (7 or more tiles in one
move), `hot_spot` (score on a scorched tile), `full_table` (a four-player game), `online_win`.

`tools/make_config.gd` writes the game's identity, shared option and store text into `thicket_config.dat`:

    godot --headless --path . -s tools/make_config.gd

## Tests

    GODOT=/path/to/godot tests/run.sh       # headless checks: the board, the host's rules, seats and PINs, the scene
    GODOT=/path/to/godot tests/net_test.sh  # a four-player game over ENet: three machines, one with two players
    GODOT=/path/to/godot tests/screens.sh   # the screens as PNGs

## Credits

Vague Entertainment. Fonts: Minotaur.
