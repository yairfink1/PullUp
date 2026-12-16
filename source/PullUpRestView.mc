import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpRestView - rest timer between sets in Multi-Set Workout mode.
// ---------------------------------------------------------------------------
class PullUpRestView extends WatchUi.View {

    const TARGET_REST_SEC = 120;

    private var _restSeconds  as Number = 0;
    private var _lastSetReps  as Number = 0;
    private var _totalReps    as Number = 0;
    private var _currentSet   as Number = 1;

    function initialize(lastSetReps as Number, totalReps as Number, nextSetNumber as Number) {
        View.initialize();
        _lastSetReps = lastSetReps;
        _totalReps   = totalReps;
        _currentSet  = nextSetNumber;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    public function setRestSeconds(seconds as Number) as Void {
        _restSeconds = seconds;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;

        // Clear background
        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();

        // 1. Circular rest progress ring + 2 o'clock START arc
        var isReady   = (_restSeconds >= TARGET_REST_SEC);
        var progress  = _restSeconds.toFloat() / TARGET_REST_SEC.toFloat();
        var ringColor = isReady ? PullUpTheme.COLOR_LIVE : PullUpTheme.COLOR_REST;
        PullUpTheme.drawBezelRing(dc, progress, PullUpTheme.COLOR_MUTED, ringColor);
        PullUpTheme.drawStartArcOverRing(dc, PullUpTheme.COLOR_LIVE);

        // 2. Header: "REST" -> "READY" at 2:00
        dc.setColor(ringColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, isReady ? "READY" : "REST", Graphics.TEXT_JUSTIFY_CENTER);

        // 3. Rest Timer (M:SS)
        var timerStr = PullUpTheme.formatTime(_restSeconds);
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.27).toNumber(), PullUpTheme.getRestTimerFont(h), timerStr, Graphics.TEXT_JUSTIFY_CENTER);

        // 4. Calm summary line
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.58).toNumber(), Graphics.FONT_XTINY, "Last " + _lastSetReps + " · Total " + _totalReps, Graphics.TEXT_JUSTIFY_CENTER);

        // 5. Next set cue & finish hint
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.69).toNumber(), Graphics.FONT_XTINY, "Next: Set " + _currentSet, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_HINT).toNumber(), Graphics.FONT_XTINY, "Back: finish", Graphics.TEXT_JUSTIFY_CENTER);
    }
}
