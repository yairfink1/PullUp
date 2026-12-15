import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpFinishView - confirmation screen before saving the multi-set workout.
// ---------------------------------------------------------------------------
class PullUpFinishView extends WatchUi.View {

    private var _totalReps     as Number;
    private var _completedSets as Number;
    private var _durationSec   as Number;

    function initialize(totalReps as Number, completedSets as Number, durationSec as Number) {
        View.initialize();
        _totalReps     = totalReps;
        _completedSets = completedSets;
        _durationSec   = durationSec;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;
        var numFont = PullUpTheme.getHeroFont(h);

        // Clear background
        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();

        // 1. Title
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_TITLE).toNumber(), Graphics.FONT_TINY, "WORKOUT DONE?", Graphics.TEXT_JUSTIFY_CENTER);

        // 2. Large Total Reps
        var heroColor = (_totalReps > 0) ? PullUpTheme.COLOR_LIVE : PullUpTheme.COLOR_PRIMARY;
        dc.setColor(heroColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_HERO).toNumber(), numFont, _totalReps.toString(), Graphics.TEXT_JUSTIFY_CENTER);

        // 3. Mini-summary (sets · duration)
        var setsLabel = (_completedSets == 1) ? " set · " : " sets · ";
        var summary = _completedSets.toString() + setsLabel + PullUpTheme.formatTime(_durationSec);
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.58).toNumber(), Graphics.FONT_XTINY, summary, Graphics.TEXT_JUSTIFY_CENTER);

        // 4. Save cue + 2 o'clock START arc + single bottom hint
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.70).toNumber(), Graphics.FONT_XTINY, "Save", Graphics.TEXT_JUSTIFY_CENTER);
        PullUpTheme.drawStartArc(dc, PullUpTheme.COLOR_LIVE);

        dc.setColor(PullUpTheme.COLOR_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.82).toNumber(), Graphics.FONT_XTINY, "DN rest · BACK drop", Graphics.TEXT_JUSTIFY_CENTER);
    }
}
