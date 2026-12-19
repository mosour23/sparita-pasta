import 'package:flutter/foundation.dart';

/// The current time. Tests replace it to check opening hours at a set time.
@visibleForTesting
DateTime Function() debugAppClock = DateTime.now;

DateTime appNow() => debugAppClock();
