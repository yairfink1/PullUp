import Toybox.Attention;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.WatchUi;
import Toybox.ActivityRecording;
import Toybox.Activity;
import Toybox.SensorLogging;
import Toybox.Timer;

// ---------------------------------------------------------------------------
// PullUpDelegate - handles Single Quick Set mode and idle mode switching.
//
// Key Features:
//   - Quick standalone set recording with 100 Hz detection.
//   - FitContributor Session & Lap Developer Fields written on save.
//   - Scrolling DOWN when idle switches to Multi-Set Workout mode.
// ---------------------------------------------------------------------------
class PullUpDelegate extends WatchUi.BehaviorDelegate {

    private var _view           as PullUpView;
    private var _detector       as PullUpDetector;
    private var _isRecording    as Boolean = false;
    private var _isFinalizing   as Boolean = false;
    private var _finalizeTimer  as Timer.Timer?;
    private var _uiTimer        as Timer.Timer?;
    private var _elapsedSeconds as Number = 0;
    private var _hapticPending  as Boolean = false;
    private var _sampleRate     as Number = 100;

    // Recording session & FIT fields.
    private var _session        as ActivityRecording.Session?;
    private var _sensorLogger   as SensorLogging.SensorLogger?;
    private var _totalRepsField as FitContributor.Field?;
    private var _lapRepsField   as FitContributor.Field?;
    private var _pullRepsField  as FitContributor.Field?;
    private var _chinRepsField  as FitContributor.Field?;
    private var _lapExField     as FitContributor.Field?;

    function initialize(view as PullUpView) {
        BehaviorDelegate.initialize();
        _view     = view;
        _detector = new PullUpDetector();
    }

