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
        var dailyGoal = PullUpStorage.getDailyGoal();

        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();

        var titleFont  = (Graphics has :FONT_GLANCE) ? Graphics.FONT_GLANCE : Graphics.FONT_TINY;
        var metricFont = (Graphics has :FONT_XTINY)  ? Graphics.FONT_XTINY  : titleFont;

        // 1. App Title
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, (h * 0.05).toNumber(), titleFont, "Pull-Ups", Graphics.TEXT_JUSTIFY_LEFT);

        // 2. Line 1: Today's reps (with daily goal ratio when configured)
        var goalMet = (dailyGoal > 0 && todayReps >= dailyGoal);
        var todayColor;
        var todayText;
        if (dailyGoal > 0) {
            todayColor = goalMet ? PullUpTheme.COLOR_LIVE : ((todayReps > 0) ? PullUpTheme.COLOR_PRIMARY : PullUpTheme.COLOR_SECONDARY);
            todayText = todayReps.toString() + " / " + dailyGoal.toString() + " today";
        } else {
            todayColor = (todayReps > 0) ? PullUpTheme.COLOR_LIVE : PullUpTheme.COLOR_SECONDARY;
            todayText = todayReps.toString() + ((todayReps == 1) ? " rep today" : " reps today");
        }
        dc.setColor(todayColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, (h * 0.34).toNumber(), metricFont, todayText, Graphics.TEXT_JUSTIFY_LEFT);

        // 3. Sleek progress bar scaled to Daily Goal (or PR Day fallback with floor 50 when Off)
        var target = dailyGoal;
        if (target <= 0) {
            target = PullUpStorage.getPrDay();
            if (target < 50) {
                target = 50;
            }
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
            var fillColor = (dailyGoal > 0 && !goalMet) ? PullUpTheme.COLOR_PRIMARY : PullUpTheme.COLOR_LIVE;
            dc.setColor(fillColor, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(0, barY, fillW, barH, 2);
        }

        // 4. Line 2: Rolling 7-day reps (matches History page)
        var weekColor = (weekReps > 0) ? PullUpTheme.COLOR_SECONDARY : PullUpTheme.COLOR_MUTED;
        dc.setColor(weekColor, Graphics.COLOR_TRANSPARENT);
        var weekText = weekReps.toString() + ((weekReps == 1) ? " rep · 7 days" : " reps · 7 days");
        dc.drawText(0, (h * 0.70).toNumber(), metricFont, weekText, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
