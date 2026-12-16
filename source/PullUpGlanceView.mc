import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpGlanceView - displays today's and weekly repetitions in the glance list.
//
// Annotated with (:glance) for strict memory efficiency.
// ---------------------------------------------------------------------------
(:glance)
class PullUpGlanceView extends WatchUi.GlanceView {

    function initialize() {
        GlanceView.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Dynamic layout drawn in onUpdate.
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var todayReps = PullUpStorage.getTodayReps();
        var weekReps  = PullUpStorage.getRolling7DayTotal();

        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();

        var titleFont  = (Graphics has :FONT_GLANCE) ? Graphics.FONT_GLANCE : Graphics.FONT_TINY;
        var metricFont = (Graphics has :FONT_XTINY)  ? Graphics.FONT_XTINY  : titleFont;

        // 1. App Title
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, (h * 0.05).toNumber(), titleFont, "Pull-Ups", Graphics.TEXT_JUSTIFY_LEFT);

        // 2. Line 1: Today's reps
        var todayColor = (todayReps > 0) ? PullUpTheme.COLOR_LIVE : PullUpTheme.COLOR_SECONDARY;
        dc.setColor(todayColor, Graphics.COLOR_TRANSPARENT);
        var todayText = todayReps.toString() + ((todayReps == 1) ? " rep today" : " reps today");
        dc.drawText(0, (h * 0.34).toNumber(), metricFont, todayText, Graphics.TEXT_JUSTIFY_LEFT);

        // 3. Sleek progress bar scaled to PR Day (fallback 50)
        var target = PullUpStorage.getPrDay();
        if (target < 50) {
            target = 50;
        }
        var barW = (w * 0.85).toNumber();
        var barH = 4;
        var barY = (h * 0.58).toNumber();
        dc.setColor(PullUpTheme.COLOR_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(0, barY, barW, barH, 2);

        if (todayReps > 0) {
            var fillW = (todayReps * barW) / target;
            if (fillW > barW) { fillW = barW; }
            if (fillW < 4) { fillW = 4; }
            dc.setColor(PullUpTheme.COLOR_LIVE, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(0, barY, fillW, barH, 2);
        }

        // 4. Line 2: Rolling 7-day reps (matches History page)
        var weekColor = (weekReps > 0) ? PullUpTheme.COLOR_SECONDARY : PullUpTheme.COLOR_MUTED;
        dc.setColor(weekColor, Graphics.COLOR_TRANSPARENT);
        var weekText = weekReps.toString() + ((weekReps == 1) ? " rep · 7 days" : " reps · 7 days");
        dc.drawText(0, (h * 0.70).toNumber(), metricFont, weekText, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
