"""End of game sequence: last drain clip -> GAME OVER splash -> high score check.

Mode code instead of a counter/timer in YAML on purpose: this mode holds the
game_ending queue, and MPF hands that queue to every mode_game_over_starting
handler (logic blocks add one), which then waits for the game to end -> deadlock.
"""
from mpf.core.mode import Mode

DRAIN_DONE_EVENTS = ("drain_clip_done", "pw_teeth_done")
DRAIN_FALLBACK_MS = 15000     # longest drain clip is 12.5 s
GAME_OVER_MS = 3000           # how long the GAME OVER splash shows before high scores


class GameOver(Mode):

    """Wait for the last drain clip, show GAME OVER, then start the high score mode."""

    __slots__ = ["_shown"]

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._shown = False

    def mode_start(self, **kwargs):
        self._shown = False
        for ev in DRAIN_DONE_EVENTS:
            self.add_mode_event_handler(ev, self._drain_done)
        self.delay.add(DRAIN_FALLBACK_MS, self._show_game_over, "game_over_fallback")

    def _drain_done(self, **kwargs):
        del kwargs
        self._show_game_over()

    def _show_game_over(self):
        if self._shown:
            return
        self._shown = True
        self.delay.remove("game_over_fallback")
        self.machine.events.post("show_game_over")
        self.delay.add(GAME_OVER_MS, self._start_high_score)

    def _start_high_score(self):
        self.machine.events.post("start_high_score")
