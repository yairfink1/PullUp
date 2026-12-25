import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpSupportView - displays a crisp, bezel-safe scannable QR code linking
// to https://buymeacoffee.com/yair.garmin for users who open Support Dev from
// Settings. Encoded as a QR Version 3-M (29x29) 32-bit row bitmask so it
// renders with pixel-exact sharpness on every watch resolution (240..466 px)
// and zero bitmap scaling artifacts.
// ---------------------------------------------------------------------------
class PullUpSupportView extends WatchUi.View {

    private const QR_SIZE as Number = 29;

    // QR Version 3, Error Correction M (15%) for "https://buymeacoffee.com/yair.garmin".
    // Bit (QR_SIZE - 1 - col) is 1 for dark modules, 0 for light modules.
    private const QR_ROWS as Array<Number> = [
        0x1FCB5E7F,
        0x104D3541,
        0x17492A5D,
        0x174C865D,
        0x17467C5D,
        0x10513741,
        0x1FD5557F,
        0x0009BF00,
        0x12DD76A0,
        0x072590C9,
        0x03EBDABE,
        0x0E9CB636,
        0x0B4479CB,
        0x0EB6C780,
        0x1D6EDD5F,
        0x06970F3A,
        0x065D9BA2,
        0x0AAFD0E9,
        0x13534573,
        0x01AE7F03,
        0x177E11F4,
        0x00165317,
        0x1FC81552,
        0x1051551E,
        0x174619F3,
        0x175E0D5E,
        0x1742161D,
        0x104C1B72,
        0x1FD2ADDA
    ];

    private var _titleText as String;
    private var _captionText as String;

    function initialize() {
        View.initialize();
        _titleText = WatchUi.loadResource(Rez.Strings.TitleSupport) as String;
        _captionText = WatchUi.loadResource(Rez.Strings.LabelSupportCaption) as String;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var minDim = (w < h) ? w : h;

        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();

        // 1. Title above the QR card (scaled cleanly for smaller MIP screens).
        var titleFont = (h >= 300) ? Graphics.FONT_SMALL : Graphics.FONT_XTINY;
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.08f).toNumber(), titleFont, _titleText, Graphics.TEXT_JUSTIFY_CENTER);

        // 2. Crisp white quiet-zone card + dark QR modules (3-module quiet zone).
        var cell = ((minDim * 0.48f).toNumber()) / QR_SIZE;
        if (cell < 2) {
            cell = 2;
        }
        var qrPx = QR_SIZE * cell;
        var quietPad = cell * 3;
        var cardSize = qrPx + (quietPad * 2);
        var cardX = cx - (cardSize / 2);
        var cardY = cy - (cardSize / 2);
        var cornerR = (quietPad * 2) / 3;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cardX, cardY, cardSize, cardSize, cornerR);

        // Draw dark QR modules using horizontal run coalescing to minimize draw calls.
        var qx = cardX + quietPad;
        var qy = cardY + quietPad;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        for (var r = 0; r < QR_SIZE; r++) {
            var bits = QR_ROWS[r];
            var ry = qy + (r * cell);
            var c = 0;
            while (c < QR_SIZE) {
                if (((bits >> (QR_SIZE - 1 - c)) & 1) != 0) {
                    var startCol = c;
                    c++;
                    while (c < QR_SIZE && (((bits >> (QR_SIZE - 1 - c)) & 1) != 0)) {
                        c++;
                    }
                    dc.fillRectangle(qx + (startCol * cell), ry, (c - startCol) * cell, cell);
                } else {
                    c++;
                }
            }
        }

        // 3. Friendly caption below the card, kept inside the bezel-safe zone.
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.81f).toNumber(), Graphics.FONT_XTINY, _captionText, Graphics.TEXT_JUSTIFY_CENTER);
    }
}

// ---------------------------------------------------------------------------
// PullUpSupportDelegate - lets the user close the QR view with BACK, START,
// or a screen tap.
// ---------------------------------------------------------------------------
class PullUpSupportDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }

    function onSelect() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
