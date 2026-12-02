#!/bin/zsh
# Android 에뮬레이터 화면 조작 도우미. 기기는 ANDROID_SERIAL(예: emulator-5556)로 고른다.
#   ui.sh dump              화면 요소(좌표, 종류, 누를 수 있으면 C, 라벨)
#   ui.sh tap X Y           누르기
#   ui.sh text 'abc'        영문 입력(한글은 adb로 못 넣는다)
#   ui.sh key BACK|HOME|ENTER|DEL
#   ui.sh shot FILE.png     캡처(가로 900px로 줄인다)
#   ui.sh errors            앱 실행 후 쌓인 Flutter 예외와 넘침 로그
#   ui.sh start             앱 실행(이미 떠 있으면 앞으로)
#   ui.sh restart           앱 강제 종료 후 실행
A=${ADB:-$HOME/Library/Android/sdk/platform-tools/adb}
P=app.sararak.sararak
case $1 in
dump)
  $A shell uiautomator dump /sdcard/ui.xml >/dev/null && $A shell cat /sdcard/ui.xml | python3 -c '
import sys, re, html
for m in re.finditer(r"<node [^>]*>", sys.stdin.read()):
    n = m.group(0)
    g = lambda k: (re.search(k + r"=\"([^\"]*)\"", n) or [None, ""])[1]
    t = html.unescape(g("text") or g("content-desc")).replace("\n", " / ")
    if t or g("clickable") == "true":
        print(g("bounds"), g("class").split(".")[-1], "C" if g("clickable") == "true" else "-", repr(t[:80]))
';;
tap) $A shell input tap $2 $3;;
text) $A shell input text "$2";;
key) $A shell input keyevent $2;;
shot) $A exec-out screencap -p > $2 && sips -Z 900 $2 >/dev/null && echo $2;;
errors) $A logcat -d -s 'flutter:*' | grep -nE "EXCEPTION|overflowed|Error|Exception" ;;
start) $A shell am start -n $P/.MainActivity >/dev/null;;
restart) $A shell am force-stop $P; $A logcat -c; $A shell am start -n $P/.MainActivity >/dev/null;;
*) sed -n 2,11p $0;;
esac
