import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpSettingsMenu - native Menu2 settings view.
// ---------------------------------------------------------------------------
class PullUpSettingsMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (item instanceof WatchUi.ToggleMenuItem) {
            if (id != null && id.equals("save_to_connect")) {
                var enabled = (item as WatchUi.ToggleMenuItem).isEnabled();
                PullUpStorage.setSaveToConnect(enabled);
                System.println("PullUpSettings: saveToConnect set to " + enabled);
            }
        } else if (id != null && id.equals("rest_target")) {
            var restTargetView = new PullUpRestTargetView();
            var restTargetDelegate = new PullUpRestTargetDelegate(restTargetView, item);
            WatchUi.pushView(restTargetView, restTargetDelegate, WatchUi.SLIDE_UP);
        } else if (id != null && id.equals("daily_goal")) {
            var goalView = new PullUpDailyGoalView();
            var goalDelegate = new PullUpDailyGoalDelegate(goalView, item);
            WatchUi.pushView(goalView, goalDelegate, WatchUi.SLIDE_UP);
        } else if (id != null && id.equals("manual_add")) {
            var manualView = new PullUpManualAddView();
            var manualDelegate = new PullUpManualAddDelegate(manualView);
            WatchUi.pushView(manualView, manualDelegate, WatchUi.SLIDE_UP);
        } else if (id != null && id.equals("support_dev")) {
            var supportView = new PullUpSupportView();
            var supportDelegate = new PullUpSupportDelegate();
            WatchUi.pushView(supportView, supportDelegate, WatchUi.SLIDE_UP);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

module PullUpSettingsHelper {
    function pushSettingsMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => WatchUi.loadResource(Rez.Strings.SettingsTitle) as String });

        menu.addItem(new WatchUi.ToggleMenuItem(
            WatchUi.loadResource(Rez.Strings.SettingSaveToConnectTitle) as String,
            {
                :enabled  => WatchUi.loadResource(Rez.Strings.SettingSaveToConnectOn) as String,
                :disabled => WatchUi.loadResource(Rez.Strings.SettingSaveToConnectOff) as String
            },
            "save_to_connect",
            PullUpStorage.getSaveToConnect(),
            {}
        ));

        var restTargetSec = PullUpStorage.getRestTargetSec();
        var restSub = (restTargetSec > 0)
            ? PullUpTheme.formatTime(restTargetSec)
            : (WatchUi.loadResource(Rez.Strings.SettingRestTargetOff) as String);
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingRestTargetTitle) as String,
            restSub,
            "rest_target",
            {}
        ));

        var dailyGoal = PullUpStorage.getDailyGoal();
        var goalSub = (dailyGoal > 0)
            ? (dailyGoal.toString() + " reps")
            : (WatchUi.loadResource(Rez.Strings.SettingDailyGoalOff) as String);
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingDailyGoalTitle) as String,
            goalSub,
            "daily_goal",
            {}
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingManualAddTitle) as String,
            WatchUi.loadResource(Rez.Strings.SettingManualAddSub) as String,
            "manual_add",
            {}
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.SettingSupportTitle) as String,
            WatchUi.loadResource(Rez.Strings.SettingSupportSub) as String,
            "support_dev",
            {}
        ));

        WatchUi.pushView(menu, new PullUpSettingsMenuDelegate(), WatchUi.SLIDE_UP);
    }
}
