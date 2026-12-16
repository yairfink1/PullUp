import Toybox.Attention;
import Toybox.FitContributor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;
import Toybox.ActivityRecording;
import Toybox.Activity;
import Toybox.SensorLogging;

// ---------------------------------------------------------------------------
// PullUpContainerDelegate - handles input, dragging, snap animation, and workouts.
// ---------------------------------------------------------------------------
class PullUpContainerDelegate extends PullUpMultiSetController {

    private var _view as PullUpContainerView;

    // Drag tracking
    private var _isDragging as Boolean = false;
    private var _lastTouchY as Number  = 0;
    private var _screenH    as Number  = 390;

    // Smooth snap animation timer
    private var _animTimer as Timer.Timer?;

    // --- Page 0 (Quick Set) Workout Engine ---
    private var _quickDetector       as PullUpDetector;
    private var _quickIsRecording    as Boolean = false;
    private var _quickIsFinalizing   as Boolean = false;
    private var _quickFinalizeTimer  as Timer.Timer?;
    private var _quickUiTimer        as Timer.Timer?;
    private var _quickSeconds        as Number = 0;
    private var _quickSampleRate     as Number = 100;
    private var _quickHapticPending  as Boolean = false;
    private var _quickSession        as ActivityRecording.Session?;
    private var _quickSensorLogger   as SensorLogging.SensorLogger?;
    private var _quickTotalRepsField as FitContributor.Field?;
    private var _quickLapRepsField   as FitContributor.Field?;
    private var _quickPullRepsField  as FitContributor.Field?;
    private var _quickChinRepsField  as FitContributor.Field?;
    private var _quickLapExField     as FitContributor.Field?;

    // --- Page 1 (Multi-Set) Workout Engine ---
    private var _multiDetector       as PullUpDetector;
    private var _multiCurrentSet      as Number = 1;
    private var _multiCompletedSets   as Number = 0;
    private var _multiWorkoutStartMs  as Number = 0;
    private var _multiTotalReps       as Number = 0;
    private var _multiPullReps       as Number = 0;
    private var _multiChinReps       as Number = 0;
    private var _multiIsRecording    as Boolean = false;
    private var _multiIsFinalizing   as Boolean = false;
    private var _multiFinalizeTimer  as Timer.Timer?;
    private var _multiHapticPending  as Boolean = false;
    private var _multiUiTimer        as Timer.Timer?;
    private var _multiSeconds        as Number = 0;
    private var _multiSampleRate     as Number = 100;
    private var _multiSession        as ActivityRecording.Session?;
    private var _multiSensorLogger   as SensorLogging.SensorLogger?;
    private var _multiTotalRepsField as FitContributor.Field?;
    private var _multiLapRepsField   as FitContributor.Field?;
    private var _multiPullRepsField  as FitContributor.Field?;
    private var _multiChinRepsField  as FitContributor.Field?;
    private var _multiLapExField     as FitContributor.Field?;

    function initialize(view as PullUpContainerView) {
        BehaviorDelegate.initialize();
        _view = view;

        var dev = System.getDeviceSettings();
        if (dev.screenHeight != null && dev.screenHeight > 0) {
            _screenH = dev.screenHeight;
        }

        _quickDetector = new PullUpDetector();
        _multiDetector = new PullUpDetector();
    }

    // --- Touch Dragging (Real-time finger tracking) ---
    function onDrag(dragEvent as WatchUi.DragEvent) as Boolean {
        if (_quickIsRecording || _multiIsRecording || _quickIsFinalizing || _multiIsFinalizing) {
            return true;
        }

        var type = dragEvent.getType();
        var coords = dragEvent.getCoordinates();
        var currentY = coords[1];

        if (type == WatchUi.DRAG_TYPE_START) {
            _stopAnimation();
            _isDragging = true;
            _lastTouchY = currentY;
            _view.resetIndicatorTimer();
            return true;
        } else if (type == WatchUi.DRAG_TYPE_CONTINUE) {
            if (_isDragging) {
                var deltaY = _lastTouchY - currentY;
                _lastTouchY = currentY;

                var newScrollY = _view.getScrollY() + deltaY;
                var maxScroll = 2 * _screenH;

                // Clamp scroll offset within [0, 2 * _screenH]
                if (newScrollY < 0) {
                    newScrollY = 0;
                } else if (newScrollY > maxScroll) {
                    newScrollY = maxScroll;
                }

                _view.setScrollY(newScrollY);
                _view.markInteraction();
                WatchUi.requestUpdate();
                return true;
            }
        } else if (type == WatchUi.DRAG_TYPE_STOP) {
            if (_isDragging) {
                _isDragging = false;
                _snapToClosestPage();
                return true;
            }
        }
        return false;
    }

