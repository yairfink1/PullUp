import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpDailyGoalView - configurable daily rep goal picker in Settings.
//
// Lets the user pick a daily pull-up rep target in 5-rep increments
// (0 = OFF to fall back to Day PR / 50 on the Glance progress bar).
// ---------------------------------------------------------------------------
class PullUpDailyGoalView extends WatchUi.View {

    const STEP_REPS     = 5;
    const BIG_STEP_REPS = 25;
    const MAX_REPS      = PullUpStorage.MAX_DAILY_GOAL;

    private var _goalReps as Number = PullUpStorage.DEFAULT_DAILY_GOAL;

    function initialize() {
        View.initialize();
        _goalReps = PullUpStorage.getDailyGoal();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;

        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();

        // 1. Title
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, "DAILY GOAL", Graphics.TEXT_JUSTIFY_CENTER);

        // 2. Hero value ("OFF" or rep count)
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        if (_goalReps <= 0) {
            dc.drawText(cx, (h * 0.34).toNumber(), Graphics.FONT_LARGE, "OFF", Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.drawText(cx, (h * PullUpTheme.Y_HERO).toNumber(), PullUpTheme.getHeroFont(h), _goalReps.toString(), Graphics.TEXT_JUSTIFY_CENTER);
        }

        // 3. Mode caption
        var caption = (_goalReps <= 0) ? "No daily target" : "reps / day";
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_SUB_HERO).toNumber(), Graphics.FONT_XTINY, caption, Graphics.TEXT_JUSTIFY_CENTER);

        // 4. Bottom hint & 2 o'clock START arc
        dc.drawText(cx, (h * PullUpTheme.Y_HINT).toNumber(), Graphics.FONT_XTINY, "±5 · Hold Up: +25", Graphics.TEXT_JUSTIFY_CENTER);
        PullUpTheme.drawStartArc(dc, PullUpTheme.COLOR_LIVE);
    }

    public function increment() as Void {
        _goalReps += STEP_REPS;
        if (_goalReps > MAX_REPS) {
            _goalReps = MAX_REPS;
        }
    }

    public function incrementBig() as Void {
        _goalReps += BIG_STEP_REPS;
        if (_goalReps > MAX_REPS) {
            _goalReps = MAX_REPS;
        }
    }

    public function decrement() as Void {
        _goalReps -= STEP_REPS;
        if (_goalReps < 0) {
            _goalReps = 0;
        }
    }

    public function getGoalReps() as Number {
        return _goalReps;
    }
}

// ---------------------------------------------------------------------------
// PullUpDailyGoalDelegate - handles input on the daily goal picker screen.
// ---------------------------------------------------------------------------
class PullUpDailyGoalDelegate extends WatchUi.BehaviorDelegate {

    private var _view     as PullUpDailyGoalView;
    private var _menuItem as WatchUi.MenuItem?;

    function initialize(view as PullUpDailyGoalView, menuItem as WatchUi.MenuItem?) {
        BehaviorDelegate.initialize();
        _view     = view;
        _menuItem = menuItem;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        var key = keyEvent.getKey();
        if (key == WatchUi.KEY_UP) {
            _view.increment();
            WatchUi.requestUpdate();
            return true;
        } else if (key == WatchUi.KEY_DOWN) {
            _view.decrement();
            WatchUi.requestUpdate();
            return true;
        } else if (key == WatchUi.KEY_MENU) {
            return onMenu();
        } else if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            return onSelect();
        } else if (key == WatchUi.KEY_ESC) {
            return onBack();
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    function onPreviousPage() as Boolean {
        _view.increment();
        WatchUi.requestUpdate();
        return true;
    }

    function onNextPage() as Boolean {
        _view.decrement();
        WatchUi.requestUpdate();
        return true;
    }

    function onMenu() as Boolean {
        _view.incrementBig();
        WatchUi.requestUpdate();
        return true;
    }

    function onSelect() as Boolean {
        var reps = _view.getGoalReps();
        PullUpStorage.setDailyGoal(reps);
        System.println("PullUpDailyGoal: saved goal=" + reps);

        if (_menuItem != null) {
            var label = (reps > 0)
                ? (reps.toString() + " reps")
                : (WatchUi.loadResource(Rez.Strings.SettingDailyGoalOff) as String);
            _menuItem.setSubLabel(label);
        }

        try {
            if (Attention has :vibrate) {
                var vibeData = [new Attention.VibeProfile(50, 120)] as Array<Attention.VibeProfile>;
                Attention.vibrate(vibeData);
            }
        } catch (e) {
            System.println("PullUpDailyGoal: haptic error: " + e.getErrorMessage());
        }

        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
