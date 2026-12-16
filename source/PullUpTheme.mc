import Toybox.Graphics;
import Toybox.Lang;

// ---------------------------------------------------------------------------
// PullUpTheme - shared semantic color palette, vertical rhythm, and vector
// drawing primitives for both the Glance and full-screen views.
// ---------------------------------------------------------------------------
(:glance)
module PullUpTheme {

    // Semantic AMOLED Color Palette
    const COLOR_BG          = Graphics.COLOR_BLACK;
    const COLOR_LIVE        = 0x00E676; // Live counts, START arc, rest ready
    const COLOR_MULTI       = 0xFF6D00; // Multi-Set mode identity only
    const COLOR_MULTI_DIM1  = 0xB34C00; // Faded Multi-Set dot 2
    const COLOR_MULTI_DIM2  = 0x662B00; // Faded Multi-Set dot 3
    const COLOR_REST        = 0x29B6F6; // Rest header & progress ring
    const COLOR_PR          = 0xFFD54F; // True bright gold - PRs ONLY
    const COLOR_PRIMARY     = Graphics.COLOR_WHITE;
    const COLOR_SECONDARY   = Graphics.COLOR_LT_GRAY;
    const COLOR_MUTED       = 0x555555; // Ring tracks, gridlines, zero-day dashes, chevron
    const COLOR_REC_DOT     = 0xFF3B30; // Active recording indicator dot
    const COLOR_BAR         = 0x8A8A8A; // History bars for past days
    const COLOR_BAR_TODAY   = 0xFFFFFF; // Highlighted today bar in history
    const COLOR_CHIP_BG     = 0x1E1E1E; // Pull/Chin pill fill
    const COLOR_CHIP_BORDER = 0xAAAAAA; // Pull/Chin pill outline

    // Unified Vertical Rhythm Constants (ratios of screen height h)
    const Y_TITLE    = 0.10f;
    const Y_HERO     = 0.23f;
    const Y_SUB_HERO = 0.56f;
    const Y_STAT_1   = 0.66f;
    const Y_STAT_2   = 0.76f;
    const Y_HINT     = 0.85f;

    // Returns the large hero number font appropriate for the screen height.
    function getHeroFont(h as Number) as Graphics.FontType {
        return (h >= 360) ? Graphics.FONT_NUMBER_THAI_HOT : Graphics.FONT_NUMBER_HOT;
    }

    // Returns a slightly smaller number font for MM:SS rest timers so digits clear the bezel.
    function getRestTimerFont(h as Number) as Graphics.FontType {
        return (h >= 360) ? Graphics.FONT_NUMBER_HOT : Graphics.FONT_NUMBER_MEDIUM;
    }

    // Formats seconds without a leading zero on minutes (e.g., "0:04", "1:30", "12:05").
    function formatTime(totalSeconds as Number) as String {
        var m = totalSeconds / 60;
        var s = totalSeconds % 60;
        return m.toString() + ":" + s.format("%02d");
    }

    // Draws a 4px bezel arc at 2 o'clock next to the physical START button.
    function drawStartArc(dc as Graphics.Dc, color as Number) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var minDim = (w < h) ? w : h;
        var r = (minDim / 2) - 5;

