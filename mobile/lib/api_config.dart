import 'package:flutter/foundation.dart';

const offline = bool.fromEnvironment('MISSION_OFFLINE');
const live = bool.fromEnvironment('MISSION_LIVE');
const configuredApi = String.fromEnvironment('MISSION_API');
final endpoint = configuredApi.isNotEmpty
    ? configuredApi
    : (kIsWeb
        ? Uri.base.resolve('/api/lessons').toString()
        : 'http://127.0.0.1:8765/api/lessons');
