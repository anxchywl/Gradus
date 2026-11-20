import 'package:flutter/material.dart';
import 'package:numer_ui/compat.dart';

// the feature draws from the host theme, so every test host builds one
ThemeData hostTheme([Brightness brightness = Brightness.light]) =>
    NumerTheme.build(seed: Colors.indigo, brightness: brightness);