    // Quick swipe / flick support
    function onFlick(flickEvent as WatchUi.FlickEvent) as Boolean {
        if (_quickIsRecording || _multiIsRecording || _quickIsFinalizing || _multiIsFinalizing) {
            return true;
        }

        var dir = flickEvent.getDirection();
        // Direction in degrees: 0 = up (scroll down to next page), 180 = down (scroll up to previous page)
        if (dir >= 315 || dir <= 45) {
            // Flick up -> go to next page
            return onNextPage();
        } else if (dir >= 135 && dir <= 225) {
            // Flick down -> go to previous page
            return onPreviousPage();
        }
        return false;
    }

    // --- Smooth Snap Animation ---
    private function _snapToClosestPage() as Void {
        var currentY = _view.getScrollY();
        var targetPage = (currentY + (_screenH / 2)) / _screenH;
        if (targetPage < 0) { targetPage = 0; }
        if (targetPage > 2) { targetPage = 2; }

        _animateToY(targetPage * _screenH);
    }

    private function _animateToY(targetY as Number) as Void {
        _view.setTargetScrollY(targetY);
        if (_animTimer == null) {
            _animTimer = new Timer.Timer();
        }
        _animTimer.stop();
        _animTimer.start(method(:_onAnimStep), 12, true);
    }

    public function _onAnimStep() as Void {
        var curr = _view.getScrollY();
        var target = _view.getTargetScrollY();
        var diff = target - curr;

        if (diff.abs() <= 8) {
            _view.setScrollY(target);
            _stopAnimation();
            _view.resetIndicatorTimer();
            WatchUi.requestUpdate();
            return;
        }

        // Fast, snappy ease-out (55% per tick + minimum 12px velocity floor)
        var step = (diff * 55) / 100;
        if (step.abs() < 12) {
            step = (diff > 0) ? 12 : -12;
        }

        _view.setScrollY(curr + step);
        _view.markInteraction();
        WatchUi.requestUpdate();
    }

    private function _stopAnimation() as Void {
        if (_animTimer != null) {
            _animTimer.stop();
            _animTimer = null;
        }
    }

    // --- Hardware Button Navigation ---
    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        var key = keyEvent.getKey();

