import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpContainerView - Single viewport container hosting all 3 app pages.
//
// Page 0: Quick Set           (y = 0)
// Page 1: Multi-Set Workout   (y = screenHeight)
// Page 2: 7-Day History       (y = 2 * screenHeight)
//
// Maintains continuous vertical scroll offset _scrollY for real-time
// interactive touch dragging, partial scroll rendering, and smooth snapping.
// ---------------------------------------------------------------------------
class PullUpContainerView extends WatchUi.View {

    // Current and target vertical scroll offset (pixels)
    private var _scrollY       as Number = 0;
    private var _targetScrollY as Number = 0;

    // Quick Set (Page 0) state
    private var _quickIsRecording as Boolean = false;
    private var _quickReps        as Number  = 0;
    private var _quickTimeText    as String  = "0:00";
    private var _quickStatusText  as String  = "Pull-Ups";
    private var _quickPulse       as Boolean = true;

    // Multi-Set (Page 1) state
    private var _multiIsRecording as Boolean = false;
    private var _multiSetNum      as Number  = 1;
    private var _multiSetReps     as Number  = 0;
    private var _multiTotalReps   as Number  = 0;
    private var _multiTimeText    as String  = "0:00";
    private var _multiSampleText  as String  = "";
    private var _multiPulse       as Boolean = true;

    // Page indicator auto-hide timer
    private var _lastInteractionTime as Number = 0;
    private var _indicatorTimer      as Timer.Timer?;

    // Cached stats so onUpdate never hits Storage during 60fps scroll animations
    private var _cachedToday    as Number = 0;
    private var _cachedPrSet    as Number = 0;
    private var _cachedPrDay    as Number = 0;
    private var _cachedLastSets    as Number = 0;
    private var _cachedLastReps    as Number = 0;
    private var _cachedDailyGoal   as Number = PullUpStorage.DEFAULT_DAILY_GOAL;
    private var _cachedSettingsVer as Number = -1;
    private var _cachedDays        as Array<Dictionary<Symbol, Object>> = [];

    function initialize() {
        View.initialize();
        _lastInteractionTime = System.getTimer();
        refreshCachedStats();
    }

    // Re-reads persisted stats. Call whenever storage changes (not per frame).
    public function refreshCachedStats() as Void {
        _cachedToday       = PullUpStorage.getTodayReps();
        _cachedPrSet       = PullUpStorage.getPrSet();
        _cachedPrDay       = PullUpStorage.getPrDay();
        _cachedLastSets    = PullUpStorage.getLastWorkoutSets();
        _cachedLastReps    = PullUpStorage.getLastWorkoutReps();
        _cachedDailyGoal   = PullUpStorage.getDailyGoal();
        _cachedSettingsVer = PullUpStorage.getSettingsVersion();
        _cachedDays        = PullUpStorage.getRolling7Days();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Dynamic procedural rendering in onUpdate
    }

    function onShow() as Void {
        refreshCachedStats();
        resetIndicatorTimer();
        WatchUi.requestUpdate();
    }

    function onHide() as Void {
        if (_indicatorTimer != null) {
            _indicatorTimer.stop();
            _indicatorTimer = null;
        }
    }

    // Cheap per-frame update: only refreshes the timestamp, never recreates the timer.
    public function markInteraction() as Void {
        _lastInteractionTime = System.getTimer();
    }

    public function resetIndicatorTimer() as Void {
        _lastInteractionTime = System.getTimer();
        if (_indicatorTimer == null) {
            _indicatorTimer = new Timer.Timer();
        }
        _indicatorTimer.stop();
        _indicatorTimer.start(method(:onIndicatorTimeout), PageIndicator.TIMEOUT_MS, false);
    }

    public function onIndicatorTimeout() as Void {
        WatchUi.requestUpdate();
    }

    // Scroll offset manipulation
    public function getScrollY() as Number {
        return _scrollY;
    }

    public function setScrollY(newY as Number) as Void {
        _scrollY = newY;
    }

    public function getTargetScrollY() as Number {
        return _targetScrollY;
    }

    public function setTargetScrollY(target as Number) as Void {
        _targetScrollY = target;
    }

    public function getActivePageIndex() as Number {
        var h = System.getDeviceSettings().screenHeight;
        if (h <= 0) { h = 390; }
        var page = (_scrollY + (h / 2)) / h;
        if (page < 0) { page = 0; }
        if (page > 2) { page = 2; }
        return page;
    }

