import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// ---------------------------------------------------------------------------
// PullUpApp - application entry point with Widget Glance support.
//
// Annotated with (:glance) so the runtime can initialize the AppBase in
// glance mode without loading full-screen recording delegates.
// ---------------------------------------------------------------------------
(:glance)
class PullUpApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    // Return the initial full-screen view/delegate pair.
    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var view = new PullUpContainerView();
        var delegate = new PullUpContainerDelegate(view);
        return [view, delegate];
    }

    // Return the widget glance view shown in the Garmin glance carousel.
    function getGlanceView() {
        return [ new PullUpGlanceView() ];
    }

    // Refresh UI when settings are changed from Garmin Connect Mobile.
    function onSettingsChanged() as Void {
        PullUpStorage.markSettingsChanged();
        WatchUi.requestUpdate();
    }
}

// ---------------------------------------------------------------------------
// Application factory - required by the CIQ runtime.
// ---------------------------------------------------------------------------
(:glance)
function getApp() as PullUpApp {
    return Application.getApp() as PullUpApp;
}
