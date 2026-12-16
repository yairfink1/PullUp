import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpCelebrationView - celebratory screen shown when a new PR is set.
//
// Displays a large gold trophy, PR category, gold hero count, and delta vs.
// the previous record. Automatically pops itself after 3.5 seconds, or
// immediately when any physical key or screen tap is received via
// PullUpCelebrationDelegate.
// ---------------------------------------------------------------------------
class PullUpCelebrationView extends WatchUi.View {

    private var _prTitle       as String;
    private var _prValue       as Number;
    private var _prSub         as String;
    private var _dismissTimer  as Timer.Timer?;
    private var _dismissed     as Boolean = false;

    function initialize(prTitle as String, prValue as Number, prSub as String) {
        View.initialize();
        _prTitle = prTitle;
        _prValue = prValue;
        _prSub   = prSub;
    }

    function onLayout(dc as Graphics.Dc) as Void {
        // Layout calculated proportionally in onUpdate for multi-screen compatibility.
    }

    function onShow() as Void {
        _dismissed = false;

        // Celebratory haptic pulse.
        if (Attention has :vibrate) {
            var vibeData = [
                new Attention.VibeProfile(60, 150),
                new Attention.VibeProfile(0, 100),
                new Attention.VibeProfile(100, 250),
                new Attention.VibeProfile(0, 100),
                new Attention.VibeProfile(100, 350)
            ];
            Attention.vibrate(vibeData);
        }

        // Auto-dismiss after 3.5 seconds.
        if (_dismissTimer == null) {
            _dismissTimer = new Timer.Timer();
        }
        _dismissTimer.start(method(:onAutoDismiss), 3500, false);
    }

    function onHide() as Void {
        if (_dismissTimer != null) {
            _dismissTimer.stop();
            _dismissTimer = null;
        }
        _dismissed = true;
    }

    public function onAutoDismiss() as Void {
        if (!_dismissed) {
            _dismissed = true;
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;

        // Background + full gold PR bezel ring
        dc.setColor(PullUpTheme.COLOR_BG, PullUpTheme.COLOR_BG);
        dc.clear();
        PullUpTheme.drawBezelRing(dc, 1.0f, PullUpTheme.COLOR_MUTED, PullUpTheme.COLOR_PR);

        // 1. Vector Trophy
        PullUpTheme.drawTrophy(dc, cx, (h * 0.13).toNumber(), 44, PullUpTheme.COLOR_PR);

        // 2. PR Category ("BEST SET!", "BEST DAY!", "BEST WEEK!")
        dc.setColor(PullUpTheme.COLOR_PRIMARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.24).toNumber(), Graphics.FONT_SMALL, _prTitle, Graphics.TEXT_JUSTIFY_CENTER);

        // 3. Highlighted Value (true gold)
        dc.setColor(PullUpTheme.COLOR_PR, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.36).toNumber(), PullUpTheme.getHeroFont(h), _prValue.toString(), Graphics.TEXT_JUSTIFY_CENTER);

        // 4. Unit and delta vs. previous record
        dc.setColor(PullUpTheme.COLOR_SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.72).toNumber(), Graphics.FONT_SMALL, (_prValue == 1) ? "rep" : "reps", Graphics.TEXT_JUSTIFY_CENTER);

        if (_prSub.length() > 0) {
            dc.drawText(cx, (h * 0.83).toNumber(), Graphics.FONT_XTINY, _prSub, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }
}
