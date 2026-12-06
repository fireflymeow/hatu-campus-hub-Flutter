import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dingtalk_launcher.dart';

final dingTalkLauncherProvider = Provider<DingTalkLauncher>(
  (_) => DingTalkLauncher(),
);