    // -- Physical Key Handling ----------------------------------------------

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        var key = keyEvent.getKey();
        if (key == WatchUi.KEY_ENTER || key == WatchUi.KEY_START) {
            return onSelect();
        } else if ((_isRecording || _isFinalizing) && (key == WatchUi.KEY_DOWN || key == WatchUi.KEY_UP)) {
            // Block view switching while actively recording or finalizing a set
            return true;
        }
        return BehaviorDelegate.onKey(keyEvent);
    }

    // SELECT / START - Toggle recording.
    function onSelect() as Boolean {
        if (_isFinalizing) {
            return true;
        }
        if (_isRecording) {
            _stopRecording();
        } else {
            _startRecording();
        }
        return true;
    }

    // -- Periodic UI Timer --------------------------------------------------

    public function onUiTimer() as Void {
        if (!_isRecording) {
            return;
        }
        _elapsedSeconds++;
        _updateUi();
    }

    private function _updateUi() as Void {
        var reps = _detector.getRepCount();
        if (_lapRepsField != null) {
            _lapRepsField.setData(reps);
        }
        if (_totalRepsField != null) {
            _totalRepsField.setData(reps);
        }

        var minutes = _elapsedSeconds / 60;
        var seconds = _elapsedSeconds % 60;
        var timeStr = minutes.format("%02d") + ":" + seconds.format("%02d");

        if (_detector.isSetLocked()) {
            _view.setStatus("SET LOCKED");
        } else if (_detector.getState() == STATE_MOUNT_SETTLING) {
            _view.setStatus("SETTLING...");
        } else {
            _view.setStatus("RECORDING...");
        }

        _view.setRecording(_isRecording);
        _view.setRepCount(reps);
        _view.setElapsedTime(timeStr);
        _view.setSampleCount(_detector.getSampleCount());
        WatchUi.requestUpdate();
    }

    // -- Session control ----------------------------------------------------

    private function _startRecording() as Void {
        // Query best sample rate (target 100 Hz).
        _sampleRate = 100;
        if (Sensor has :getMaxSampleRate) {
            var maxRate = Sensor.getMaxSampleRate();
            if (maxRate != null && maxRate > 0) {
                _sampleRate = (maxRate >= 100) ? 100 : maxRate;
            }
        }

        _detector.start(_sampleRate);
        _elapsedSeconds = 0;
        _hapticPending  = false;
        _isRecording    = true;

        // Native 100 Hz accelerometer logging.
        _sensorLogger = new SensorLogging.SensorLogger(
            { :accelerometer => { :enabled => true } }
        );

        // FIT recording session.
        _session = ActivityRecording.createSession({
            :name         => "PullUp Quick Set",
            :sport        => Activity.SPORT_TRAINING,
            :subSport     => Activity.SUB_SPORT_STRENGTH_TRAINING,
            :sensorLogger => _sensorLogger
        });

        _totalRepsField = _session.createField("Total Reps", 0, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
        _lapRepsField   = _session.createField("Set Reps", 1, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "reps" });
        _pullRepsField  = _session.createField("Pull-Up Reps", 2, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
        _chinRepsField  = _session.createField("Chin-Up Reps", 3, FitContributor.DATA_TYPE_UINT16,
            { :mesgType => FitContributor.MESG_TYPE_SESSION, :units => "reps" });
        _lapExField     = _session.createField("Exercise Type", 4, FitContributor.DATA_TYPE_UINT8,
            { :mesgType => FitContributor.MESG_TYPE_LAP, :units => "0=Pull 1=Chin" });

        _lapRepsField.setData(0);
        _totalRepsField.setData(0);
        _pullRepsField.setData(0);
        _chinRepsField.setData(0);
        _lapExField.setData(0);

        _session.start();

        // Register online sensor listener.
        var options = {
            :period        => 1,
            :accelerometer => { :enabled => true, :sampleRate => _sampleRate }
        };
        Sensor.registerSensorDataListener(method(:onSensorData), options);

        // Start decoupled UI timer.
        _uiTimer = new Timer.Timer();
        _uiTimer.start(method(:onUiTimer), 1000, true);

        _view.setStatus("RECORDING...");
        _updateUi();

        System.println("PullUpDelegate: Quick set recording started at " + _sampleRate + " Hz");
    }

    private function _stopRecording() as Void {
        _isRecording  = false;
        _isFinalizing = true;

        if (_uiTimer != null) {
            _uiTimer.stop();
            _uiTimer = null;
        }

        Sensor.unregisterSensorDataListener();
        _view.setStatus("ANALYZING...");
        WatchUi.requestUpdate();

        _detector.beginFinalize();
        _finalizeTimer = new Timer.Timer();
        _finalizeTimer.start(method(:onFinalizeTick), 50, true);
    }

    public function onFinalizeTick() as Void {
        if (!_isFinalizing) {
            return;
        }
        if (_detector.stepFinalize()) {
            if (_finalizeTimer != null) {
                _finalizeTimer.stop();
                _finalizeTimer = null;
            }
            _isFinalizing = false;
            _finishStopRecording();
        }
    }

    private function _finishStopRecording() as Void {
        var detectedReps = _detector.getRepCount();
        var exName       = _detector.getExerciseName();
        var isChin       = (_detector.getExerciseType() == EXERCISE_CHIN_UP);
        if (_lapRepsField != null) {
            _lapRepsField.setData(detectedReps);
        }
        if (_totalRepsField != null) {
            _totalRepsField.setData(detectedReps);
        }
        if (_pullRepsField != null) {
            _pullRepsField.setData(isChin ? 0 : detectedReps);
        }
        if (_chinRepsField != null) {
            _chinRepsField.setData(isChin ? detectedReps : 0);
        }
        if (_lapExField != null) {
            _lapExField.setData(isChin ? 1 : 0);
        }

        var sessionToPass = _session;
        _session      = null;
        _sensorLogger = null;

        System.println("PullUpDelegate: Quick set stopped - detected reps: " + detectedReps + " (" + exName + ")");

        // Push confirmation screen with detected exercise name.
        var editView     = new PullUpEditView(detectedReps, false, 1, exName);
        var editDelegate = new PullUpEditDelegate(editView, sessionToPass, null, false, 1);
        editDelegate.setFitFields(_totalRepsField, _lapRepsField, _pullRepsField, _chinRepsField, _lapExField);
        _totalRepsField = null;
        _lapRepsField   = null;
        _pullRepsField  = null;
        _chinRepsField  = null;
        _lapExField     = null;

        WatchUi.pushView(editView, editDelegate, WatchUi.SLIDE_UP);
    }

    // -- Sensor callback ----------------------------------------------------

    public function onSensorData(sensorData as Sensor.SensorData) as Void {
        if (!_isRecording || _detector.isSetLocked()) {
            return;
        }

        try {
            var accelData = sensorData.accelerometerData;
            if (accelData == null) {
                return;
            }

            var xs = accelData.x;
            var ys = accelData.y;
            var zs = accelData.z;
            if (xs == null || ys == null || zs == null) {
                return;
            }

            var n = xs.size();
            if (ys.size() < n) { n = ys.size(); }
            if (zs.size() < n) { n = zs.size(); }

            var repChanged = false;
            for (var i = 0; i < n; i++) {
                var xv = xs[i];
                var yv = ys[i];
                var zv = zs[i];
                if (xv != null && yv != null && zv != null) {
                    var res = _detector.processSample(xv.toNumber(), yv.toNumber(), zv.toNumber());
                    if (res == 1) {
                        _hapticPending = true;
                        repChanged = true;
                    } else if (res == -1) {
                        repChanged = true;
                    }
                }
            }

            if (_hapticPending) {
                _hapticPending = false;
                _triggerHaptic();
            }

            var justLocked = _detector.isSetLocked();
            if (repChanged || justLocked) {
                _updateUi();
            }
        } catch (e) {
            System.println("PullUpDelegate onSensorData exception: " + e.getErrorMessage());
        }
    }

    private function _triggerHaptic() as Void {
        try {
            if (Attention has :vibrate) {
                var vibeData = [new Attention.VibeProfile(50, 150)] as Array<Attention.VibeProfile>;
                Attention.vibrate(vibeData);
            }
        } catch (e) {
            System.println("PullUpDelegate haptic error: " + e.getErrorMessage());
        }
    }
}