    // --- State setters for Quick Set ---
    public function setQuickRecording(recording as Boolean) as Void {
        _quickIsRecording = recording;
    }
    public function setQuickRepCount(reps as Number) as Void {
        _quickReps = reps;
    }
    public function setQuickElapsedTime(timeStr as String) as Void {
        _quickTimeText = timeStr;
    }
    public function setQuickStatus(text as String) as Void {
        _quickStatusText = text;
    }
    public function setQuickPulse(pulse as Boolean) as Void {
        _quickPulse = pulse;
    }

    // --- State setters for Multi-Set ---
    public function setMultiRecording(recording as Boolean) as Void {
        _multiIsRecording = recording;
    }
    public function setMultiSetNum(setNum as Number) as Void {
        _multiSetNum = setNum;
    }
    public function setMultiSetReps(reps as Number) as Void {
        _multiSetReps = reps;
    }
    public function setMultiTotalReps(total as Number) as Void {
        _multiTotalReps = total;
    }
    public function setMultiElapsedTime(timeStr as String) as Void {
        _multiTimeText = timeStr;
    }
    public function setMultiSampleText(text as String) as Void {
        _multiSampleText = text;
    }
    public function setMultiPulse(pulse as Boolean) as Void {
        _multiPulse = pulse;
    }

    public function isRecordingAny() as Boolean {
        return _quickIsRecording || _multiIsRecording;
    }

    // --- Main Drawing Pipeline ---
    function onUpdate(dc as Graphics.Dc) as Void {
        if (_cachedSettingsVer != PullUpStorage.getSettingsVersion()) {
            refreshCachedStats();
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        // Clear background (AMOLED black)
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Calculate page vertical positions relative to _scrollY
        var y0 = -_scrollY;         // Page 0: Quick Set
        var y1 = y0 + h;            // Page 1: Multi-Set
        var y2 = y0 + (2 * h);      // Page 2: 7-Day History

        // Render visible pages (only if intersecting screen [0, h])
        if (y0 + h > 0 && y0 < h) {
            renderQuickSet(dc, cx, y0);
        }
        if (y1 + h > 0 && y1 < h) {
            renderMultiSet(dc, cx, y1);
        }
        if (y2 + h > 0 && y2 < h) {
            renderHistory(dc, cx, y2);
        }

        // Overlay stationary 3-dot page indicator at 9 o'clock
        if (PageIndicator.isVisible(_lastInteractionTime)) {
            PageIndicator.draw(dc, getActivePageIndex(), 3);
        }
    }

    // --- Page 0: Quick Set ---
    private function renderQuickSet(dc as Graphics.Dc, cx as Number, yOff as Number) as Void {
        var h = dc.getHeight();
        var numFont = PullUpTheme.getHeroFont(h);

        if (_quickIsRecording) {
            var titleY = yOff + (h * PullUpTheme.Y_TITLE).toNumber();
            var titleText = "QUICK SET";
            var dims = dc.getTextDimensions(titleText, Graphics.FONT_SMALL);
            PullUpTheme.drawRecordingDot(dc, cx - (dims[0] / 2) - 10, titleY + (dims[1] / 2), _quickPulse);
            dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, titleY, Graphics.FONT_SMALL, titleText, Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(PullUpTheme.COLOR_LIVE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_HERO).toNumber(), numFont, _quickReps.toString(), Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * 0.62).toNumber(), Graphics.FONT_MEDIUM, _quickTimeText, Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_STAT_2).toNumber(), Graphics.FONT_XTINY, _quickStatusText, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, "QUICK SET", Graphics.TEXT_JUSTIFY_CENTER);