        dc.setPenWidth(4);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(w / 2, h / 2, r, Graphics.ARC_COUNTER_CLOCKWISE, 16, 44);
        dc.setPenWidth(1);
    }

    // Cuts a black gap into any bezel ring at 2 o'clock before drawing the START arc
    // so only one ring or arc occupies that radius at a time.
    function drawStartArcOverRing(dc as Graphics.Dc, color as Number) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var minDim = (w < h) ? w : h;
        var r = (minDim / 2) - 6;

        dc.setPenWidth(12);
        dc.setColor(COLOR_BG, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(w / 2, h / 2, r, Graphics.ARC_COUNTER_CLOCKWISE, 10, 50);
        dc.setPenWidth(1);

        drawStartArc(dc, color);
    }

    // Draws a full-circle subtle track and clockwise progress arc from 12 o'clock.
    function drawBezelRing(dc as Graphics.Dc, progress as Float, trackColor as Number, arcColor as Number) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var minDim = (w < h) ? w : h;
        var r = (minDim / 2) - 6;

        dc.setPenWidth(4);
        dc.setColor(trackColor, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);

        if (progress >= 1.0f) {
            dc.setColor(arcColor, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(cx, cy, r);
        } else if (progress > 0.0f) {
            var sweep = (progress * 360.0f).toNumber();
            if (sweep > 0) {
                var endDeg = (90 - sweep + 360) % 360;
                dc.setColor(arcColor, Graphics.COLOR_TRANSPARENT);
                dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, 90, endDeg);
            }
        }
        dc.setPenWidth(1);
    }

    // Draws a subtle 6 o'clock downward chevron indicating more pages below.
    function drawDownChevron(dc as Graphics.Dc, cx as Number, y as Number) as Void {
        dc.setPenWidth(2);
        dc.setColor(COLOR_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(cx - 7, y, cx, y + 4);
        dc.drawLine(cx, y + 4, cx + 7, y);
        dc.setPenWidth(1);
    }

    // Draws a procedural vector trophy cup centered at (cx, cy) with height `size`.
    function drawTrophy(dc as Graphics.Dc, cx as Number, cy as Number, size as Number, color as Number) as Void {
        var halfW = (size * 38) / 100;
        var cupTop = cy - (size / 2);
        var cupH = (size * 52) / 100;
        var cupBottom = cupTop + cupH;
        var stemTop = cupBottom;
        var stemBottom = cy + (size * 30) / 100;
        var baseY = cy + (size / 2) - 2;

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);

        // Cup bowl (tapered polygon)
        var bowl = [
            [cx - halfW, cupTop],
            [cx + halfW, cupTop],
            [cx + (halfW * 65) / 100, cupBottom],
            [cx - (halfW * 65) / 100, cupBottom]
        ] as Array<Graphics.Point2D>;
        dc.fillPolygon(bowl);

        // Side handles
        var handleR = (size * 18) / 100;
        if (handleR < 2) { handleR = 2; }
        var handleY = cupTop + (cupH * 40) / 100;
        dc.setPenWidth(2);
        dc.drawArc(cx - halfW, handleY, handleR, Graphics.ARC_COUNTER_CLOCKWISE, 90, 270);
        dc.drawArc(cx + halfW, handleY, handleR, Graphics.ARC_CLOCKWISE, 90, 270);

        // Stem & base
        dc.drawLine(cx, stemTop, cx, stemBottom);
        var baseHalfW = (size * 32) / 100;
        dc.fillRoundedRectangle(cx - baseHalfW, baseY - 2, baseHalfW * 2, 4, 1);
        dc.setPenWidth(1);
    }

    // Draws a rounded pill badge centered at (cx, cy) for exercise type feedback.
    function drawPillChip(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        label as String,
        textColor as Number,
        borderColor as Number
    ) as Void {
        var dims = dc.getTextDimensions(label, Graphics.FONT_XTINY);
        var pillW = dims[0] + 24;
        var pillH = dims[1] + 8;
        var x = cx - (pillW / 2);
        var y = cy - (pillH / 2);
        var radius = pillH / 2;

        dc.setColor(COLOR_CHIP_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, pillW, pillH, radius);

        dc.setPenWidth(2);
        dc.setColor(borderColor, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(x, y, pillW, pillH, radius);
        dc.setPenWidth(1);

        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Draws a small pulsing red recording indicator dot.
    function drawRecordingDot(dc as Graphics.Dc, x as Number, y as Number, visible as Boolean) as Void {
        if (visible) {
            dc.setColor(COLOR_REC_DOT, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, 4);
        }
    }

    // Draws three fading orange circles suggesting a sequence of sets.
    function drawSetDotsIcon(dc as Graphics.Dc, cx as Number, cy as Number) as Void {
        dc.setColor(COLOR_MULTI, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx - 20, cy, 6);

        dc.setColor(COLOR_MULTI_DIM1, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, 6);

        dc.setColor(COLOR_MULTI_DIM2, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx + 20, cy, 6);
    }
}
