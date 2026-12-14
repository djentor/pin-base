"""Launch button: starts the game, then works as a hold-to-charge launcher.

- No game running: press and release to start a game (no coil fire).
- Game running: hold the launch button to build power; release to fire.
- End of game (GAME OVER, high score initials entry): the button never
  fires the coil; during initials entry it picks letters.

- Power ramps from the coil's default_pulse_ms (min) up to its
  max_pulse_ms (max) over RAMP_S seconds, then stays at max (a full
  power bar always means full power).
- If the button is still held after MAX_HOLD_S seconds, the launcher
  fires automatically at max power.

Tune the power in config.yaml (c_auto_launch: default_pulse_ms and
max_pulse_ms). MPF refuses any pulse above max_pulse_ms, so that value
is also the hard safety cap.

Events posted (for lights/sounds later):
  launcher_charge_started    (only while a game is running)
  launcher_fired       pulse_ms=<int>, held_s=<float>, timed_out=<bool>

Machine variable (for the display's power bar):
  launcher_power       0-100, updated while charging, back to 0 shortly
                       after the launch
"""
from mpf.core.custom_code import CustomCode

COIL = "c_auto_launch"
SWITCH = "s_launch_button"

RAMP_S = 2.0          # seconds from min to max (then stays at max)
MAX_HOLD_S = 6.0      # hold limit: auto-fire at max power when reached
DEBOUNCE_MS = 30      # the button must stay pressed/released this long
COOLDOWN_S = 0.5      # ignore new presses right after a launch
GAME_END_LOCKOUT_S = 1.5   # no game start right after a game ends (e.g. the END pick in initials)

POWER_VAR = "launcher_power"
POWER_UPDATE_MS = 50  # how often the power bar value refreshes while held
POWER_HOLD_MS = 600   # how long the bar shows the fired level before clearing

_TIMEOUT_DELAY = "charge_launcher_timeout"
_POWER_DELAY = "charge_launcher_power"
_CLEAR_DELAY = "charge_launcher_clear"


class ChargeLauncher(CustomCode):

    """Fire the launch coil on release, with power set by hold time."""

    def on_load(self):
        self._press_time = None
        self._start_pressed = False
        self._last_fire_time = -COOLDOWN_S
        self._game_end_time = -GAME_END_LOCKOUT_S
        self.machine.events.add_handler("init_phase_4", self._setup)
        self.machine.events.add_handler("game_ended", self._game_ended)

    def _setup(self, **kwargs):
        del kwargs
        self.coil = self.machine.coils[COIL]
        self.min_ms = self.coil.get_and_verify_pulse_ms(None)  # resolved default_pulse_ms
        self.max_ms = self.coil.config["max_pulse_ms"]
        if not self.max_ms or self.max_ms < self.min_ms:
            raise AssertionError(
                "{} needs max_pulse_ms >= default_pulse_ms for the charge "
                "launcher".format(COIL))

        switches = self.machine.switch_controller
        switches.add_switch_handler(SWITCH, self._pressed, state=1, ms=DEBOUNCE_MS)
        switches.add_switch_handler(SWITCH, self._released, state=0, ms=DEBOUNCE_MS)
        self._set_power(0)
        self.info_log("Charge launcher ready: %s-%s ms, %ss ramp, %ss max hold",
                      self.min_ms, self.max_ms, RAMP_S, MAX_HOLD_S)

    def _now(self):
        return self.machine.clock.get_time()

    def _game_running(self):
        return self.machine.game is not None

    def _entering_initials(self):
        """True during the end-of-game sequence (GAME OVER, high score initials entry)."""
        return any(name in self.machine.modes and self.machine.modes[name].active
                   for name in ("game_over", "high_score"))

    def _pressed(self, **kwargs):
        del kwargs
        if not self._game_running():
            # A press that began as the game ended (e.g. picking END on the
            # initials screen) must not start the next game.
            if self._now() - self._game_end_time < GAME_END_LOCKOUT_S:
                return
            # Attract: this press is a start button. The game starts on release.
            self._start_pressed = True
            return
        if self._entering_initials():
            # High score initials entry: the button picks letters, never fires.
            return
        if self._press_time is not None:
            return
        if self._now() - self._last_fire_time < COOLDOWN_S:
            return
        self._press_time = self._now()
        self.delay.remove(_CLEAR_DELAY)
        self.delay.add(int(MAX_HOLD_S * 1000), self._timed_out, _TIMEOUT_DELAY)
        self._update_power()
        self.machine.events.post("launcher_charge_started")

    def _game_ended(self, **kwargs):
        del kwargs
        self._game_end_time = self._now()
        self._start_pressed = False

    def _released(self, **kwargs):
        del kwargs
        if self._start_pressed:
            self._start_pressed = False
            if not self._game_running():
                self._request_game_start()
            return
        if self._press_time is None:
            return
        held = self._now() - self._press_time
        self._fire(self.pulse_for(held), held, timed_out=False)

    def _request_game_start(self):
        """Same approval path as a start button in attract mode."""
        self._last_fire_time = self._now()   # cooldown so the next press doesn't fire instantly
        self.info_log("Launch button: requesting game start")
        self.machine.events.post_boolean("request_to_start_game",
                                         callback=self._start_result)

    def _start_result(self, ev_result=True, **kwargs):
        del kwargs
        if ev_result is False:
            self.info_log("Game start was denied")
            return
        self.machine.events.post("game_start", buttons=[], hold_time=0)

    def _timed_out(self):
        if self._press_time is None:
            return
        self._fire(self.max_ms, MAX_HOLD_S, timed_out=True)

    def pulse_for(self, held_s):
        """Pulse length for a given hold time: ramps min -> max over RAMP_S, then holds max.

        Each step of 1 ms gets an equal share of the ramp, and max is reached at RAMP_S
        (rounding used to leave max only in the last few hundred ms).
        """
        span = self.max_ms - self.min_ms
        phase = min(1.0, max(0.0, held_s / RAMP_S))
        return self.min_ms + min(span, int(phase * span))

    def power_percent(self, pulse_ms):
        """Map a pulse length to 0-100 for the power bar (min power = 0)."""
        span = self.max_ms - self.min_ms
        if span <= 0:
            return 100
        return int(round(100 * (pulse_ms - self.min_ms) / span))

    def _set_power(self, percent):
        self.machine.variables.set_machine_var(POWER_VAR, percent)

    def _update_power(self):
        if self._press_time is None:
            return
        held = self._now() - self._press_time
        self._set_power(self.power_percent(self.pulse_for(held)))
        self.delay.add(POWER_UPDATE_MS, self._update_power, _POWER_DELAY)

    def _fire(self, pulse_ms, held_s, timed_out):
        self.delay.remove(_TIMEOUT_DELAY)
        self.delay.remove(_POWER_DELAY)
        self._press_time = None
        self._last_fire_time = self._now()
        pulse_ms = max(self.min_ms, min(self.max_ms, pulse_ms))
        self._set_power(self.power_percent(pulse_ms))
        self.delay.add(POWER_HOLD_MS, self._set_power, _CLEAR_DELAY, percent=0)
        self.coil.pulse(pulse_ms)
        self.info_log("Launch: %s ms after %.2fs hold%s", pulse_ms, held_s,
                      " (hold limit)" if timed_out else "")
        self.machine.events.post("launcher_fired", pulse_ms=pulse_ms,
                                 held_s=round(held_s, 2), timed_out=timed_out)