            var today = _cachedToday;
            var prSet = _cachedPrSet;
            dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_HERO).toNumber(), numFont, today.toString(), Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_SUB_HERO).toNumber(), Graphics.FONT_XTINY, "today", Graphics.TEXT_JUSTIFY_CENTER);

            if (prSet > 0) {
                dc.setColor(PullUpTheme.COLOR_PR, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, yOff + (h * PullUpTheme.Y_STAT_1).toNumber(), Graphics.FONT_XTINY, "PR Set " + prSet, Graphics.TEXT_JUSTIFY_CENTER);
            }

            if (yOff == 0) {
                PullUpTheme.drawStartArc(dc, PullUpTheme.COLOR_LIVE);
            }
            PullUpTheme.drawDownChevron(dc, cx, yOff + (h * 0.90).toNumber());
        }
    }

    // --- Page 1: Multi-Set Workout ---
    private function renderMultiSet(dc as Graphics.Dc, cx as Number, yOff as Number) as Void {
        var h = dc.getHeight();
        var numFont = PullUpTheme.getHeroFont(h);

        if (_multiIsRecording) {
            var titleY = yOff + (h * PullUpTheme.Y_TITLE).toNumber();
            var titleText = "SET " + _multiSetNum;
            var dims = dc.getTextDimensions(titleText, Graphics.FONT_SMALL);
            PullUpTheme.drawRecordingDot(dc, cx - (dims[0] / 2) - 10, titleY + (dims[1] / 2), _multiPulse);
            dc.setColor(PullUpTheme.COLOR_MULTI, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, titleY, Graphics.FONT_SMALL, titleText, Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(PullUpTheme.COLOR_LIVE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_HERO).toNumber(), numFont, _multiSetReps.toString(), Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * 0.62).toNumber(), Graphics.FONT_MEDIUM, _multiTimeText, Graphics.TEXT_JUSTIFY_CENTER);

            var subText = (_multiSampleText.length() > 0) ? _multiSampleText : ("Total " + _multiTotalReps);
            dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_STAT_2).toNumber(), Graphics.FONT_XTINY, subText, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            dc.setColor(PullUpTheme.COLOR_MULTI, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, "MULTI-SET", Graphics.TEXT_JUSTIFY_CENTER);

            PullUpTheme.drawSetDotsIcon(dc, cx, yOff + (h * 0.33).toNumber());

            if (_cachedLastReps > 0) {
                dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, yOff + (h * 0.41).toNumber(), Graphics.FONT_XTINY, "Last workout", Graphics.TEXT_JUSTIFY_CENTER);

                var setsLabel = (_cachedLastSets == 1) ? " set · " : " sets · ";
                var lastText = _cachedLastSets.toString() + setsLabel + _cachedLastReps.toString();
                dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, yOff + (h * 0.47).toNumber(), Graphics.FONT_MEDIUM, lastText, Graphics.TEXT_JUSTIFY_CENTER);
            } else {
                dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, yOff + (h * 0.45).toNumber(), Graphics.FONT_MEDIUM, "Set " + _multiSetNum, Graphics.TEXT_JUSTIFY_CENTER);
            }

            dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * PullUpTheme.Y_STAT_1).toNumber(), Graphics.FONT_XTINY, _cachedToday + " today", Graphics.TEXT_JUSTIFY_CENTER);

            if (yOff == 0) {
                PullUpTheme.drawStartArc(dc, PullUpTheme.COLOR_LIVE);
            }
            PullUpTheme.drawDownChevron(dc, cx, yOff + (h * 0.90).toNumber());
        }
    }

    // --- Page 2: 7-Day History (Native Steps Style) ---
    private function renderHistory(dc as Graphics.Dc, cx as Number, yOff as Number) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var daysData  = _cachedDays;
        var weekTotal = 0;
        var maxReps   = 0;
        var numDays   = daysData.size();

        for (var i = 0; i < numDays; i++) {
            var r = daysData[i][:reps] as Number;
            weekTotal += r;
            if (r > maxReps) {
                maxReps = r;
            }
        }

        var avgReps = (numDays > 0) ? ((weekTotal + 3) / numDays) : 0;
        var prDay = _cachedPrDay;
        var prSet = _cachedPrSet;

        // Title & 7-Day Summary (aligned to shared Y_TITLE rhythm)
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, yOff + (h * PullUpTheme.Y_TITLE).toNumber(), Graphics.FONT_SMALL, "7 DAYS", Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, yOff + (h * 0.21).toNumber(), Graphics.FONT_XTINY, weekTotal + " reps · " + avgReps + "/day", Graphics.TEXT_JUSTIFY_CENTER);

        // Scale & Grid Lines (round up to clean multiples, including daily goal)
        var goal = _cachedDailyGoal;
        var ceilVal = (goal > maxReps) ? goal : maxReps;
        var scaleMax = ((ceilVal + 9) / 10) * 10;
        if (scaleMax < 50) {
            scaleMax = 50;
        }
        if ((scaleMax % 20) != 0 && scaleMax > 50) {
            scaleMax += 10;
        }

        var chartTop    = yOff + (h * 0.30).toNumber();
        var chartBottom = yOff + (h * 0.66).toNumber();
        var chartHeight = chartBottom - chartTop;

        var chartWidth = (w * 0.54).toNumber();
        var chartLeft  = cx - (chartWidth / 2);
        var chartRight = chartLeft + chartWidth;

        // Top guideline (100% scale)
        dc.setColor(PullUpTheme.COLOR_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(chartLeft, chartTop, chartRight, chartTop);
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(chartRight + 4, chartTop - 7, Graphics.FONT_XTINY, scaleMax.toString(), Graphics.TEXT_JUSTIFY_LEFT);

        // Mid guideline (50% scale)
        var yMid   = chartTop + (chartHeight / 2);
        var midVal = scaleMax / 2;
        dc.setColor(PullUpTheme.COLOR_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(chartLeft, yMid, chartRight, yMid);
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(chartRight + 4, yMid - 7, Graphics.FONT_XTINY, midVal.toString(), Graphics.TEXT_JUSTIFY_LEFT);

        // Daily goal dashed green guideline
        if (goal > 0) {
            var yGoal = chartBottom - ((goal * chartHeight) / scaleMax);
            if (yGoal < chartTop) { yGoal = chartTop; }
            if (yGoal > chartBottom) { yGoal = chartBottom; }
            dc.setColor(PullUpTheme.COLOR_LIVE, Graphics.COLOR_TRANSPARENT);
            for (var gx = chartLeft; gx < chartRight; gx += 8) {
                var gx2 = (gx + 4 < chartRight) ? (gx + 4) : chartRight;
                dc.drawLine(gx, yGoal, gx2, yGoal);
            }
        }

        // 7 Bars
        var barWidth      = (w >= 360) ? 11 : 8;
        var totalBarWidth = numDays * barWidth;
        var spacing       = (chartWidth - totalBarWidth) / (numDays - 1);

        for (var i = 0; i < numDays; i++) {
            var dayObj  = daysData[i];
            var reps    = dayObj[:reps] as Number;
            var letter  = dayObj[:dayLetter] as String;
            var barX    = chartLeft + i * (barWidth + spacing);
            var isToday = (i == (numDays - 1));

            if (reps == 0) {
                var dashH = 2;
                var dashY = chartBottom - dashH;
                dc.setColor(PullUpTheme.COLOR_MUTED, Graphics.COLOR_TRANSPARENT);
                dc.fillRectangle(barX, dashY, barWidth, dashH);
            } else {
                var barH = (reps * chartHeight) / scaleMax;
                if (barH < 3) { barH = 3; }
                if (barH > chartHeight) { barH = chartHeight; }
                var barY = chartBottom - barH;

                if (prDay > 0 && reps == prDay) {
                    dc.setColor(PullUpTheme.COLOR_PR, Graphics.COLOR_TRANSPARENT);
                } else if (goal > 0 && reps >= goal) {
                    dc.setColor(PullUpTheme.COLOR_LIVE, Graphics.COLOR_TRANSPARENT);
                } else if (isToday) {
                    dc.setColor(PullUpTheme.COLOR_BAR_TODAY, Graphics.COLOR_TRANSPARENT);
                } else {
                    dc.setColor(PullUpTheme.COLOR_BAR, Graphics.COLOR_TRANSPARENT);
                }

                dc.fillRoundedRectangle(barX, barY, barWidth, barH, 2);
            }

            dc.setColor(isToday ? PullUpTheme.COLOR_PRIMARY : PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(barX + (barWidth / 2), chartBottom + 4, Graphics.FONT_XTINY, letter, Graphics.TEXT_JUSTIFY_CENTER);
        }

        // Solid X-Axis Baseline
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(chartLeft - 4, chartBottom, chartRight + 4, chartBottom);

        // All-time PR summary
        if (prSet > 0 || prDay > 0) {
            dc.setColor(PullUpTheme.COLOR_PR, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, yOff + (h * 0.80).toNumber(), Graphics.FONT_XTINY, "PR Set " + prSet + " · Day " + prDay, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}