        if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            return onSelect();
        } else if (key == WatchUi.KEY_DOWN) {
            if (!_quickIsRecording && !_multiIsRecording && !_quickIsFinalizing && !_multiIsFinalizing) {
                return onNextPage();
            }
            return true;
        } else if (key == WatchUi.KEY_UP) {
            if (!_quickIsRecording && !_multiIsRecording && !_quickIsFinalizing && !_multiIsFinalizing) {
                return onPreviousPage();
            }
            return true;
        } else if (key == WatchUi.KEY_MENU) {
            if (!_quickIsRecording && !_multiIsRecording && !_quickIsFinalizing && !_multiIsFinalizing) {
                return onMenu();
            }
            return true;
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    function onMenu() as Boolean {
        if (_quickIsRecording || _multiIsRecording || _quickIsFinalizing || _multiIsFinalizing) {
            return true;
        }
        PullUpSettingsHelper.pushSettingsMenu();
        return true;
    }

    function onNextPage() as Boolean {
        if (_quickIsRecording || _multiIsRecording || _quickIsFinalizing || _multiIsFinalizing) {
            return true;
        }
        var page = _view.getActivePageIndex();
        if (page < 2) {
            _animateToY((page + 1) * _screenH);
            return true;
        }
        return false;
    }

    function onPreviousPage() as Boolean {
        if (_quickIsRecording || _multiIsRecording || _quickIsFinalizing || _multiIsFinalizing) {
            return true;
        }
        var page = _view.getActivePageIndex();
        if (page > 0) {
            _animateToY((page - 1) * _screenH);
            return true;
        }
        return false;
    }

    // --- Action Selection (START / SELECT) ---
    function onSelect() as Boolean {
        if (_quickIsFinalizing || _multiIsFinalizing) {
            return true;
        }
        var page = _view.getActivePageIndex();

        if (page == 0) {
            // Quick Set toggle
            if (_quickIsRecording) {
                _stopQuickSet();
            } else {
                _startQuickSet();
            }
            return true;
        } else if (page == 1) {
            // Multi-Set toggle
            if (_multiIsRecording) {
                _stopMultiSet();
            } else {
                _startMultiSet();
            }
            return true;
        }
        return false;
    }

    // =========================================================================
    // QUICK SET ENGINE (PAGE 0)
    // =========================================================================
    private function _startQuickSet() as Void {
        // High-frequency accelerometer data is recorded and simulated at 100 Hz baseline.
        _quickSampleRate = 100;
        _quickDetector.start(_quickSampleRate);
        _quickSeconds       = 0;
        _quickHapticPending = false;
        _quickIsRecording   = true;

        var saveToConnect = PullUpStorage.getSaveToConnect();
        if (saveToConnect) {
            _quickSensorLogger = new SensorLogging.SensorLogger({ :accelerometer => { :enabled => true } });
            _quickSession = ActivityRecording.createSession({
                :name         => "PullUp Quick Set",
                :sport        => Activity.SPORT_TRAINING,
                :subSport     => Activity.SUB_SPORT_STRENGTH_TRAINING,
                :sensorLogger => _quickSensorLogger
            });

            _quickTotalRepsField = _quickSession.createField("Total Reps", 0, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
            _quickLapRepsField   = _quickSession.createField("Set Reps", 1, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "reps" });
            _quickPullRepsField  = _quickSession.createField("Pull-Up Reps", 2, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
            _quickChinRepsField  = _quickSession.createField("Chin-Up Reps", 3, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
            _quickLapExField     = _quickSession.createField("Exercise Type", 4, FitContributor.DATA_TYPE_UINT8,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "0=Pull 1=Chin" });

            _quickLapRepsField.setData(0);
            _quickTotalRepsField.setData(0);
            _quickPullRepsField.setData(0);
            _quickChinRepsField.setData(0);
            _quickLapExField.setData(0);
            _quickSession.start();
        } else {
            _quickSession        = null;
            _quickSensorLogger   = null;
            _quickTotalRepsField = null;
            _quickLapRepsField   = null;
            _quickPullRepsField  = null;
            _quickChinRepsField  = null;
            _quickLapExField     = null;
        }

        Sensor.registerSensorDataListener(method(:onQuickSensorData), {
            :period        => 1,
            :accelerometer => { :enabled => true, :sampleRate => _quickSampleRate }
        });

        _quickUiTimer = new Timer.Timer();
        _quickUiTimer.start(method(:onQuickUiTimer), 1000, true);

        _view.setQuickStatus("Recording");
        _view.setQuickRecording(true);
        _updateQuickUi();
        System.println("PullUpContainer: Quick Set recording started (saveToConnect=" + saveToConnect + ")");
    }

    private function _stopQuickSet() as Void {
        _quickIsRecording  = false;
        _quickIsFinalizing = true;

        if (_quickUiTimer != null) {
            _quickUiTimer.stop();
            _quickUiTimer = null;
        }

        Sensor.unregisterSensorDataListener();
        _view.setQuickStatus("Analyzing…");
        WatchUi.requestUpdate();

        _quickDetector.beginFinalize();
        _quickFinalizeTimer = new Timer.Timer();
        _quickFinalizeTimer.start(method(:onQuickFinalizeTick), 50, true);
    }

    public function onQuickFinalizeTick() as Void {
        if (!_quickIsFinalizing) {
            return;
        }
        if (_quickDetector.stepFinalize()) {
            if (_quickFinalizeTimer != null) {
                _quickFinalizeTimer.stop();
                _quickFinalizeTimer = null;
            }
            _quickIsFinalizing = false;
            _finishStopQuickSet();
        }
    }

    private function _finishStopQuickSet() as Void {
        var detectedReps = _quickDetector.getRepCount();
        var exName       = _quickDetector.getExerciseName();
        var isChin       = (_quickDetector.getExerciseType() == EXERCISE_CHIN_UP);
        if (_quickLapRepsField != null) {
            _quickLapRepsField.setData(detectedReps);
        }
        if (_quickTotalRepsField != null) {
            _quickTotalRepsField.setData(detectedReps);
        }
        if (_quickPullRepsField != null) {
            _quickPullRepsField.setData(isChin ? 0 : detectedReps);
        }
        if (_quickChinRepsField != null) {
            _quickChinRepsField.setData(isChin ? detectedReps : 0);
        }
        if (_quickLapExField != null) {
            _quickLapExField.setData(isChin ? 1 : 0);
        }

        var sessionToPass = _quickSession;
        _quickSession      = null;
        _quickSensorLogger = null;

        _view.setQuickRecording(false);
        WatchUi.requestUpdate();

        var editView     = new PullUpEditView(detectedReps, false, 1, exName);
        var editDelegate = new PullUpEditDelegate(editView, sessionToPass, null, false, 1);
        editDelegate.setFitFields(
            _quickTotalRepsField,
            _quickLapRepsField,
            _quickPullRepsField,
            _quickChinRepsField,
            _quickLapExField
        );
        _quickTotalRepsField = null;
        _quickLapRepsField   = null;
        _quickPullRepsField  = null;
        _quickChinRepsField  = null;
        _quickLapExField     = null;

        WatchUi.pushView(editView, editDelegate, WatchUi.SLIDE_UP);
    }

    public function onQuickUiTimer() as Void {
        if (!_quickIsRecording) { return; }
        _quickSeconds++;
        _updateQuickUi();
    }

    private function _updateQuickUi() as Void {
        var reps   = _quickDetector.getRepCount();
        var exName = _quickDetector.getExerciseName();
        if (_quickLapRepsField != null) { _quickLapRepsField.setData(reps); }
        if (_quickTotalRepsField != null) { _quickTotalRepsField.setData(reps); }

        var timeStr = PullUpTheme.formatTime(_quickSeconds);

        if (_quickDetector.isSetLocked()) {
            _view.setQuickStatus("Set locked");
        } else if (_quickDetector.getState() == STATE_MOUNT_SETTLING) {
            _view.setQuickStatus("Settling…");
        } else {
            _view.setQuickStatus(exName.equals("CHIN UP") ? "Chin-Ups" : "Pull-Ups");
        }

        _view.setQuickRepCount(reps);
        _view.setQuickElapsedTime(timeStr);
        _view.setQuickPulse((_quickSeconds % 2) == 0);
        WatchUi.requestUpdate();
    }

    public function onQuickSensorData(sensorData as Sensor.SensorData) as Void {
        if (!_quickIsRecording || _quickDetector.isSetLocked()) { return; }

        try {
            var accelData = sensorData.accelerometerData;
            if (accelData == null) { return; }

            var xs = accelData.x;
            var ys = accelData.y;
            var zs = accelData.z;
            if (xs == null || ys == null || zs == null) { return; }

            var n = xs.size();
            if (ys.size() < n) { n = ys.size(); }
            if (zs.size() < n) { n = zs.size(); }

            var repChanged = false;
            for (var i = 0; i < n; i++) {
                var xv = xs[i];
                var yv = ys[i];
                var zv = zs[i];
                if (xv != null && yv != null && zv != null) {
                    var res = _quickDetector.processSample(xv.toNumber(), yv.toNumber(), zv.toNumber());
                    if (res == 1) {
                        _quickHapticPending = true;
                        repChanged = true;
                    } else if (res == -1) {
                        repChanged = true;
                    }
                }
            }

            if (_quickHapticPending) {
                _quickHapticPending = false;
                _triggerHaptic();
            }

            var justLocked = _quickDetector.isSetLocked();
            if (repChanged || justLocked) {
                _updateQuickUi();
            }
        } catch (e) {
            System.println("QuickSet sensor error: " + e.getErrorMessage());
        }
    }

    // =========================================================================
    // MULTI-SET ENGINE (PAGE 1)
    // =========================================================================
    private function _startMultiSet() as Void {
        if (_multiCurrentSet == 1 && _multiCompletedSets == 0) {
            _multiWorkoutStartMs = System.getTimer();
        }
        if (_multiSession == null && _multiCurrentSet == 1 && PullUpStorage.getSaveToConnect()) {
            _multiSensorLogger = new SensorLogging.SensorLogger({ :accelerometer => { :enabled => true } });
            _multiSession = ActivityRecording.createSession({
                :name         => "PullUp Workout",
                :sport        => Activity.SPORT_TRAINING,
                :subSport     => Activity.SUB_SPORT_STRENGTH_TRAINING,
                :sensorLogger => _multiSensorLogger
            });

            _multiTotalRepsField = _multiSession.createField("Total Reps", 0, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
            _multiLapRepsField   = _multiSession.createField("Set Reps", 1, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "reps" });
            _multiPullRepsField  = _multiSession.createField("Pull-Up Reps", 2, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
            _multiChinRepsField  = _multiSession.createField("Chin-Up Reps", 3, FitContributor.DATA_TYPE_UINT16,
                { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
            _multiLapExField     = _multiSession.createField("Exercise Type", 4, FitContributor.DATA_TYPE_UINT8,
                { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "0=Pull 1=Chin" });

            _multiTotalRepsField.setData(0);
            _multiLapRepsField.setData(0);
            _multiPullRepsField.setData(0);
            _multiChinRepsField.setData(0);
            _multiLapExField.setData(0);

            _multiSession.start();
        }

        _multiSampleRate = 100;
        _multiDetector.start(_multiSampleRate);
        _multiSeconds       = 0;
        _multiHapticPending = false;
        _multiIsRecording   = true;

        Sensor.registerSensorDataListener(method(:onMultiSensorData), {
            :period        => 1,
            :accelerometer => { :enabled => true, :sampleRate => _multiSampleRate }
        });

        _multiUiTimer = new Timer.Timer();
        _multiUiTimer.start(method(:onMultiUiTimer), 1000, true);

        _view.setMultiRecording(true);
        _updateMultiRecordingView();
        System.println("PullUpContainer: Multi-Set recording started (set=" + _multiCurrentSet + ", fitSession=" + (_multiSession != null) + ")");
    }

    private function _stopMultiSet() as Void {
        _multiIsRecording  = false;
        _multiIsFinalizing = true;

        if (_multiUiTimer != null) {
            _multiUiTimer.stop();
            _multiUiTimer = null;
        }

        Sensor.unregisterSensorDataListener();
        _view.setMultiSampleText("Analyzing…");
        WatchUi.requestUpdate();

        _multiDetector.beginFinalize();
        _multiFinalizeTimer = new Timer.Timer();
        _multiFinalizeTimer.start(method(:onMultiFinalizeTick), 50, true);
    }

    public function onMultiFinalizeTick() as Void {
        if (!_multiIsFinalizing) {
            return;
        }
        if (_multiDetector.stepFinalize()) {
            if (_multiFinalizeTimer != null) {
                _multiFinalizeTimer.stop();
                _multiFinalizeTimer = null;
            }
            _multiIsFinalizing = false;
            _finishStopMultiSet();
        }
    }

    private function _finishStopMultiSet() as Void {
        var detectedReps = _multiDetector.getRepCount();
        var exName       = _multiDetector.getExerciseName();
        _view.setMultiRecording(false);
        WatchUi.requestUpdate();

        var editView     = new PullUpEditView(detectedReps, true, _multiCurrentSet, exName);
        var editDelegate = new PullUpEditDelegate(editView, _multiSession, self, true, _multiCurrentSet);
        WatchUi.pushView(editView, editDelegate, WatchUi.SLIDE_UP);
    }

    public function onSetConfirmedWithType(confirmedReps as Number, isChinUp as Boolean) as Void {
        _multiTotalReps += confirmedReps;
        if (isChinUp) {
            _multiChinReps += confirmedReps;
        } else {
            _multiPullReps += confirmedReps;
        }

        if (_multiSession != null && _multiSession.isRecording()) {
            if (_multiLapRepsField != null) {
                _multiLapRepsField.setData(confirmedReps);
            }
            if (_multiLapExField != null) {
                _multiLapExField.setData(isChinUp ? 1 : 0);
            }
            if (_multiTotalRepsField != null) {
                _multiTotalRepsField.setData(_multiTotalReps);
            }
            if (_multiPullRepsField != null) {
                _multiPullRepsField.setData(_multiPullReps);
            }
            if (_multiChinRepsField != null) {
                _multiChinRepsField.setData(_multiChinReps);
            }
            _multiSession.addLap();
        }

        var oldSetPr = PullUpStorage.getPrSet();
        var setPrBeaten = PullUpStorage.checkSetPr(confirmedReps);
        PullUpStorage.addReps(confirmedReps);
        _view.refreshCachedStats();

        _multiCompletedSets++;
        _multiCurrentSet++;

        var restView     = new PullUpRestView(confirmedReps, _multiTotalReps, _multiCurrentSet);
        var restDelegate = new PullUpRestDelegate(restView, self);
        WatchUi.pushView(restView, restDelegate, WatchUi.SLIDE_UP);

        if (setPrBeaten) {
            var celebView = new PullUpCelebrationView(
                "BEST SET!",
                confirmedReps,
                PullUpStorage.formatPrDelta(confirmedReps, oldSetPr)
            );
            var celebDelegate = new PullUpCelebrationDelegate(celebView);
            WatchUi.pushView(celebView, celebDelegate, WatchUi.SLIDE_UP);
        }
    }

    public function onSetDiscarded() as Void {
        if (_multiSession != null && _multiSession.isRecording()) {
            if (_multiLapRepsField != null) {
                _multiLapRepsField.setData(0);
            }
            _multiSession.addLap();
        }

        _multiCurrentSet++;
        var restView     = new PullUpRestView(0, _multiTotalReps, _multiCurrentSet);
        var restDelegate = new PullUpRestDelegate(restView, self);
        WatchUi.pushView(restView, restDelegate, WatchUi.SLIDE_UP);
    }

    public function startNextSet() as Void {
        _startMultiSet();
    }

    public function finishWorkout() as Void {
        if (_multiSession != null) {
            if (_multiTotalRepsField != null) {
                _multiTotalRepsField.setData(_multiTotalReps);
            }
            if (_multiPullRepsField != null) {
                _multiPullRepsField.setData(_multiPullReps);
            }
            if (_multiChinRepsField != null) {
                _multiChinRepsField.setData(_multiChinReps);
            }
            if (_multiSession.isRecording()) {
                _multiSession.stop();
            }
            // Empty workouts (0 total reps) must not create blank Garmin Connect activities.
            if (_multiTotalReps > 0) {
                _multiSession.save();
            } else {
                _multiSession.discard();
                System.println("PullUpContainer: 0 total reps, workout discarded.");
            }
            _multiSession        = null;
            _multiSensorLogger   = null;
            _multiTotalRepsField = null;
            _multiLapRepsField   = null;
            _multiPullRepsField  = null;
            _multiChinRepsField  = null;
            _multiLapExField     = null;
        }

        if (_multiTotalReps > 0) {
            PullUpStorage.setLastWorkout(_multiCompletedSets, _multiTotalReps);
        }

        var prResult = PullUpStorage.checkDayOrWeekPr();
        _view.refreshCachedStats();

        _multiCurrentSet     = 1;
        _multiCompletedSets  = 0;
        _multiWorkoutStartMs = 0;
        _multiTotalReps      = 0;
        _multiPullReps   = 0;
        _multiChinReps   = 0;
        _view.setMultiRecording(false);
        _view.setMultiSetNum(1);
        _view.setMultiSetReps(0);
        _view.setMultiTotalReps(0);
        WatchUi.requestUpdate();

        if (prResult[:isPr] as Boolean) {
            var celebView = new PullUpCelebrationView(
                prResult[:title] as String,
                prResult[:value] as Number,
                prResult[:sub] as String
            );
            var celebDelegate = new PullUpCelebrationDelegate(celebView);
            WatchUi.pushView(celebView, celebDelegate, WatchUi.SLIDE_UP);
        }
    }

    public function discardWorkout() as Void {
        if (_multiSession != null) {
            _multiSession.discard();
            _multiSession        = null;
            _multiSensorLogger   = null;
            _multiTotalRepsField = null;
            _multiLapRepsField   = null;
            _multiPullRepsField  = null;
            _multiChinRepsField  = null;
            _multiLapExField     = null;
        }

        _multiCurrentSet     = 1;
        _multiCompletedSets  = 0;
        _multiWorkoutStartMs = 0;
        _multiTotalReps      = 0;
        _multiPullReps       = 0;
        _multiChinReps       = 0;
        _view.setMultiRecording(false);
        _view.setMultiSetNum(1);
        _view.setMultiSetReps(0);
        _view.setMultiTotalReps(0);
        WatchUi.requestUpdate();
    }

    public function getTotalReps() as Number {
        return _multiTotalReps;
    }

    public function getCompletedSets() as Number {
        return _multiCompletedSets;
    }

    public function getWorkoutDurationSec() as Number {
        return (_multiWorkoutStartMs > 0) ? ((System.getTimer() - _multiWorkoutStartMs) / 1000) : 0;
    }

    public function onMultiUiTimer() as Void {
        if (!_multiIsRecording) { return; }
        _multiSeconds++;
        _updateMultiRecordingView();
    }

    private function _updateMultiRecordingView() as Void {
        var timeStr = PullUpTheme.formatTime(_multiSeconds);

        var statusInfo = "";
        if (_multiDetector.isSetLocked()) {
            statusInfo = "Set locked";
        } else if (_multiDetector.getState() == STATE_MOUNT_SETTLING) {
            statusInfo = "Settling…";
        }

        _view.setMultiRecording(true);
        _view.setMultiSetNum(_multiCurrentSet);
        _view.setMultiSetReps(_multiDetector.getRepCount());
        _view.setMultiTotalReps(_multiTotalReps);
        _view.setMultiElapsedTime(timeStr);
        _view.setMultiSampleText(statusInfo);
        _view.setMultiPulse((_multiSeconds % 2) == 0);
        WatchUi.requestUpdate();
    }

    public function onMultiSensorData(sensorData as Sensor.SensorData) as Void {
        if (!_multiIsRecording || _multiDetector.isSetLocked()) { return; }

        try {
            var accelData = sensorData.accelerometerData;
            if (accelData == null) { return; }

            var xs = accelData.x;
            var ys = accelData.y;
            var zs = accelData.z;
            if (xs == null || ys == null || zs == null) { return; }

            var n = xs.size();
            if (ys.size() < n) { n = ys.size(); }
            if (zs.size() < n) { n = zs.size(); }

            var repChanged = false;
            for (var i = 0; i < n; i++) {
                var xv = xs[i];
                var yv = ys[i];
                var zv = zs[i];
                if (xv != null && yv != null && zv != null) {
                    var res = _multiDetector.processSample(xv.toNumber(), yv.toNumber(), zv.toNumber());
                    if (res == 1) {
                        _multiHapticPending = true;
                        repChanged = true;
                    } else if (res == -1) {
                        repChanged = true;
                    }
                }
            }

            if (_multiHapticPending) {
                _multiHapticPending = false;
                _triggerHaptic();
            }

            var justLocked = _multiDetector.isSetLocked();
            if (repChanged || justLocked) {
                _updateMultiRecordingView();
            }
        } catch (e) {
            System.println("MultiSet sensor error: " + e.getErrorMessage());
        }
    }

    private function _triggerHaptic() as Void {
        try {
            if (Attention has :vibrate) {
                var vibeData = [new Attention.VibeProfile(50, 150)] as Array<Attention.VibeProfile>;
                Attention.vibrate(vibeData);
            }
        } catch (e) {
            System.println("Haptic error: " + e.getErrorMessage());
        }
    }
}
