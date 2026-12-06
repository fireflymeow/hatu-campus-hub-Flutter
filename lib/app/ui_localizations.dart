import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:prism_ui/prism_ui.dart';

/// prism_ui 组件自带的文案，取自 ARB 的 ui* 条目。
class AppUiLocalizations implements UiLocalizations {
  const AppUiLocalizations(this._l10n);

  static const LocalizationsDelegate<UiLocalizations> delegate =
      _AppUiLocalizationsDelegate();

  final AppLocalizations _l10n;

  @override
  String get back => _l10n.uiBack;

  @override
  String get cancel => _l10n.uiCancel;

  @override
  String get clearSearch => _l10n.uiClearSearch;

  @override
  String get close => _l10n.uiClose;

  @override
  String get copy => _l10n.uiCopy;

  @override
  String get cut => _l10n.uiCut;

  @override
  String get dialog => _l10n.uiDialog;

  @override
  String get hidePassword => _l10n.uiHidePassword;

  @override
  String get more => _l10n.uiMore;

  @override
  String get noSearchResults => _l10n.uiNoSearchResults;

  @override
  String get paste => _l10n.uiPaste;

  @override
  String get reset => _l10n.uiReset;

  @override
  String get search => _l10n.uiSearch;

  @override
  String get select => _l10n.uiSelect;

  @override
  String get selectAll => _l10n.uiSelectAll;

  @override
  String get showLess => _l10n.uiShowLess;

  @override
  String get showMore => _l10n.uiShowMore;

  @override
  String get showPassword => _l10n.uiShowPassword;

  @override
  String get sort => _l10n.uiSort;

  @override
  String get submit => _l10n.uiSubmit;
}

class _AppUiLocalizationsDelegate
    extends LocalizationsDelegate<UiLocalizations> {
  const _AppUiLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<UiLocalizations> load(Locale locale) =>
      SynchronousFuture(AppUiLocalizations(lookupAppLocalizations(locale)));

  @override
  bool shouldReload(_AppUiLocalizationsDelegate old) => false;
}
