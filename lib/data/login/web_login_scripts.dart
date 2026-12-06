import 'dart:convert';

String credentialScanScript(String expectedOrigin) =>
    _schoolScript(expectedOrigin, r'''
  const inputs = Array.from(document.getElementsByTagName('input'));
  const password = inputs.slice().reverse().find(input => input.type === 'password' && input.value);
  const candidates = inputs.filter(input =>
    input.type !== 'password' && input.type !== 'hidden' && input.value &&
    (!password || input.form === password.form));
  const hinted = candidates.slice().reverse().find(input => /user|account|学号|账号|工号|name/i.test(
    [input.name, input.id, input.placeholder, input.getAttribute('aria-label')].join(' ')));
  const user = hinted || candidates.find(input => input.value.length >= 4);
  return JSON.stringify({a: user ? user.value : '', p: password ? password.value : ''});
''');

String sessionScanScript(String expectedOrigin) =>
    _schoolScript(expectedOrigin, r'''
  function hasToken(storageName) {
    try {
      const storage = window[storageName];
      for (let i = 0; i < storage.length; i++) {
        const key = storage.key(i) || '';
        if (!key.toLowerCase().includes('token')) continue;
        if ((storage.getItem(key) || '').length >= 8) return true;
      }
    } catch (_) {}
    return false;
  }
  return hasToken('sessionStorage') || hasToken('localStorage') ||
    /(^|;\s*)[^=;\s]*token[^=;]*=[^;]{8,}/i.test(document.cookie || '');
''');

// Repeat the origin check inside the evaluated document to cover the gap
// between reading the native URL and starting JS during a redirect.
String _schoolScript(String expectedOrigin, String body) =>
    '''
(() => {
  try {
    const host = location.hostname.toLowerCase();
    if (window.top !== window || location.protocol !== 'https:' ||
        (host !== 'hatu.edu.cn' && !host.endsWith('.hatu.edu.cn')) ||
        location.origin !== ${jsonEncode(expectedOrigin)}) return null;
    $body
  } catch (_) {
    return null;
  }
})()
''';
