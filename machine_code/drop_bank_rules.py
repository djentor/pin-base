"""When the 3-bank drop targets (dt_bank) reset.

- During SS Georgie: targets stay down, even all three. They come back up when SS Georgie
  ends (reset_events in config.yaml: new ball, pw_teeth_done, sewer_shot_made).
  All three down starts the sewer hurry-up (modes/ss_georgie).
- Any other time:
  - all three down: reset COMPLETE_RESET_S later (full bank, scored by modes/base);
  - a single dropped target: reset straight away, after a short SWEEP_WINDOW_S grace.
    If all three go down within that window (one shot swept the bank), it counts as a
    full bank instead.
"""
from mpf.core.custom_code import CustomCode

BANK = "dt_bank"
HOLD_MODE = "ss_georgie"     # while this mode runs, dropped targets stay down
SWEEP_WINDOW_S = 0.5         # all three down within this = one sweeping hit
COMPLETE_RESET_S = 1.0       # full bank: reset this long after the last target drops
_QUICK = "drop_bank_quick_reset"
_COMPLETE = "drop_bank_complete_reset"


class DropBankRules(CustomCode):

    """Reset rules for the 3-bank drop targets."""

    def on_load(self):
        self.machine.events.add_handler("init_phase_4", self._setup)

    def _setup(self, **kwargs):
        del kwargs
        self.bank = self.machine.drop_target_banks[BANK]
        for target in self.bank.drop_targets:
            self.machine.events.add_handler("drop_target_{}_down".format(target.name), self._target_down)
        self.machine.events.add_handler("drop_target_bank_{}_down".format(BANK), self._bank_down)

    def _holding(self):
        return HOLD_MODE in self.machine.modes and self.machine.modes[HOLD_MODE].active

    def _target_down(self, **kwargs):
        del kwargs
        if self._holding():
            return
        # Wait out the sweep window once (from the first target down), then decide.
        if not self.delay.check(_QUICK):
            self.delay.add(int(SWEEP_WINDOW_S * 1000), self._quick_check, _QUICK)

    def _quick_check(self):
        if self._holding() or self.bank.complete or self.bank.down == 0:
            return      # full bank: _bank_down handles it
        self.info_log("Quick reset: %s of %s targets down", self.bank.down, len(self.bank.drop_targets))
        self.bank.reset()

    def _bank_down(self, **kwargs):
        del kwargs
        if self._holding():
            self.info_log("All targets down during %s: holding them down", HOLD_MODE)
            return
        self.delay.add(int(COMPLETE_RESET_S * 1000), self._complete_reset, _COMPLETE)

    def _complete_reset(self):
        if self._holding() or not self.bank.complete:
            return
        self.bank.reset()
