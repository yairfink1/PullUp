import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpEditView - post-set confirmation, rep adjustment, and exercise toggle.
// ---------------------------------------------------------------------------
class PullUpEditView extends WatchUi.View {

    private var _repCount     as Number;
    private var _isMultiSet   as Boolean = false;
    private var _setNumber    as Number  = 1;
    private var _exerciseName as String  = "PULL UP";

    function initialize(detectedReps as Number, isMultiSet as Boolean, setNumber as Number, exerciseName as String or Null) {
        View.initialize();
        _repCount     = detectedReps;
        _isMultiSet   = isMultiSet;
        _setNumber    = setNumber;
        _exerciseName = (exerciseName != null) ? exerciseName : "PULL UP";
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Drawn dynamically in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;
        var numFont = PullUpTheme.getHeroFont(h);

        // Background
        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();

        var isPr = (_repCount > PullUpStorage.getPrSet());
        if (isPr) {
            PullUpTheme.drawBezelRing(dc, 1.0f, PullUpTheme.COLOR_MUTED, PullUpTheme.COLOR_PR);
        }

        // 1. Title
        var titleText = _isMultiSet ? ("SET " + _setNumber + " DONE") : "SET DONE";
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, titleText, Graphics.TEXT_JUSTIFY_CENTER);

        // 2. Large editable rep count (true gold only when beating PR)
        var repColor = isPr ? PullUpTheme.COLOR_PR : PullUpTheme.COLOR_PRIMARY;
        dc.setColor(repColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * PullUpTheme.Y_HERO).toNumber(), numFont, _repCount.toString(), Graphics.TEXT_JUSTIFY_CENTER);

        // 3. Interactive Pull-Up / Chin-Up pill chip
        var chipLabel = isChinUp() ? "CHIN-UP" : "PULL-UP";
        PullUpTheme.drawPillChip(
            dc,
            cx,
            (h * 0.64).toNumber(),
            chipLabel,
            PullUpTheme.COLOR_PRIMARY,
            PullUpTheme.COLOR_CHIP_BORDER
        );

        // 4. Optional PR trophy badge
        if (isPr) {
            var prY = (h * 0.75).toNumber();
            PullUpTheme.drawTrophy(dc, cx - 48, prY, 16, PullUpTheme.COLOR_PR);
            dc.setColor(PullUpTheme.COLOR_PR, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx + 12, prY, Graphics.FONT_XTINY, "NEW PR", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // 5. Hide hint in PR state so ring, trophy, and NEW PR have breathing room;
        // cut a black gap in the PR ring so it never collides with the START arc.
        if (isPr) {
            PullUpTheme.drawStartArcOverRing(dc, PullUpTheme.COLOR_LIVE);
        } else {
            dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * PullUpTheme.Y_HINT).toNumber(), Graphics.FONT_XTINY, "±1 · Hold Up: type", Graphics.TEXT_JUSTIFY_CENTER);
            PullUpTheme.drawStartArc(dc, PullUpTheme.COLOR_LIVE);
        }
    }

    public function increment() as Void {
        _repCount++;
    }

    public function decrement() as Void {
        if (_repCount > 0) {
            _repCount--;
        }
    }

    public function toggleExerciseType() as Void {
        if (_exerciseName.equals("CHIN UP")) {
            _exerciseName = "PULL UP";
        } else {
            _exerciseName = "CHIN UP";
        }
    }

    public function getRepCount() as Number {
        return _repCount;
    }

    public function getExerciseName() as String {
        return _exerciseName;
    }

    public function isChinUp() as Boolean {
        return _exerciseName.equals("CHIN UP");
    }
}
