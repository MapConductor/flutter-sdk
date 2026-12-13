import 'dart:io';

final scratchPoolCapacity = Platform.numberOfProcessors.clamp(2, 8);
