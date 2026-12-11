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
        if (item instanceof WatchUi.ToggleMenuItem) {
            var id = item.getId();
            if (id != null && id.equals("save_to_connect")) {
                var enabled = (item as WatchUi.ToggleMenuItem).isEnabled();
                PullUpStorage.setSaveToConnect(enabled);
                System.println("PullUpSettings: saveToConnect set to " + enabled);
            }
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

        WatchUi.pushView(menu, new PullUpSettingsMenuDelegate(), WatchUi.SLIDE_UP);
    }
}
