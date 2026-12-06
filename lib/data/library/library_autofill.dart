import 'dart:convert';

import 'library_web_policy.dart';

String? libraryAutofillScript({
  required String? url,
  required bool mainFrame,
  required bool pageLoaded,
  required String account,
  required String password,
}) {
  if (!canFillLibraryPage(url, mainFrame: mainFrame, pageLoaded: pageLoaded)) {
    return null;
  }
  return '''(function(){
          if(window.top!==window.self||location.username||location.password||location.search||location.protocol!=='https:'||location.hostname!=='$libraryHost'||(location.port!==''&&location.port!=='443')||location.hash!=='#/login'||(location.pathname!==''&&location.pathname!=='/'))return 'wrong_page';
          function visible(selector){return Array.from(document.querySelectorAll(selector)).filter(function(e){return !e.disabled&&e.getClientRects().length>0;});}
          var users=visible('input[name="username"],input#username,input[placeholder="请输入账户"]');
          var passwords=visible('input[name="password"],input#password,input[placeholder="请输入密码"]');
          if(users.length!==1||passwords.length!==1||users[0]===passwords[0])return 'missing_fields';
          var setter=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;
          function fill(input,value){setter.call(input,value);input.dispatchEvent(new Event('input',{bubbles:true}));input.dispatchEvent(new Event('change',{bubbles:true}));}
          fill(users[0],${jsonEncode(account)});fill(passwords[0],${jsonEncode(password)});
          return 'filled';
        })();''';
}
