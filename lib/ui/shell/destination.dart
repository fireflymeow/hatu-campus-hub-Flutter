import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';

/// 底部 dock / 侧栏的四个目的地，顺序即显示顺序。
enum AppDestination {
  timetable,
  schedule,
  homework,
  profile;

  Glyph get glyph => switch (this) {
    timetable => HatuGlyphs.calendarDays,
    schedule => HatuGlyphs.calendarCheck,
    homework => HatuGlyphs.clipboardCheck,
    profile => HatuGlyphs.circleUserRound,
  };

  String labelOf(AppLocalizations l10n) => switch (this) {
    timetable => l10n.coreTabTimetable,
    schedule => l10n.coreTabSchedule,
    homework => l10n.coreTabHomework,
    profile => l10n.coreTabProfile,
  };
}
